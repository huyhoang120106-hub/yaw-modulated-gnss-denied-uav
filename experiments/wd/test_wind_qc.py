"""Test of wind_qc.py (WQC_criteria.md gate G4). Run: python3 experiments/wd/test_wind_qc.py"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wind_qc as Q  # noqa: E402

fs = 20.0
rng = np.random.default_rng(1)
n = int(1600*fs)
base = np.vstack([8 + rng.normal(0, 1.5, n), 2 + rng.normal(0, 1.0, n), rng.normal(0, 0.5, n)])
base = np.round(base*100)/100                       # cm/s resolution as the stored data

# 1 clean data: nothing flagged, unchanged within rounding, accepted
c, i = Q.qc_segment(base, fs)
assert i['ok'] and i['stuck'] == 0 and i['spike'] < 5e-3, i   # Gaussian beyond 3.5 sd: about 5e-4 per component per pass
assert np.abs(c - base).max() < 10, 'clean data barely touched'
print('test_wind_qc 1: clean: spike fraction %.5f, stuck %.5f, ok' % (i['spike'], i['stuck']))

# 2 isolated spikes (1, 2, 3 samples) are replaced; a 4-sample excursion is a trend and kept
w = base.copy()
w[0, 1000] = 199.6
w[1, 5000:5002] = -60
w[0, 9000:9003] = 80
w[0, 20000:20004] = 30
c, i = Q.qc_segment(w, fs)
assert abs(c[0, 1000] - 8) < 6 and np.all(np.abs(c[1, 5000:5002] - 2) < 6) and np.all(np.abs(c[0, 9000:9003] - 8) < 6)
assert np.all(c[0, 20000:20004] == 30), 'four consecutive outliers are a local trend, not a spike'
print('test_wind_qc 2: spikes of 1-3 samples replaced, 4-sample trend kept')

# 3 a stuck run (the WFIP2 fault: 25.00 on every axis for 2 s) is flagged and interpolated
w = base.copy()
w[:, 3000:3040] = 25.0
c, i = Q.qc_segment(w, fs)
assert i['stuck'] >= 40/n and np.all(np.abs(c[0, 3000:3040] - 8) < 6), i
print('test_wind_qc 3: stuck run of 40 samples flagged (%.5f) and interpolated' % i['stuck'])

# 4 rejection above 1 %: stuck runs over 2 % of the samples
w = base.copy()
for s in range(0, n, 4000):
    w[:, s:s + 100] = 25.0
c, i = Q.qc_segment(w, fs)
assert not i['ok'] and i['flag'] > 0.01, i
print('test_wind_qc 4: %.3f flagged -> rejected' % i['flag'])

# 5 a zero-variance component (MoTUS vertical) is left as is
w = base.copy()
w[2] = 0
c, i = Q.qc_segment(w, fs)
assert np.all(c[2] == 0) and i['ok']
print('test_wind_qc 5: zero vertical untouched')
print('test_wind_qc: pass')
