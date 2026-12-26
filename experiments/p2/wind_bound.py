"""Wind-only escape time (diagnosis after P2): a vehicle with a perfect IMU, perfect drag model
and perfect wind at the loss still drifts by the integral of the wind change after the loss,
because the absolute wind is not observable from IMU + drag. First time the drift exceeds W/2.
MoTUS calibration/dev days (data/motus_days.csv), 20 days x 25 random starts, rng 92101.
Reference wind: the instantaneous wind at the loss ('inst') or its 10 s mean ('mean10').
Usage: python3 wind_bound.py
"""
import csv

import numpy as np

FS, HOR = 20, 300
rng = np.random.default_rng(92101)
days = [r['day'] for r in csv.DictReader(open('data/motus_days.csv')) if r['split'].startswith('calibration')]
res = {(n, W): [] for n in ('inst', 'mean10') for W in (20, 50)}
for d in rng.choice(days, 20, replace=False):
    a = np.loadtxt('results/wpn_motus/motus_%s_anem7.csv' % d, delimiter=',')[:, :2]
    for _ in range(25):
        k = rng.integers(10*FS, len(a) - HOR*FS - 1)
        seg = a[k:k + HOR*FS]
        for n, wr in (('inst', a[k]), ('mean10', a[k - 10*FS:k].mean(0))):
            e = np.hypot(*(np.cumsum(seg - wr, axis=0)/FS).T)
            for W in (20, 50):
                i = np.argmax(e > W/2)
                res[(n, W)].append(i/FS if e[i] > W/2 else HOR)
for (n, W), x in res.items():
    x = np.array(x)
    print('%-6s W %d: median %.1f s (p25 %.1f, p75 %.1f) -> L at 5 m/s %.0f m'
          % (n, W, np.median(x), np.percentile(x, 25), np.percentile(x, 75), 5*np.median(x)))
