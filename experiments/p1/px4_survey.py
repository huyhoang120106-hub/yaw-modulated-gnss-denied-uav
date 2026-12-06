"""Stage P1 PX4 Flight Review survey (rules R5-R6, analysis/staged/P1_rules.md).
Usage: python3 px4_survey.py <dbinfo.json[.gz]> <out dir>
Selects the sample, downloads each log from its download_url (6 s between requests, the
download_logs.py default), parses it with pyulog, writes <out dir>/<log_id>.json, deletes the
log. Re-running skips logs that already have a summary.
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

GPS_MODES = {2, 3, 4, 5}
N_V5, N_OTHER = 150, 50
MAX_BYTES = 300e6
DELAY = 6.0
SEG_MIN, GAP, EPH_MAX, VD_MAX = 60.0, 1.0, 5.0, 1.0


def load(path):
    raw = open(path, 'rb').read()
    if raw[:2] == b'\x1f\x8b':
        raw = gzip.decompress(raw)
    return json.loads(raw)


def select(db):
    c = [e for e in db if e.get('mav_type') == 'Quadrotor' and 'SITL' not in str(e.get('sys_hw'))
         and (e.get('duration_s') or 0) >= 180 and GPS_MODES & set(e.get('flight_modes') or [])]
    v5 = sorted([e for e in c if e.get('sys_hw') == 'PX4_FMU_V5'], key=lambda e: e['log_id'])
    ot = sorted([e for e in c if e.get('sys_hw') != 'PX4_FMU_V5'], key=lambda e: e['log_id'])
    rng = random.Random(92101)
    return len(c), len(v5), len(ot), rng.sample(v5, N_V5) + rng.sample(ot, N_OTHER)


def rate(t):
    return float(1e6/np.median(np.diff(t))) if t.size > 2 else None


def topic(u, *names):
    for n in names:
        for d in u.data_list:
            if d.name == n and d.multi_id == 0:
                return d.data
    return None


def runs(mask, t):
    """Contiguous True runs of mask over time t [s], gaps < GAP bridged; returns (start, end) pairs."""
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


def summarize(path, e):
    u = ULog(path)
    r = {'log_id': e['log_id'], 'sys_hw': e.get('sys_hw'), 'airframe_name': e.get('airframe_name'),
         'airframe_type': e.get('airframe_type'), 'duration_s': e.get('duration_s'),
         'reported_wind_speed': e.get('wind_speed'), 'ver': e.get('ver_sw_release')}
    names = {d.name for d in u.data_list}
    sc = topic(u, 'sensor_combined')
    r['imu_rate'] = rate(sc['timestamp']) if sc is not None else None
    for n in ('sensor_accel', 'sensor_gyro'):
        d = topic(u, n)
        r[n + '_rate'] = rate(d['timestamp']) if d is not None else None
    g = topic(u, 'vehicle_gps_position', 'sensor_gps')
    r['motors_logged'] = bool({'actuator_outputs', 'actuator_motors'} & names)
    r['wind_logged'] = bool({'wind', 'wind_estimate'} & names)
    ld = topic(u, 'vehicle_land_detected')
    lp = topic(u, 'vehicle_local_position')
    if g is None or ld is None or lp is None:
        r['note'] = 'missing topic: ' + ','.join(n for n, d in (('gps', g), ('land', ld), ('lpos', lp)) if d is None)
        return r
    r['gps_rate'] = rate(g['timestamp'])
    fx = g['fix_type']
    tl, landed = ld['timestamp'], ld['landed']
    air = lambda t: landed[np.clip(np.searchsorted(tl, t, side='right') - 1, 0, None)] == 0
    ga = air(g['timestamp'])
    r['in_air_s'] = float(sum(b - a for a, b in runs(air(lp['timestamp']), lp['timestamp']*1e-6)))
    r['gps_fix3_frac_air'] = float(np.mean(fx[ga] >= 3)) if ga.any() else 0.0
    r['rtk_float_frac'] = float(np.mean(fx == 5))
    r['rtk_fixed_frac'] = float(np.mean(fx == 6))
    r['gps_present'] = r['gps_fix3_frac_air'] >= 0.5
    t = lp['timestamp']
    gi = np.clip(np.searchsorted(g['timestamp'], t, side='right') - 1, 0, None)
    eph = g['eph'][gi] if 'eph' in g else np.zeros(t.size)
    m = air(t) & (fx[gi] >= 3) & (eph <= EPH_MAX) & (np.abs(lp['vz']) < VD_MAX)
    segs = [(a, b) for a, b in runs(m, t*1e-6) if b - a >= SEG_MIN]
    r['steady_n'] = len(segs)
    r['steady_total_s'] = float(sum(b - a for a, b in segs))
    r['steady_max_s'] = float(max([b - a for a, b in segs], default=0.0))
    if segs:
        ts = t*1e-6
        sel = np.zeros(t.size, bool)
        for a, b in segs:
            sel |= (ts >= a) & (ts <= b)
        r['steady_med_speed'] = float(np.median(np.hypot(lp['vx'][sel], lp['vy'][sel])))
        hd = lp['heading'][sel] if 'heading' in lp else None
        r['steady_heading_span_deg'] = float(np.degrees(np.ptp(np.unwrap(hd)))) if hd is not None else None
    return r


def main(db_path, out):
    os.makedirs(out, exist_ok=True)
    n_c, n_v5, n_ot, sample = select(load(db_path))
    json.dump({'candidates': n_c, 'v5': n_v5, 'other': n_ot, 'ids': [e['log_id'] for e in sample]},
              open(os.path.join(out, '_sample.json'), 'w'), indent=1)
    print('candidates %d (V5 %d, other %d); sample %d' % (n_c, n_v5, n_ot, len(sample)), flush=True)
    for e in sample:
        dst = os.path.join(out, e['log_id'] + '.json')
        if os.path.exists(dst):
            continue
        tmp = os.path.join(out, '_tmp.ulg')
        r = {'log_id': e['log_id'], 'sys_hw': e.get('sys_hw')}
        try:
            req = urllib.request.urlopen(e['download_url'], timeout=600)
            size = float(req.headers.get('Content-Length') or 0)
            if size > MAX_BYTES:
                r['note'] = 'skipped: %.0f MB' % (size/1e6)
            else:
                with open(tmp, 'wb') as fh:
                    fh.write(req.read())
                r = summarize(tmp, e)
        except Exception as ex:
            r['note'] = 'error: %s' % ex
        if os.path.exists(tmp):
            os.remove(tmp)
        json.dump(r, open(dst, 'w'), indent=1)
        print(e['log_id'], r.get('note', 'ok'), flush=True)
        time.sleep(DELAY)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
