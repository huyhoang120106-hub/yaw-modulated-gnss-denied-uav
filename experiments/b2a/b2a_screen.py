"""Stage B2a log screening (analysis/staged/B2a_criteria.md, section Logs).
Usage: python3 b2a_screen.py <dbinfo.json[.gz]> <p1 survey dir> <out dir>
Vehicles with >= 2 candidate logs in random.Random(92101) order, up to 3 logs each (earliest
first); each log downloaded, parsed, its 60 s windows screened, the eligible windows saved at
10 Hz (<out>/<log_id>.npz), the window table saved (<out>/<log_id>.json), the log deleted.
Stops at 20 vehicles with >= 2 eligible logs or 400 downloads. Resumable.
"""
import gzip
import json
import os
import random
import sys
import time
import urllib.request

import numpy as np
from pyulog import ULog

from b2a_lib import DT, T_WIN, N_WIN_MIN, quat_to_R, window_ok

MISSION = 3            # nav_state AUTO_MISSION
MISSION_MIN = 240      # CHECK: [s] in AUTO_MISSION (criteria amendment 1)
N_VEH_TARGET = 20      # CHECK: criteria
N_DL_MAX = 400         # CHECK: criteria
LOGS_PER_VEH = 3       # CHECK: criteria
MAX_BYTES = 300e6      # CHECK: criteria (as P1)
DELAY = 6.0            # [s] as P1 / download_logs.py
TOPICS = ['sensor_combined', 'vehicle_attitude', 'vehicle_local_position', 'vehicle_land_detected',
          'vehicle_gps_position', 'sensor_gps']


def load_json(path):
    raw = open(path, 'rb').read()
    if raw[:2] == b'\x1f\x8b':
        raw = gzip.decompress(raw)
    return json.loads(raw)


def mission_s(e):
    return sum(d for m, d in (e.get('flight_mode_durations') or []) if m == MISSION)


def vehicles(db, survey_ids):
    c = [e for e in db if e.get('mav_type') == 'Quadrotor' and 'SITL' not in str(e.get('sys_hw'))
         and 'HIL' not in str(e.get('airframe_name')) and mission_s(e) >= MISSION_MIN
         and e['log_id'] not in survey_ids
         and e.get('vehicle_uuid')]
    by = {}
    for e in c:
        by.setdefault(e['vehicle_uuid'], []).append(e)
    vs = sorted(u for u, L in by.items() if len(L) >= 2)
    random.Random(92101).shuffle(vs)
    return [(u, sorted(by[u], key=lambda e: (str(e.get('log_date')), e['log_id']))[:LOGS_PER_VEH]) for u in vs]


def topic(u, *names):
    for n in names:
        for d in u.data_list:
            if d.name == n and d.multi_id == 0:
                return d.data
    return None


def prev_idx(ts, t):
    return np.clip(np.searchsorted(ts, t, side='right') - 1, 0, ts.size - 1)


def screen(path):
    u = ULog(path, TOPICS)
    sc = topic(u, 'sensor_combined')
    at = topic(u, 'vehicle_attitude')
    lp = topic(u, 'vehicle_local_position')
    ld = topic(u, 'vehicle_land_detected')
    gp = topic(u, 'vehicle_gps_position', 'sensor_gps')
    if any(x is None for x in (sc, at, lp, ld, gp)):
        return {'note': 'missing topic'}, []
    ta = sc['timestamp']*1e-6
    t0 = max(ta[0], at['timestamp'][0]*1e-6, lp['timestamp'][0]*1e-6)
    t1 = min(ta[-1], at['timestamp'][-1]*1e-6, lp['timestamp'][-1]*1e-6)
    tg = np.arange(t0, t1 - DT, DT)
    if tg.size < 10:
        return {'note': 'too short'}, []
    # accelerometer averaged over each 0.1 s bin
    bi = np.floor((ta - t0)/DT).astype(int)
    ok = (bi >= 0) & (bi < tg.size)
    cnt = np.bincount(bi[ok], minlength=tg.size)
    acc = np.stack([np.bincount(bi[ok], weights=sc['accelerometer_m_s2[%d]' % j][ok], minlength=tg.size)
                    for j in range(3)], axis=1)/np.maximum(cnt, 1)[:, None]
    tc = tg + DT/2
    q = np.stack([at['q[%d]' % j] for j in range(4)], axis=1)[prev_idx(at['timestamp']*1e-6, tc)]
    q /= np.linalg.norm(q, axis=1, keepdims=True)
    tl = lp['timestamp']*1e-6
    v = np.stack([np.interp(tc, tl, lp[c]) for c in ('vx', 'vy', 'vz')], axis=1)
    inair = ld['landed'][prev_idx(ld['timestamp']*1e-6, tc)] == 0
    gi = prev_idx(gp['timestamp']*1e-6, tc)
    fix = gp['fix_type'][gi]
    eph = gp['eph'][gi] if 'eph' in gp else np.zeros(tc.size)
    good = cnt > 0
    nw = int(round(T_WIN/DT))
    ia = np.flatnonzero(inair)
    table, wins = [], []
    if ia.size == 0:
        return {'note': 'never in air'}, []
    s = ia[0]
    while s + nw <= tc.size:
        sl = slice(s, s + nw)
        w = {'f': acc[sl, :2], 'az': -acc[sl, 2], 'q': q[sl], 'R': quat_to_R(q[sl]), 'v': v[sl]}
        if not good[sl].all():
            e, why = False, 'imu gap'
        else:
            e, why = window_ok(w, inair[sl], fix[sl], eph[sl])
        table.append({'t0': float(tc[s] - t0), 'eligible': bool(e), 'reason': why})
        if e:
            wins.append(w)
        s += nw
    return {'note': 'ok', 'n_windows': len(table), 'n_eligible': len(wins), 'windows': table}, wins


def main(db_path, survey_dir, out):
    os.makedirs(out, exist_ok=True)
    sv = load_json(os.path.join(survey_dir, '_sample.json'))['ids']
    V = vehicles(load_json(db_path), set(sv))
    state_f = os.path.join(out, '_state.json')
    n_dl = 0
    done_veh = []
    for uuid, logs in V:
        n_el = 0
        for j, e in enumerate(logs):
            if n_el + (len(logs) - j) < 2:
                break                     # cannot reach 2 eligible logs
            dst = os.path.join(out, e['log_id'] + '.json')
            if not os.path.exists(dst):
                if n_dl >= N_DL_MAX:
                    break
                tmp = os.path.join(out, '_tmp.ulg')
                r = {}
                try:
                    req = urllib.request.urlopen(e['download_url'], timeout=600)
                    size = float(req.headers.get('Content-Length') or 0)
                    if size > MAX_BYTES:
                        r = {'note': 'skipped: %.0f MB' % (size/1e6)}
                    else:
                        with open(tmp, 'wb') as fh:
                            fh.write(req.read())
                        r, wins = screen(tmp)
                        if r.get('n_eligible', 0) >= N_WIN_MIN:
                            np.savez_compressed(os.path.join(out, e['log_id'] + '.npz'),
                                                **{'%s_%d' % (k, i): w[k] for i, w in enumerate(wins)
                                                   for k in ('f', 'az', 'q', 'v')})
                except Exception as ex:
                    r = {'note': 'error: %s' % ex}
                if os.path.exists(tmp):
                    os.remove(tmp)
                r.update({'log_id': e['log_id'], 'vehicle_uuid': uuid, 'airframe_name': e.get('airframe_name'),
                          'sys_hw': e.get('sys_hw'), 'log_date': e.get('log_date'), 'ver': e.get('ver_sw_release')})
                json.dump(r, open(dst, 'w'), indent=1)
                n_dl += 1
                print(n_dl, uuid[:8], e['log_id'], r.get('note'), r.get('n_eligible'), flush=True)
                time.sleep(DELAY)
            else:
                n_dl += 1
                r = json.load(open(dst))
            n_el += r.get('n_eligible', 0) >= N_WIN_MIN
        if n_el >= 2:
            done_veh.append(uuid)
        json.dump({'downloads': n_dl, 'vehicles_with_pair': done_veh}, open(state_f, 'w'), indent=1)
        if len(done_veh) >= N_VEH_TARGET or n_dl >= N_DL_MAX:
            break
    print('downloads %d, vehicles with >= 2 eligible logs %d' % (n_dl, len(done_veh)), flush=True)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
