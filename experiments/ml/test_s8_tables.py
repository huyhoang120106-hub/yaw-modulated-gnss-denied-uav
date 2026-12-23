"""Planted tests of s8_tables.py (S78_criteria.md Section 20 item 6) and of the S8 flyer order in checks/s5_check.m and ci/s8_guard.sh. Synthetic tables only, no S8 wind.
Run: python3 -I experiments/ml/test_s8_tables.py"""
import json
import os
import re
import sys

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
sys.path.insert(0, HERE)
import s78_eval as E  # noqa: E402
import s8_tables as T  # noqa: E402

cal = json.load(open(os.path.join(ROOT, 'analysis', 'staged', 'env', 'S7_calib_v5d.json')))
F8 = E.s8_flyers(cal)


def raises(f, *a):
    try:
        f(*a)
    except (ValueError, E.MonotoneError):
        return True
    return False


# --- one flyer order everywhere
txt = open(os.path.join(ROOT, 'checks', 's5_check.m')).read()
assert tuple(re.findall(r"'([^']+)'", re.search(r"flyers = \{([^}]*)\}", txt[txt.index("case 's8'"):]).group(1))) == F8
assert tuple(json.loads(re.search(r"FLYERS='(\[.*\])'", open(os.path.join(ROOT, 'ci', 's8_guard.sh')).read()).group(1))) == F8
assert tuple(int(x) for x in re.search(r"s8_tol.csv'\), \[([\d ]+)\]", txt).group(1).split()) == T.W_NEW
assert [f for _, f in T.opponents(cal)] == ['iaer1005', 'vb5', 'e0p_def_cm', 'e0cm5_pool']

# --- planted flights: 200 segments, 40 days, 3 sources. A flyer commands ds = A(W) / c and is safe if its run L = r u W is longer; E2's r is 1.5 x the others'
rng = np.random.default_rng(1)
n = 200
seg = pd.DataFrame(dict(seed=93201 + np.arange(n), source=np.array(['asit', 'motus', 'wfip2_z21_son21m'])[np.arange(n) % 3], day=20200101 + np.arange(n) % 40, u_mean_20m=5 + rng.random(n), sigma_u=1 + rng.random(n)))
seg['class'] = np.array(['light', 'moderate', 'strong'])[np.arange(n) % 3]
seg7 = seg.assign(seed=seg.seed + 800, u_mean_20m=seg.u_mean_20m + 1)
u = np.exp(0.3*rng.standard_normal(n))


def table(Ws, r=None):
    rows = []
    for f in F8:
        q = (r or {}).get(f, 1.5 if f == T.OURS else 1.0)
        x = {'seed': seg.seed, 'flyer': f, 'cls': seg['class'], 'nees60': 2.0*np.ones(n)}
        for W in Ws:
            x[f'L{W}'] = q*u*W
            for i, c in enumerate(E.CF):
                x[f'ds{W}_{i + 1}'] = q*W/c
                x[f'dg{W}_{i + 1}'] = (q*W/c >= q*u*W).astype(float)
        rows.append(pd.DataFrame(x))
    return pd.concat(rows, ignore_index=True)


ft, tol = table(E.WV), table(T.W_NEW)
M = T.merge_tol(ft, tol.sample(frac=1, random_state=0))                          # row order does not matter
assert len(M) == len(ft) and np.allclose(M[M.flyer == 'vb5'].L30, M[M.flyer == 'vb5'].L20*1.5)
assert raises(T.merge_tol, ft, tol.iloc[1:]) and raises(T.merge_tol, ft, tol.drop(columns='L30')) and raises(T.merge_tol, ft, tol.assign(seed=tol.seed + 1))

codes = E.day_codes(seg)
fold = T.folds(codes)
assert set(fold) == set(range(T.K_FOLD)) and all(len(set(fold[codes == d])) == 1 for d in np.unique(codes)) and np.bincount(fold).min() >= 0.15*n and (fold == T.folds(codes)).all()

# --- cross-fit: the scale of a fold never sees that fold
S, lost = T.curves(M, seg, 'vb5', 30)
s, l, bad = T.crossfit(S, lost, fold)
for k in range(T.K_FOLD):
    tr = fold != k
    idx = np.flatnonzero(lost[tr].sum(0) <= int(np.floor(17/600*tr.sum())))[0]
    assert (s[~tr] == S[~tr, idx]).all() and (l[~tr] == lost[~tr, idx]).all()
L2 = lost.copy()
L2[fold == 0] = True                                                            # every flight of fold 0 lost: its own scale is unchanged, the other folds find none
s2, l2, bad2 = T.crossfit(np.where(L2, 0, S), L2, fold)
assert bad == 0 and bad2 == T.K_FOLD - 1 and l2[fold == 0].all()
S0, L0 = T.curves(M[~((M.flyer == 'vb5') & (M.seed == 93205))], seg, 'vb5', 20)   # a flight without an export row is lost at every scale
assert L0[4].all() and (S0[4] == 0).all() and not L0[3].all()
b = M.copy()
b.loc[b.flyer == 'vb5', 'dg20_40'] = 1.0
assert raises(T.curves, b, seg, 'vb5', 20)

# --- the tables
out, R = T.tables(M, seg, seg7, cal)
for W in T.W_TOL:                                                               # the planted lead at every tolerance: same losses, 1.5 x the distance
    assert all(abs(q[0] - 1.5) < 1e-9 and q[1] <= 1.5 + 1e-9 and q[2] >= 1.5 - 1e-9 for q in R[('T6', W)].values()), W
assert R[('T2', 'vb5')] == (1.0, 2.0, 1.0, 0)
assert abs(R[('T3', 'e2cm5')][0][0] - np.median(1.5*u*20)) < 1e-9 and abs(R[('T3', 'vb5')][1][3] - np.median(u[seg['class'] == 'strong']*50)) < 1e-9
i, j = (cal['flyers'][f]['W20']['idx'] for f in ('e2cm5', 'vb5'))
so, sv = (np.where(20*q/E.CF[k] < q*u*20, 20*q/E.CF[k], 0).mean() for q, k in ((1.5, i), (1.0, j)))
assert abs(R[('T4', 'VB')][1] - so/sv) < 1e-9 and abs(R[('T4', 'VB')][0] - cal['flyers']['e2cm5']['W20']['mean_S']/cal['flyers']['vb5']['W20']['mean_S']) < 1e-12
assert set(R[('T1', 20, 'VB')]) == {'asit', 'motus', 'wfip2'} and any('u_mean_20m [m/s]' in x and '|' in x for x in out)
assert sum(x.startswith(f'T{k} ') for x in out for k in range(1, 7)) == 7        # T1 is printed for both widths
print('test_s8_tables: ALL PASS')
