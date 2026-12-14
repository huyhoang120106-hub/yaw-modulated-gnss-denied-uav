"""Stage MG0 (analysis/staged/mag/MG0_criteria.md): magnetic total-field contrast vs repeatability in public
PX4 logs. Usage: python3 -I mg0_px4logs.py <dbinfo.json(.gz)> <work dir> [n_logs]
Writes <work dir>/mg0_logs.csv (one row per log) and prints the verdict."""
import csv
import gzip
import json
import os
import random
import sys
import urllib.request

import numpy as np
from pyulog import ULog
from scipy.spatial import cKDTree

SEED_SAMPLE = 92951      # CHECK: log sample
SEED_PAIRS = 92952       # CHECK: pair subsample
N_LOGS = 60              # CHECK
MAX_MB = 150             # CHECK
DZ = 1.5                 # CHECK [m] same height
DT_MIN = 30.0            # CHECK [s] pairs at least this far apart in time
D_REV = 1.5              # CHECK [m] revisit radius
D_SIG = (10.0, 30.0)     # CHECK [m] signal band
N_MAXP = 20000           # CHECK pairs per class
R_USE = 3.0              # CHECK usable ratio
MIN_REV, MIN_SIG = 50, 200   # CHECK eligibility
GA2NT = 1e5


def eligible(x):
    if x.get('mav_type') != 'Quadrotor' or x.get('sys_hw') != 'PX4_FMU_V5':
        return False
    if not 300 <= (x.get('duration_s') or 0) <= 3600:
        return False
    return sum(d for m, d in (x.get('flight_mode_durations') or []) if m == 3) >= 180


def rsd(v):
    v = np.asarray(v)
    return 1.4826 * np.median(np.abs(v - np.median(v)))


def topic(u, *names):
    for n in names:
        for d in u.data_list:
            if d.name == n and d.multi_id == 0:
                return d.data
    return None


def measure(path):
    u = ULog(path, ['vehicle_magnetometer', 'sensor_combined', 'vehicle_local_position',
                    'vehicle_land_detected'])
    m = topic(u, 'vehicle_magnetometer')
    if m is not None and 'magnetometer_ga[0]' in m:
        tm, B = m['timestamp'], np.c_[[m['magnetometer_ga[%d]' % i] for i in range(3)]].T
    else:
        m = topic(u, 'sensor_combined')
        if m is None or 'magnetometer_ga[0]' not in m:
            return None
        tm, B = m['timestamp'], np.c_[[m['magnetometer_ga[%d]' % i] for i in range(3)]].T
    F = np.linalg.norm(B, axis=1) * GA2NT
    lp = topic(u, 'vehicle_local_position')
    if lp is None:
        return None
    ok = (lp['xy_valid'] > 0) & (lp['z_valid'] > 0)
    tp, x, y, z = lp['timestamp'][ok], lp['x'][ok], lp['y'][ok], lp['z'][ok]
    if len(tp) < 100:
        return None
    h = -(z - z[0])
    air = h >= 3.0
    ld = topic(u, 'vehicle_land_detected')
    if ld is not None and 'landed' in ld:
        idx = np.searchsorted(ld['timestamp'], tp, side='right') - 1
        landed = np.where(idx >= 0, ld['landed'][np.clip(idx, 0, None)], 1)
        air = air & (landed == 0)
    t0 = max(tm[0], tp[0])
    bins_m = ((tm - t0) // 1_000_000).astype(int)
    bins_p = ((tp - t0) // 1_000_000).astype(int)
    rows = {}
    for b in np.unique(bins_p[air & (bins_p >= 0)]):
        sp = (bins_p == b) & air
        sm = bins_m == b
        if sm.sum() < 3 or sp.sum() < 3:
            continue
        rows[b] = (b, x[sp].mean(), y[sp].mean(), z[sp].mean(), F[sm].mean())
    if len(rows) < 60:
        return None
    a = np.array(list(rows.values()))
    tree = cKDTree(a[:, 1:3])
    pr = tree.query_pairs(D_SIG[1], output_type='ndarray')
    if len(pr) == 0:
        return None
    i, j = pr[:, 0], pr[:, 1]
    dh = np.hypot(a[i, 1] - a[j, 1], a[i, 2] - a[j, 2])
    keep = (np.abs(a[i, 3] - a[j, 3]) <= DZ) & (np.abs(a[i, 0] - a[j, 0]) >= DT_MIN)
    dF = a[i, 4] - a[j, 4]
    rng = np.random.default_rng(SEED_PAIRS)
    rev = np.flatnonzero(keep & (dh <= D_REV))
    sig = np.flatnonzero(keep & (dh >= D_SIG[0]) & (dh <= D_SIG[1]))
    if len(rev) > N_MAXP:
        rev = rng.choice(rev, N_MAXP, replace=False)
    if len(sig) > N_MAXP:
        sig = rng.choice(sig, N_MAXP, replace=False)
    out = dict(n_bins=len(a), n_rev=len(rev), n_sig=len(sig), h_med=float(np.median(-(a[:, 3] - z[0]))),
               F_med=float(np.median(a[:, 4])))
    if len(rev) < MIN_REV or len(sig) < MIN_SIG:
        out.update(eligible=0)
        return out
    s_rep = rsd(dF[rev]) / np.sqrt(2)
    s_far = rsd(dF[sig]) / np.sqrt(2)
    S = float(np.sqrt(max(s_far ** 2 - s_rep ** 2, 0.0)))
    out.update(eligible=1, sigma_rep=float(s_rep), sigma_far=float(s_far), S=S,
               R=S / s_rep if s_rep > 0 else np.inf)
    return out


def main():
    db, work = sys.argv[1], sys.argv[2]
    n = int(sys.argv[3]) if len(sys.argv) > 3 else N_LOGS
    os.makedirs(work, exist_ok=True)
    op = gzip.open if open(db, 'rb').read(2) == b'\x1f\x8b' else open
    d = json.load(op(db, 'rt'))
    ids = sorted(x['log_id'] for x in d if eligible(x))
    url = {x['log_id']: x.get('download_url') for x in d}
    pick = random.Random(SEED_SAMPLE).sample(ids, n)
    res = []
    for k, lid in enumerate(pick):
        row = dict(log_id=lid, status='ok')
        f = os.path.join(work, lid + '.ulg')
        try:
            req = urllib.request.urlopen(url[lid] or 'https://review.px4.io/download?log=' + lid, timeout=120)
            size = int(req.headers.get('Content-Length') or 0)
            if size > MAX_MB * 1e6:
                row['status'] = 'too_big'
            else:
                with open(f, 'wb') as fh:
                    fh.write(req.read())
                r = measure(f)
                row.update(r if r is not None else dict(status='no_data'))
        except Exception as e:      # noqa: BLE001  (counted, not hidden)
            row['status'] = 'error:' + type(e).__name__
        finally:
            if os.path.exists(f):
                os.remove(f)
        res.append(row)
        print(k + 1, lid, row.get('status'), row.get('eligible'), row.get('R'), flush=True)
    keys = sorted({k for r in res for k in r})
    with open(os.path.join(work, 'mg0_logs.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, keys)
        w.writeheader()
        w.writerows(res)
    el = [r for r in res if r.get('eligible') == 1]
    print('logs %d, parsed %d, eligible %d' % (len(res), sum(r['status'] == 'ok' for r in res), len(el)))
    if not el:
        print('VERDICT: no eligible log')
        return
    use = [r['R'] >= R_USE for r in el]
    share = float(np.mean(use))
    low = [r for r in el if r['h_med'] < 40]
    print('median sigma_rep %.0f nT, median S %.0f nT, median R %.2f, median height %.0f m' % (
        np.median([r['sigma_rep'] for r in el]), np.median([r['S'] for r in el]),
        np.median([r['R'] for r in el]), np.median([r['h_med'] for r in el])))
    print('usable %d / %d = %.0f %%; below 40 m: %s' % (sum(use), len(el), 100 * share,
          '%d / %d' % (sum(r['R'] >= R_USE for r in low), len(low)) if low else 'none'))
    print('VERDICT:', 'GO' if share >= 0.30 else ('WEAK' if share >= 0.10 else 'NO-GO'))


if __name__ == '__main__':
    main()
