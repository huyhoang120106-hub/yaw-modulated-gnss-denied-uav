"""Stage RV1 (analysis/staged/env/RV1_criteria.md): accelerometer white-noise level of real Pixhawk 4
(FMU-v5) quadrotors in steady flight, with E1g's own statistic, from PX4 Flight Review logs.
Usage: python3 -I rv1_measure.py <dbinfo.json> <B2a_screened.md> <out dir>
Candidates: Quadrotor, PX4_FMU_V5, not SITL / HIL, >= MIN_DUR s, a GNSS flight mode, a vehicle_uuid,
not a B2a vehicle; one log per vehicle (its earliest); vehicles in random.Random(SEED) order. Each log is
downloaded, parsed with pyulog, summarised to <out>/<log_id>.json and deleted. Stops at N_TARGET
eligible logs or N_DL_MAX downloads. Resumable (existing summaries are skipped and counted).
Per log, over the in-air steady segments (as P1: GNSS fix >= 3, eph <= EPH_MAX, |vz| < VD_MAX, >= SEG_MIN
s): per horizontal body axis (sensor_combined, FRD x / y) the per-sample white variance
mean((a_k - a_k-1)^2) / 2 over sample pairs with dt <= GAP_F x the median dt (E1G_PRE's statistic);
sigma = sqrt of the mean over the two axes.
"""
import gzip
import json
import os
import random
import re
import sys
import time
import urllib.request

import numpy as np
from pyulog import ULog

SEED = 92183           # CHECK: unused dev seed (sampling order)
MIN_DUR = 180          # CHECK: [s] log duration (as P1)
GPS_MODES = {2, 3, 4, 5}   # as P1
N_TARGET = 40          # CHECK: eligible logs wanted
N_DL_MAX = 150         # CHECK: download limit
MAX_BYTES = 300e6      # CHECK: as P1 / B2a
DELAY = 6.0            # [s] as P1 / B2a
SEG_MIN, GAP, EPH_MAX, VD_MAX = 60.0, 1.0, 5.0, 1.0   # as P1 (steady segments)
GAP_F = 1.5            # CHECK: sample pairs further apart than 1.5 x the median interval are skipped
RATE_OK = (180.0, 260.0)   # CHECK: [Hz] sensor_combined rate accepted (the simulated filter runs at 200 Hz)
MOVING = 2.0           # [m/s] CHECK: median ground speed of the segments for 'moving' (as P1)
TOPICS = ['sensor_combined', 'vehicle_land_detected', 'vehicle_local_position', 'vehicle_gps_position',
          'sensor_gps']


def topic(u, *names):
    for n in names:
        for d in u.data_list:
            if d.name == n and d.multi_id == 0:
                return d.data
    return None


def runs(mask, t):
    out, s, last = [], None, None
    for ti, m in zip(t, mask):
        if m:
            if s is None or ti - last > GAP:
                if s is not None:
                    out.append((s, last))
                s = ti
            last = ti
    if s is not None:
        out.append((s, last))
    return out


def measure(path, e):
    r = {'log_id': e['log_id'], 'vehicle_uuid': e.get('vehicle_uuid'), 'airframe_name': e.get('airframe_name'),
         'ver': e.get('ver_sw_release'), 'eligible': False}
    u = ULog(path, TOPICS)
    sc = topic(u, 'sensor_combined')
    g = topic(u, 'vehicle_gps_position', 'sensor_gps')
    ld = topic(u, 'vehicle_land_detected')
    lp = topic(u, 'vehicle_local_position')
    if sc is None or g is None or ld is None or lp is None:
        r['note'] = 'missing topic'
        return r
    ts = sc['timestamp']*1e-6
    dts = np.diff(ts)
    r['imu_rate'] = float(1.0/np.median(dts))
    if not RATE_OK[0] <= r['imu_rate'] <= RATE_OK[1]:
        r['note'] = 'imu rate %.0f Hz' % r['imu_rate']
        return r
    tl, landed = ld['timestamp'], ld['landed']
    air = lambda t: landed[np.clip(np.searchsorted(tl, t, side='right') - 1, 0, None)] == 0
    fx = g['fix_type']
    t = lp['timestamp']
    gi = np.clip(np.searchsorted(g['timestamp'], t, side='right') - 1, 0, None)
    eph = g['eph'][gi] if 'eph' in g.keys() else np.zeros(t.size)
    m = air(t) & (fx[gi] >= 3) & (eph <= EPH_MAX) & (np.abs(lp['vz']) < VD_MAX)
    segs = [(a, b) for a, b in runs(m, t*1e-6) if b - a >= SEG_MIN]
    r['steady_s'] = float(sum(b - a for a, b in segs))
    if not segs:
        r['note'] = 'no steady segment'
        return r
    ax, ay = sc['accelerometer_m_s2[0]'], sc['accelerometer_m_s2[1]']
    sel = np.zeros(ts.size, bool)
    for a, b in segs:
        sel |= (ts >= a) & (ts <= b)
    ok = sel[1:] & sel[:-1] & (dts <= GAP_F*np.median(dts))
    dx, dy = np.diff(ax)[ok], np.diff(ay)[ok]
    r['n_pairs'] = int(ok.sum())
    r['var_white'] = [float(np.mean(dx**2)/2), float(np.mean(dy**2)/2)]
    r['sigma'] = float(np.sqrt(np.mean(r['var_white'])))
    # lag-1 correlation of the first differences (white noise: -0.5) and the total std in the segments
    r['rho_diff'] = [float(np.corrcoef(dx[:-1], dx[1:])[0, 1]), float(np.corrcoef(dy[:-1], dy[1:])[0, 1])]
    tt = t*1e-6
    ss = np.zeros(t.size, bool)
    for a, b in segs:
        ss |= (tt >= a) & (tt <= b)
    r['med_speed'] = float(np.median(np.hypot(lp['vx'][ss], lp['vy'][ss])))
    r['moving'] = r['med_speed'] >= MOVING
    r['eligible'] = True
    return r


def main(db_path, b2a_md, out):
    os.makedirs(out, exist_ok=True)
    raw = open(db_path, 'rb').read()
    if raw[:2] == b'\x1f\x8b':
        raw = gzip.decompress(raw)   # the Flight Review index is served gzip-compressed (as P1 / B2a)
    db = json.loads(raw)
    b2a = set(re.findall(r'^\| ([0-9a-f]{20,}) \|', open(b2a_md).read(), re.M))
    c = [e for e in db if e.get('mav_type') == 'Quadrotor' and e.get('sys_hw') == 'PX4_FMU_V5'
         and 'SITL' not in str(e.get('sys_hw')) and 'HIL' not in str(e.get('airframe_name'))
         and (e.get('duration_s') or 0) >= MIN_DUR and GPS_MODES & set(e.get('flight_modes') or [])
         and e.get('vehicle_uuid') and e['vehicle_uuid'] not in b2a]
    by = {}
    for e in c:
        by.setdefault(e['vehicle_uuid'], []).append(e)
    vs = sorted(by)
    random.Random(SEED).shuffle(vs)
    order = [sorted(by[v], key=lambda e: (str(e.get('log_date')), e['log_id']))[0] for v in vs]
    json.dump({'candidates': len(c), 'vehicles': len(vs), 'b2a_excluded': len(b2a)},
              open(os.path.join(out, '_meta.json'), 'w'), indent=1)
    print('candidates %d logs, %d vehicles (B2a vehicles excluded: %d)' % (len(c), len(vs), len(b2a)), flush=True)
    n_dl = n_ok = 0
    for e in order:
        if n_ok >= N_TARGET or n_dl >= N_DL_MAX:
            break
        dst = os.path.join(out, e['log_id'] + '.json')
        if os.path.exists(dst):
            n_dl += 1
            n_ok += bool(json.load(open(dst)).get('eligible'))
            continue
        tmp = os.path.join(out, '_tmp.ulg')
        r = {'log_id': e['log_id'], 'vehicle_uuid': e.get('vehicle_uuid'), 'eligible': False}
        try:
            req = urllib.request.urlopen(e['download_url'], timeout=600)
            size = float(req.headers.get('Content-Length') or 0)
            if size > MAX_BYTES:
                r['note'] = 'skipped: %.0f MB' % (size/1e6)
            else:
                with open(tmp, 'wb') as fh:
                    fh.write(req.read())
                r = measure(tmp, e)
        except Exception as ex:
            r['note'] = 'error: %s' % ex
        if os.path.exists(tmp):
            os.remove(tmp)
        json.dump(r, open(dst, 'w'), indent=1)
        n_dl += 1
        n_ok += bool(r.get('eligible'))
        print('%3d %s %s %s' % (n_dl, e['log_id'], 'ok sigma %.3f' % r['sigma'] if r.get('eligible') else '',
                                r.get('note', '')), flush=True)
        time.sleep(DELAY)
    print('downloads %d, eligible %d' % (n_dl, n_ok), flush=True)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
