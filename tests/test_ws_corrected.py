"""Stage WSC: the law fitted through the estimator's response, on a synthetic wind of known law
(python3 tests/test_ws_corrected.py)."""
import math
import os
import sys
import numpy as np
from scipy.signal import lfilter
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'wd'))
import ws_corrected as C
import ws_check as W

# closed forms against a long simulation: GM (T 20 s) and random walk through a low-pass of 10 s
rng = np.random.default_rng(3)
fs, n, te = 20.0, int(20000*20), 10.0
a = math.exp(-1/(20.0*fs))
g = lfilter([math.sqrt(1 - a*a)], [1, -a], rng.standard_normal(n))
lp = lambda x: lfilter([1 - math.exp(-1/(te*fs))], [1, -math.exp(-1/(te*fs))], x, axis=-1)
x = lp(g)[int(200*fs):]
for L in (1, 10, 60):
    k = int(L*fs)
    emp = np.mean((x[k:] - x[:-k])**2)/2
    assert abs(emp/C.sf_gm_lp(L, 20.0, te) - 1) < 0.15, 'GM closed form at lag %d' % L
# random walk: one realisation's structure function is too noisy; average over 200 independent series
rw = np.cumsum(rng.standard_normal((200, int(600*fs))), axis=1)*math.sqrt(1/fs)
x = lp(rw)[:, int(100*fs):]
for L in (1, 10, 60):
    k = int(L*fs)
    emp = np.mean((x[:, k:] - x[:, :-k])**2)/2
    assert abs(emp/C.sf_rw_lp(L, te) - 1) < 0.15, 'RW closed form at lag %d: %.3f vs %.3f' % (L, emp, C.sf_rw_lp(L, te))
# recovery and honesty on segments with a slow estimate (te 10 s), noise 0.5 m/s
n = int(1600*fs)
T, sig, q = 20.0, 1.0, 0.08
ns = 80
r2 = np.random.default_rng(4)
laws2, lawsc, n2, nc = [], [], [], []
for i in range(ns):
    a = math.exp(-1/(T*fs))
    gs = lfilter([sig*math.sqrt(1 - a*a)], [1, -a], r2.standard_normal((2, n)), axis=1)
    rws = np.cumsum(r2.standard_normal((2, n)), axis=1)*q*math.sqrt(1/fs)
    seg = np.array([[6.0], [1.0]]) + gs + rws
    m2, mc, e2, ec, l2, lc = C.one(seg, te, 0.5, r2)
    laws2.append(l2)
    lawsc.append(lc)
    n2.append(e2[2])
    nc.append(ec[2])
l2, lc = np.median(laws2, axis=0), np.median(lawsc, axis=0)
rho2, rhoc = np.median(n2)/W.MED_CHI2, np.median(nc)/W.MED_CHI2
print('S2 law sig2 %.2f T %.1f q %.3f rho %.2f | S2c law sig2 %.2f T %.1f q %.3f rho %.2f' % (*l2, rho2, *lc, rhoc))
err2 = abs(math.log(l2[1]/T)) + abs(math.log(max(l2[0], 1e-6)/sig**2))
errc = abs(math.log(lc[1]/T)) + abs(math.log(max(lc[0], 1e-6)/sig**2))
assert errc < err2, 'S2c recovers the gust law better than S2 through a slow estimate'
assert abs(lc[2]/q - 1) < 0.5, 'S2c random walk q %.3f vs %.3f' % (lc[2], q)
assert 0.7 <= rhoc <= 1.4, 'S2c honest'
print('test_ws_corrected PASS')
