"""Stage RV1b (analysis/staged/env/RV1b_criteria.md): health of the 40 RV1 vehicles by PX4's own criteria,
and the white-noise level of the healthy subset.
Usage: python3 -I rv1b_health.py <dbinfo.json> <RV1.md> <out dir>
For each RV1 log (IDs read from RV1.md), downloaded again, parsed, deleted:
  H1 (PX4 Flight Review documentation, "Raw Acceleration": "as a rule of thumb if the z-axis graph is
     touching the x/y-axis graph during hover or slow flight, the vibration levels are too high"):
     over the in-air steady samples (as RV1) with ground speed < SLOW, TOUCH if
     P_HI(max(|a_x|, |a_y|)) >= P_LO(|a_z|)  (sensor_combined, the data of that plot);
     not evaluable with fewer than MIN_SLOW s of such samples.
  H2 (PX4 documentation: vibration "may lead to sensor clipping"): accelerometer clipping counted in
     vehicle_imu_status (accel_clipping) while in air; not evaluable if the topic is absent.
  healthy = H1 evaluable and not TOUCH, and H2 no clipping (or not evaluable).
sigma: as RV1 (E1G_PRE's per-sample white variance over the steady segments).
"""
import gzip
import json
import os
import re
import sys
import time
import urllib.request

import numpy as np
from pyulog import ULog

SEG_MIN, GAP, EPH_MAX, VD_MAX = 60.0, 1.0, 5.0, 1.0   # as P1 / RV1
GAP_F = 1.5            # as RV1
SLOW = 2.0             # [m/s] CHECK: "hover or slow flight" (as P1's moving threshold)
MIN_SLOW = 30.0        # [s] CHECK: slow samples needed for H1
P_HI, P_LO = 99.9, 0.1 # CHECK: the visual "touching" read as the 99.9 % / 0.1 % percentiles (single spikes ignored)
DELAY = 6.0
MAX_BYTES = 300e6
TOPICS = ['sensor_combined', 'vehicle_land_detected', 'vehicle_local_position', 'vehicle_gps_position',
          'sensor_gps', 'vehicle_imu_status']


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


def health(path, lid):
    r = {'log_id': lid}
    u = ULog(path, TOPICS)
    sc, g = topic(u, 'sensor_combined'), topic(u, 'vehicle_gps_position', 'sensor_gps')
    ld, lp = topic(u, 'vehicle_land_detected'), topic(u, 'vehicle_local_position')
    ts = sc['timestamp']*1e-6
    tl, landed = ld['timestamp'], ld['landed']
    air = lambda t: landed[np.clip(np.searchsorted(tl, t, side='right') - 1, 0, None)] == 0
    t = lp['timestamp']
    gi = np.clip(np.searchsorted(g['timestamp'], t, side='right') - 1, 0, None)
    eph = g['eph'][gi] if 'eph' in g.keys() else np.zeros(t.size)
    m = air(t) & (g['fix_type'][gi] >= 3) & (eph <= EPH_MAX) & (np.abs(lp['vz']) < VD_MAX)
    segs = [(a, b) for a, b in runs(m, t*1e-6) if b - a >= SEG_MIN]
    sel = np.zeros(ts.size, bool)
    for a, b in segs:
        sel |= (ts >= a) & (ts <= b)
    ax, ay, az = (sc['accelerometer_m_s2[%d]' % i] for i in range(3))
    dts = np.diff(ts)
    ok = sel[1:] & sel[:-1] & (dts <= GAP_F*np.median(dts))
    r['sigma'] = float(np.sqrt(np.mean([np.mean(np.diff(ax)[ok]**2)/2, np.mean(np.diff(ay)[ok]**2)/2])))
    li = np.clip(np.searchsorted(t, sc['timestamp'], side='right') - 1, 0, t.size - 1)
    spd = np.hypot(lp['vx'][li], lp['vy'][li])
    slow = sel & (spd < SLOW)
    r['slow_s'] = float(slow.sum()*np.median(dts))
    if r['slow_s'] >= MIN_SLOW:
        hi = float(np.percentile(np.maximum(np.abs(ax[slow]), np.abs(ay[slow])), P_HI))
        lo = float(np.percentile(np.abs(az[slow]), P_LO))
        r['h1_xy_hi'], r['h1_z_lo'] = hi, lo
        r['h1'] = 'TOUCH' if hi >= lo else 'separated'
    else:
        r['h1'] = 'not evaluable'
    st = topic(u, 'vehicle_imu_status')
    if st is not None and any(k.startswith('accel_clipping') for k in st.keys()):
        ks = [k for k in st.keys() if k.startswith('accel_clipping')]
        tsi = st['timestamp']
        ina = air(tsi)
        tot = 0.0
        for k in ks:
            c = st[k].astype(float)
            d = np.diff(c)
            d = np.where(d < 0, 0, d)          # counters may reset
            tot += float(d[ina[1:]].sum())
        r['clip_in_air'] = tot
        r['h2'] = 'CLIPPING' if tot > 0 else 'no clipping'
    else:
        r['h2'] = 'not evaluable'
    r['healthy'] = r['h1'] == 'separated' and r['h2'] != 'CLIPPING'
    return r


def main(db_path, rv1_md, out):
    os.makedirs(out, exist_ok=True)
    raw = open(db_path, 'rb').read()
    if raw[:2] == b'\x1f\x8b':
        raw = gzip.decompress(raw)
    db = {e['log_id']: e for e in json.loads(raw)}
    ids = re.findall(r'\| ([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}) \|', open(rv1_md).read())
    print('RV1 logs: %d' % len(ids), flush=True)
    for i, lid in enumerate(ids):
        dst = os.path.join(out, lid + '.json')
        if os.path.exists(dst):
            continue
        tmp = os.path.join(out, '_tmp.ulg')
        r = {'log_id': lid, 'healthy': False}
        try:
            req = urllib.request.urlopen(db[lid]['download_url'], timeout=600)
            with open(tmp, 'wb') as fh:
                fh.write(req.read())
            r = health(tmp, lid)
        except Exception as ex:
            r['note'] = 'error: %s' % ex
        if os.path.exists(tmp):
            os.remove(tmp)
        json.dump(r, open(dst, 'w'), indent=1)
        print('%2d %s sigma %s H1 %s H2 %s' % (i + 1, lid, r.get('sigma'), r.get('h1'), r.get('h2')), flush=True)
        time.sleep(DELAY)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
