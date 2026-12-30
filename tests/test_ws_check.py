"""Stage WS: the predictors on a synthetic wind of known layers (python3 tests/test_ws_check.py)."""
import math
import os
import sys
import numpy as np
from scipy.signal import lfilter
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'wd'))
import ws_check as W

rng = np.random.default_rng(1)
fs = W.FS
n = int(1600*fs)
layers = [(10.0, 1.0), (300.0, 0.8)]          # (tau s, sigma m/s): a known two-scale wind


def gm(tau, sig, size):
    a = math.exp(-1.0/(tau*fs))
    x = lfilter([sig*math.sqrt(1 - a*a)], [1, -a], rng.standard_normal(size), axis=-1)
    return x + sig*rng.standard_normal(size[:-1] + (1,))*a**np.arange(size[-1])   # stationary start


ns = 120
segs = 5.0*np.array([1.0, 0.0])[None, :, None] + sum(gm(t, s, (ns, 2, n)) for t, s in layers)
mags, nees, lays = [], [], []
r = np.random.default_rng(2)
for i in range(ns):
    m, ne, layM, _ = W.one(segs[i], 3.0, 0.5, r)
    mags.append([np.median(m['B1']), m['M'][2], m['B1'][2]])
    nees.append(ne['M'][2])
    lays.append([v for _, v in layM])
mags = np.array(mags)
rho = np.median(nees)/W.MED_CHI2
lay = np.median(np.array(lays), axis=0)
print('rho(120) M %.2f; median |dp(120)| M %.1f vs hold %.1f m; layer variances %s' % (
    rho, np.median(mags[:, 1]), np.median(mags[:, 2]), np.round(lay, 3)))
assert 0.6 <= rho <= 1.6, 'M honest on a wind it can represent'
assert np.median(mags[:, 1]) < np.median(mags[:, 2]), 'M predicts better than holding the low-passed estimate'
assert lay[1] > 0.3, 'the 10 s layer (variance 1.0, low-passed by 3 s) is found'
hl, lo, hi = W.hl_ratio(np.array([1.0, 2, 3, 4, 5, 6]), np.array([2.0, 4, 6, 8, 10, 12]))
assert abs(hl - 0.5) < 1e-9 and lo <= 0.5 <= hi, 'HL ratio of an exact halving'
print('test_ws_check PASS')
