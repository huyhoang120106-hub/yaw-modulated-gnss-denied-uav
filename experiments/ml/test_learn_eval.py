"""Planted tests of learn_eval.py: python -I experiments/ml/test_learn_eval.py. Synthetic stop curves on the real S7 segment table; no flight file needed."""
import json
import os
import sys

import numpy as np
import pandas as pd

H = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, H)
import learn_eval as Z  # noqa: E402
import s78_eval as S  # noqa: E402

SEG = S.load_segments(os.path.join(H, '..', '..', 'data', 's7', 's7_segments.csv'))
FROZEN = json.load(open(os.path.join(H, '..', '..', 'analysis', 'staged', 'env', 'S7_calib_v5d.json')))
N, W3 = len(SEG), list(Z.WINS)
SHA = dict(Z.SHA)


def table(flyer, reach, need, rng):
    """Stop distance reach / c, lost while c < the flight's own need."""
    q, base, cols = need * np.exp(0.25 * rng.standard_normal(N)), reach * np.exp(0.1 * rng.standard_normal(N)), {}
    for W, m in ((20, 1.0), (50, 2.0)):
        for i, c in enumerate(S.CF):
            cols[f'ds{W}_{i + 1}'], cols[f'dg{W}_{i + 1}'] = m * base / c, (c < q).astype(float)
    return pd.concat([pd.DataFrame({'seed': SEG.seed, 'flyer': flyer, 'cls': SEG['class']}), pd.DataFrame(cols)], axis=1)


def flights(names, rng, shift=0.):
    return pd.concat([pd.DataFrame({'tag': 's7', 'seed': SEG.seed, 'flyer': f, 'exists': 1, 'readable': 1, 'log_finite': 1, 'cfg_sim_n': 0, 'entered': 1, 'nonentry_class': '', 'mode': 'flyer', 't_loss': 200. + np.arange(N),
                                    'law_present': 1, 'n_law_app': 40, 'c3a_err': 0., 'cal_present': 1, 'tilt_max': 0.8, 'law_sig': 0.6 + shift + 0.1 * rng.random(N), 'law_T': 7., 'law_q': 0.03}) for f in names], ignore_index=True)


def world(plant, seed=1):
    """plant: {flyer: (reach, need)} of the three windows."""
    rng = np.random.default_rng(seed)
    rft = pd.concat([table(Z.OURS, 100., 0.6, rng), table(Z.TWIN, 88., 0.6, rng)], ignore_index=True)
    ft = pd.concat([table(f, *plant[f], rng) for f in W3], ignore_index=True)
    cal = dict(FROZEN, flyers={})
    for f in (Z.OURS, Z.TWIN):
        cal['flyers'][f] = {f'W{W}': S.calibrate_globals({f: S.FlyerData(rft, SEG, f)}, FROZEN['margin'], W)[f] for W in S.WV}
    return flights(W3, rng), ft, flights([Z.OURS, Z.TWIN], rng), rft, cal


def failed(m):
    return [n for n, ok, _ in m if not ok]


# 1. statuses and the reading from the longest window down
assert Z.status(30, .02, 1.01, 1.1) == 'ENOUGH' and Z.status(31, .04, 1.01, 1.1) == 'UNDECIDED' and Z.status(20, .02, .99, 1.1) == 'UNDECIDED'
assert Z.status(60, .08, 1.01, 1.1) == 'NOT ENOUGH' and Z.status(20, .02, .8, .97) == 'NOT ENOUGH'
E, U, X = 'ENOUGH', 'UNDECIDED', 'NOT ENOUGH'
for st, want in (((X, E, E), 'for 120 s is enough; 60 s is not'), ((E, E, E), 'for 60 s is enough; no window is shown to be too short'), ((X, U, E), 'for 300 s is enough; 60 s is not'), ((X, X, X), 'no window up to 300 s is shown to be enough: only the full window (up to 900 s) is supported; 300 s is not'),
                 ((E, X, E), 'for 300 s is enough; 120 s is not'), ((U, U, U), 'no window up to 300 s'), (('WEAK', E, E), 'VOID')):
    assert want in Z.reading(dict(zip((60, 120, 300), st))), (st, Z.reading(dict(zip((60, 120, 300), st))))
print('1 readings ok')

# 2. planted worlds: a short window with a bound that is too small (needs a larger scale) loses flights at the frozen scale; a cautious one only stops earlier
fl, ft, rfl, rft, cal = world({W3[0]: (105., 0.95), W3[1]: (101., 0.65), W3[2]: (100., 0.6)})
assert failed(Z.mechanics(fl, ft, rfl, rft, SEG, cal, SHA)) == []
res, lines = Z.evaluate(fl, ft, rft, SEG, cal)
assert res['status'] == {60: X, 120: E, 300: E} and 'for 120 s is enough; 60 s is not' in lines[-1], (res['status'], lines[-1])
k = cal['flyers'][Z.OURS]['W20']['idx'] + 1
g, r = ft[ft.flyer == W3[1]].set_index('seed'), rft[rft.flyer == Z.TWIN].set_index('seed')
kp = cal['flyers'][Z.TWIN]['W20']['idx'] + 1
want = (g[f'ds20_{k}'] * (g[f'dg20_{k}'] == 0)).sum() / (r[f'ds20_{kp}'] * (r[f'dg20_{kp}'] == 0)).sum()
assert abs(want - res['W'][20][W3[1]]['over_none'][0]) < 1e-12 and res['W'][20][W3[1]]['lost'] == int(g[f'dg20_{k}'].sum())
assert res['W'][20][Z.OURS]['lost'] == cal['flyers'][Z.OURS]['W20']['lost_n'] and abs(res['W'][20][Z.OURS]['over_full'][0] - 1) < 1e-12
print('2 planted world ok:', lines[-1])
even = 88. * S.CF[k - 1] / S.CF[kp - 1]                # stops exactly as far as the flyer without learning, whatever the two scales are
f2, t2, _, r2, c2 = world({W3[0]: (0.8 * even, 0.5), W3[1]: (even, 0.6), W3[2]: (1.15 * even, 0.6)})
s2 = Z.evaluate(f2, t2, r2, SEG, c2)[0]['status']
assert s2 == {60: X, 120: U, 300: E}, s2
# a build that is weak voids the reading; 30 of 600 are still accepted
for n, void in ((30, False), (31, True)):
    f3, t3 = fl.copy(), ft.drop(ft.index[ft.flyer == W3[2]][:n])
    f3.loc[f3.index[f3.flyer == W3[2]][:n], 'entered'] = 0
    assert failed(Z.mechanics(f3, t3, rfl, rft, SEG, cal, SHA)) == [] and ('VOID' in Z.evaluate(f3, t3, rft, SEG, cal)[1][-1]) == void
print('2b slower, undecided and weak builds ok')


# 3. mechanics: every planted violation is caught by its own check
def edit(t, col, val, rows):
    t = t.copy(); t[col] = t[col].astype(object); t.loc[t.index[rows], col] = val
    return t


same = fl.copy(); own = rfl[rfl.flyer == Z.OURS]
same.loc[same.flyer == W3[2], ['law_sig', 'law_T', 'law_q']] = own[['law_sig', 'law_T', 'law_q']].to_numpy()
late = fl.copy(); late.loc[late.flyer == W3[0], 't_loss'] += 1.
cases = [('C0', fl.iloc[1:], ft, SHA), ('C0', edit(fl, 'tag', 'crc', [3]), ft, SHA), ('C1', edit(fl, 'log_finite', 0, [5]), ft, SHA), ('C1', edit(fl, 'cfg_sim_n', 1, [5]), ft, SHA), ('C2', fl, ft.iloc[1:], SHA),
         ('L', edit(fl, 'n_law_app', 0, [2]), ft, SHA), ('L', edit(fl, 'c3a_err', 0.01, [2]), ft, SHA), ('W', same, ft, SHA), ('W', late, ft, SHA)] + [('R', fl, ft, dict(SHA, **{q: 'x'})) for q in SHA]
for n, a, b, sha in cases:
    got = failed(Z.mechanics(a, b, rfl, rft, SEG, cal, sha))
    assert got == [n] or (n == "C0" and got == ["C0", "C2"]), (n, got)      # a missing flight row also breaks the export count
bad = rft.copy(); bad.loc[bad.flyer == Z.OURS, f'ds20_{k}'] *= 1.001
assert failed(Z.mechanics(fl, ft, rfl, bad, SEG, cal, SHA)) == ['R']
print('3 mechanics:', len(cases) + 1, 'planted violations caught')
print('test_learn_eval: ALL PASS')
