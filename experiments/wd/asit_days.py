"""Stage WD (analysis/staged/env/WD_plan.md): ASIT offshore tower (Zenodo 12802958, CC BY 4.0) day classification
and calibration/dev / test split by the P1 rules R1-R4 (analysis/staged/P1_rules.md), from the record statistics
only (wind speed adjusted to 10 m, U10, one row per 20-min record in ASIT_TKE_Data_Rev2.mat). No segment content is
looked at. R3 for 20-min records: a day is classified with at least 36 records (12 h).
Usage: python3 asit_days.py <ASIT_TKE_Data_Rev2.mat> <out csv>
"""
import csv
import os
import sys
from datetime import datetime, timedelta

import numpy as np
import scipy.io

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'p1'))
from wind_classify import NAMES, cls, ALPHA, Z_FLY  # R1 classes at the 20 m flight altitude, R2 profile

REC_MIN = 36                         # R3 for 20-min records (12 h)
Z_U10 = 10.0                         # U10 is the speed adjusted to 10 m (dataset description)


def mtime_day(t):
    return (datetime.fromordinal(int(t)) - timedelta(days=366)).strftime('%Y-%m-%d')


def main(mat, out):
    d = scipy.io.loadmat(mat, squeeze_me=True)
    t = np.asarray(d['Mtime'], float)
    u = np.asarray(d['U10'], float)*(Z_FLY/Z_U10)**ALPHA
    days = {}
    for ti, ui in zip(t, u):
        if np.isfinite(ui):
            days.setdefault(mtime_day(ti), []).append(ui)
    rows = []
    for day in sorted(days):
        m = np.array(days[day])
        r = {'day': day, 'n_20min': m.size, 'median_20min_mean': float(np.median(m)),
             'p90': float(np.percentile(m, 90)), 'max': float(m.max())}
        for k in NAMES:
            r['frac_' + k] = float(np.mean([cls(x, ALPHA) == k for x in m]))
        r['class'] = cls(r['median_20min_mean'], ALPHA) if m.size >= REC_MIN else 'short'
        rows.append(r)
    for k in NAMES:                  # R4: per class, sorted by the median, alternate
        ds = sorted([r for r in rows if r['class'] == k], key=lambda r: (r['median_20min_mean'], r['day']))
        for i, r in enumerate(ds):
            r['split'] = 'calibration/dev' if i % 2 == 0 else 'test'
    for r in rows:
        r.setdefault('split', 'unused (short)')
    keys = ['day', 'class', 'n_20min', 'median_20min_mean', 'p90', 'max'] + ['frac_' + k for k in NAMES] + ['split']
    with open(out, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(keys)
        for r in rows:
            w.writerow([('%.2f' % r[k]) if isinstance(r[k], float) else r[k] for k in keys])
    for k in NAMES + ('short',):
        n = [r for r in rows if r['class'] == k]
        print(k, len(n), 'days;', sum(r['split'] == 'test' for r in n), 'test')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
