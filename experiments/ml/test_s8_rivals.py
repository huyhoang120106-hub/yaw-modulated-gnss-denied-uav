"""Planted tests of s8_rivals.py (S78_criteria.md Section 16). python3 -I test_s8_rivals.py"""
import copy
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as E  # noqa: E402
import s8_rivals as V  # noqa: E402

N = 600
rng = np.random.default_rng(3)
s = np.exp(rng.normal(-1, 0.6, N))
base = 100*s**-0.5*np.exp(rng.normal(0, 0.15, N))


def world(first, gain):
    """Flights whose true run is gain[f] x base; own bound of e2cm5 at the grid scale c stops at c x 60 m (constant)."""
    seg = pd.DataFrame(dict(seed=first + np.arange(N), source=np.where(np.arange(N) % 2, 'asit_z26', 'wfip2_z21'), day=20200101 + np.arange(N) // 12))
    seg['class'] = 'light'
    rows, ws = [], []
    for f in V.FLYERS:
        L = gain[f]*base
        d = dict(seed=seg.seed, flyer=f, cls='light', L20=L, L50=2*L)
        for W, m in ((20, 1), (50, 2)):
            for i, c in enumerate(E.CF):
                D = 60*m/c                      # a larger scale widens the bound: it stops earlier
                d[f'ds{W}_{i + 1}'], d[f'dg{W}_{i + 1}'] = D, np.maximum(0.0, D - m*L)
        rows.append(pd.DataFrame(d))
        ws.append(pd.DataFrame(dict(flyer=f, seed=seg.seed, s60=s if f not in V.NO_WIND else np.nan)))
    return pd.concat(rows, ignore_index=True), pd.concat(ws, ignore_index=True), seg


G = dict(e2cm5=1.3, e0cm5=1.1, iaer1005=1.0, vb5=0.95, e0p_def=0.9)
ft, ws, seg = world(94001, G)
Z = V.freeze(ft, ws, seg)

# 1 at most A_LOST lost for every rule, and the next larger k loses one more
for W in E.WV:
    for f, r in V.pairs():
        z = Z['rules'][f'W{W}'][f'{f}:{r}']
        L, x = V.column(ft, ws, seg, f, W)
        assert z['lost_n'] == V.A_LOST, (f, r, z)
        assert V.score(r, L, x, z['k']*(1 + 1e-6), z['p'])[1].sum() == V.A_LOST + 1
# 2 the law of the world is recovered; the wind rule beats the fixed one; the strongest rule is never on e2cm5
z = Z['rules']['W20']
assert abs(z['e2cm5:wstd']['p'] - 0.5) < 0.03 and z['e2cm5:wstd']['mean_S'] > 1.1*z['e2cm5:fixed']['mean_S']
assert Z['best'] == dict(W20='e0cm5:wstd', W50='e0cm5:wstd') and 'e0p_def:wstd' not in z
# 3 hand values: std of a ramp, only the last 60 s before the entry, no value without an entry
t = np.arange(200.0)
w = np.vstack([np.where(t < 100, 50.0, np.sin(t)), np.zeros(200), np.full(200, 9.0)])
k = (t <= 170.5) & (t > 110.5)
assert k.sum() == 60 and abs(V.wind_std(t, w, 170.5) - np.sqrt(np.sin(t[k]).var()/2)) < 1e-12
assert np.isnan(V.wind_std(t, w, np.nan)) and np.isnan(V.wind_std(t[:4], w[:, :4], 170.0))
# 4 judge on other seeds: planted lead, planted tie, planted loss
cal = dict(version='v5d', flyers=dict(e2cm5=dict(W20=dict(idx=9), W50=dict(idx=9))))
f8, w8, s8 = world(93201, G)
_, T = V.judge(f8, w8, s8, cal, Z)
S = np.where(1.3*base > 60, 60.0, 0.0)
assert abs(T[(20, 'e2cm5', 'fixed')][0] - S.mean()/V.score('fixed', 1.3*base, s, z['e2cm5:fixed']['k'], 0)[0].mean()) < 1e-9
Zt = copy.deepcopy(Z)
for W, m in ((20, 1), (50, 2)):
    Zt['rules'][f'W{W}']['e2cm5:fixed'].update(k=60.0*m, p=0.0)
    Zt['rules'][f'W{W}']['iaer1005:fixed'].update(k=20.0*m, p=0.0)
    Zt['rules'][f'W{W}']['vb5:wstd'].update(k=60.0*m*np.exp(-0.5), p=0.5)
_, T = V.judge(f8, w8, s8, cal, Zt)
assert T[(20, 'e2cm5', 'fixed')][0] == 1 and T[(20, 'e2cm5', 'fixed')][3] == 'PAR'
assert T[(20, 'iaer1005', 'fixed')][3] == 'WIN'
f9 = f8.copy()
f9.loc[f9.flyer == 'e2cm5', [c for c in f9 if c.startswith('dg')]] = 1.0        # e2cm5 always lost
f9.loc[(f9.flyer == 'e2cm5') & (f9.seed % 10 == 0), [c for c in f9 if c.startswith('dg')]] = 0.0
assert V.judge(f9, w8, s8, cal, Zt)[1][(20, 'iaer1005', 'fixed')][3] == 'LOSE'
# 5 a flight without an entry (no export values, no wind value) is lost under every rule
f7, w7 = f8.copy(), w8.copy()
f7.loc[(f7.seed == 93205) & (f7.flyer == 'vb5'), ['L20', 'L50']] = np.nan
w7.loc[(w7.seed == 93207) & (w7.flyer == 'vb5'), 's60'] = np.nan
L, x = V.column(f7, w7, s8, 'vb5', 20)
assert V.score('fixed', L, x, 1.0, 0)[1][4] and V.score('wstd', L, x, 1.0, 0.5)[1][6]


# 6 guards: wrong seed block, a missing wind row, a file of another version
def raises(fn, *a):
    try:
        fn(*a)
    except ValueError:
        return True
    return False


assert raises(V.freeze, f8, w8, s8) and raises(V.judge, ft, ws, seg, cal, Z)
assert raises(V.freeze, ft, ws.iloc[1:], seg)
assert raises(V.judge, f8, w8, s8, cal, dict(Z, format='x')) and raises(V.judge, f8, w8, s8, dict(cal, version='v5b'), Z)
print('test_s8_rivals: ALL PASS')
