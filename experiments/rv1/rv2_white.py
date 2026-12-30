"""Stage RV2 (analysis/staged/env/RV2_criteria.md): whiteness of the post-filter vibration of the healthy
vehicles of RV1b / RV1c. Usage: python3 -I rv2_white.py <dir with RV1b / RV1c JSON> <dir with RV1c JSON> <out dir>
Downloads each healthy log (PX4 Flight Review) into <out dir>/logs (kept), measures, prints the table."""
import glob
import json
import os
import sys
import urllib.request

import numpy as np
from pyulog import ULog

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rv1_measure as rv1   # noqa: E402  (segments and topics exactly as RV1)

URL = 'https://review.px4.io/download?log=%s'
B_LIST = (8, 40)               # CHECK: block lengths (samples) for the long-run variance
HP_S = 1.0                     # CHECK: [s] centred moving average removed (the flight's slow motion)
RHO_MAX = 0.1                  # CHECK: RV2 rule, |lag-1 autocorrelation| for WHITE
Q_BAND = (0.5, 2.0)            # CHECK: reported band of q = v_40 / w


def healthy_ids(dirs):
    ids = []
    for d in dirs:
        for f in sorted(glob.glob(os.path.join(d, '*.json'))):
            j = json.load(open(f))
            if j.get('healthy'):
                ids.append(j['log_id'])
    return sorted(set(ids))


def series(path, n_ax=2):
    """Steady-segment accelerometer runs (as RV1.measure): list of (ax, ay) arrays (n_ax 3: (ax, ay, az), stage S5),
    and the sample rate."""
    u = ULog(path, rv1.TOPICS)
    sc = rv1.topic(u, 'sensor_combined')
    g = rv1.topic(u, 'vehicle_gps_position', 'sensor_gps')
    ld = rv1.topic(u, 'vehicle_land_detected')
    lp = rv1.topic(u, 'vehicle_local_position')
    ts = sc['timestamp']*1e-6
    dts = np.diff(ts)
    rate = 1.0/np.median(dts)
    tl, landed = ld['timestamp'], ld['landed']
    air = lambda t: landed[np.clip(np.searchsorted(tl, t, side='right') - 1, 0, None)] == 0
    t = lp['timestamp']
    gi = np.clip(np.searchsorted(g['timestamp'], t, side='right') - 1, 0, None)
    eph = g['eph'][gi] if 'eph' in g.keys() else np.zeros(t.size)
    m = air(t) & (g['fix_type'][gi] >= 3) & (eph <= rv1.EPH_MAX) & (np.abs(lp['vz']) < rv1.VD_MAX)
    segs = [(a, b) for a, b in rv1.runs(m, t*1e-6) if b - a >= rv1.SEG_MIN]
    acc = [sc['accelerometer_m_s2[%d]' % i] for i in range(n_ax)]
    out = []
    for a, b in segs:
        k = np.where((ts >= a) & (ts <= b))[0]
        if k.size < 2:
            continue
        brk = np.where(np.diff(ts[k]) > rv1.GAP_F*np.median(dts))[0]
        for r in np.split(k, brk + 1):
            if r.size > 4*rate:
                out.append(tuple(a[r] for a in acc))
    return out, rate


def measure(runs, rate):
    n_hp = int(round(HP_S*rate)) | 1
    ker = np.ones(n_hp)/n_hp
    res = []
    for i in range(2):
        H, W, V = [], [], {b: [] for b in B_LIST}
        for r in runs:
            a = r[i].astype(float)
            ma = np.convolve(a, ker, mode='valid')
            h = a[n_hp//2:n_hp//2 + ma.size] - ma
            H.append(h)
            W.append(np.diff(a))
            for b in B_LIST:
                nb = h.size//b
                if nb > 10:
                    V[b].append(h[:nb*b].reshape(nb, b).mean(axis=1))
        h = np.concatenate(H)
        h0 = np.concatenate([x - x.mean() for x in H])
        c0 = float(np.mean(h0**2))
        rho = []
        for lag in (1, 2):
            num = sum(float(np.sum((x - x.mean())[:-lag]*(x - x.mean())[lag:])) for x in H)
            den = sum(float(x.size - lag) for x in H)
            rho.append(num/den/c0)
        w = float(np.mean(np.concatenate(W)**2)/2)
        v = {b: float(b*np.var(np.concatenate(V[b]))) for b in B_LIST}
        res.append({'c0': c0, 'rho1': rho[0], 'rho2': rho[1], 'w': w, 'v': v, 'q': v[40]/w, 'n': int(h.size)})
    return res


def main(d1, d2, out):
    os.makedirs(os.path.join(out, 'logs'), exist_ok=True)
    ids = healthy_ids([d1, d2])
    print('RV2: %d healthy vehicles' % len(ids), flush=True)
    rows = []
    for lid in ids:
        p = os.path.join(out, 'logs', lid + '.ulg')
        if not os.path.exists(p):
            with urllib.request.urlopen(URL % lid, timeout=600) as rq, open(p, 'wb') as f:
                f.write(rq.read())
        try:
            runs, rate = series(p)
            if not runs:
                print('%s: no steady run' % lid, flush=True)
                continue
            m = measure(runs, rate)
        except Exception as e:      # a log that cannot be read is reported, not hidden
            print('%s: not measurable (%s)' % (lid, e), flush=True)
            continue
        rows.append((lid, rate, m))
        print('%s rate %.0f Hz | x: rho1 %+.2f rho2 %+.2f q %.2f (w %.3f, v8 %.3f, v40 %.3f) | y: rho1 %+.2f rho2 %+.2f q %.2f' % (
            lid, rate, m[0]['rho1'], m[0]['rho2'], m[0]['q'], m[0]['w'], m[0]['v'][8], m[0]['v'][40],
            m[1]['rho1'], m[1]['rho2'], m[1]['q']), flush=True)
        json.dump({'log_id': lid, 'rate': rate, 'axes': m}, open(os.path.join(out, lid + '.json'), 'w'))
    rho = np.array([[m[0]['rho1'], m[1]['rho1']] for _, _, m in rows])
    q = np.array([[m[0]['q'], m[1]['q']] for _, _, m in rows])
    white = len(rows) > 0 and bool(np.all(np.abs(rho) <= RHO_MAX))
    print('measured %d of %d; |rho1| max %.2f, median %.2f; vehicles with |rho1| <= %.1f on both axes: %d' % (
        len(rows), len(ids), np.max(np.abs(rho)), np.median(np.abs(rho)), RHO_MAX,
        int(np.sum(np.all(np.abs(rho) <= RHO_MAX, axis=1)))))
    qm = np.median(q, axis=1)
    print('q = v40 / w per vehicle (median of axes): median %.2f, range %.2f-%.2f; outside [%.1f, %.1f]: %d of %d' % (
        np.median(qm), qm.min(), qm.max(), Q_BAND[0], Q_BAND[1], int(np.sum((qm < Q_BAND[0]) | (qm > Q_BAND[1]))), len(qm)))
    print('DECISION RV2: %s' % ('WHITE' if white else 'COLOURED'))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
