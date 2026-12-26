"""Planted-table tests of fc_eval (analysis/staged/env/FC_criteria.md) and of the constants of config/p3n_wlaw.m. No flight, no real distance. Run: python3 -I experiments/ml/test_fc_eval.py"""
import os
import re
import sys

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import c0_eval as C  # noqa: E402
import fc_eval as G  # noqa: E402
import s5_eval as S5  # noqa: E402
import s7_const_law as W  # noqa: E402
import v5_eval as V5  # noqa: E402

SEG = V5.load_segments(os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv'))
ALL = G.FLYERS + tuple(G.REF)
REPS = 40                                                                             # TEST ONLY
MULT = {f: 1.0 for f in ALL} | {'e2cm5': 1.3, 'e0cm5_pool': 1.1, 'iaer1005_our': 1.05, 'vb5': 1.02, 'e0p_def_cm': 0.95, 'e0p_def': 0.9}      # TEST ONLY


def flights(flyers=G.FLYERS):
    r = []
    for sd in SEG.seed:
        for f in flyers:
            law = G.WLAW.get(f.rsplit('_', 1)[1] if '_' in f else '', (None, None, 0.01))
            e2 = f == G.OURS
            px = f.startswith('e0p')
            r.append(dict(tag='fc', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, commit='x', last_event='t_entry', wall=130.0,
                          strap_flag=0 if px else 1, vel_fused=0 if px else 1, n_law_app=40 if e2 else 0, em0_sig_h=np.nan if px else 1.43, em0_tau_h=np.nan if px else 16.3,
                          em_sig_h=np.nan if px else 0.8 if e2 else (law[0] or 1.43), em_tau_h=np.nan if px else 9.0 if e2 else (law[1] or 16.3), em_q_wbar=np.nan if px else 0.03 if e2 else law[2]))
    return pd.DataFrame(r)


def features(flyers, mult=MULT, far=1.0):
    """own bound: the scale j stops at base * mult * 10 / j; every flight is lost for j < 10. far multiplies the W 50 distances of e2cm5."""
    r = []
    for i, sd in enumerate(SEG.seed):
        base = 100.0 + 5 * (i % 7)
        for f in flyers:
            d = base * mult[f]
            y = dict(seed=sd, flyer=f, cls=SEG['class'][i], L20=d, L50=2 * d, cen20=0.0, cen50=0.0)
            for w, m in ((20, 1), (50, 2 * (far if f == G.OURS else 1))):
                for j in range(40):
                    y[f'ds{w}_{j + 1}'], y[f'dg{w}_{j + 1}'] = d * m * 10 / (j + 1), 1.0 if j < 9 else 0.0
            r.append(y)
    return pd.DataFrame(r)


def refs(mult=MULT):
    return dict(c0d=features((G.OURS, 'iaer1005', 'vb5', 'e0p_def'), mult), v5=features((G.OURS, 'e0cm5'), mult))


def fails(rep):
    return [x[0] for x in rep.rows if x[1] == S5.FAIL]


FL, FT, RF = flights(), features(G.FLYERS), refs()
r = G.mechanics(FL, FT, RF, True)
assert r.verdict() == S5.PASS, r.rows
assert G.mechanics(FL, FT, RF, False).verdict() == 'INCOMPLETE'
# planted ratios, the strongest member of every family
_, T = G.report(FT, RF, SEG, REPS)
for w in (20, 50):
    assert [T[(w, f, 'best')] for f in G.FAMILY] == ['e0cm5_pool', 'iaer1005_our', 'vb5', 'e0p_def_cm']
    for f in ALL:
        assert f == G.OURS or abs(T[(w, f)][0] - 1.3 / MULT[f]) < 1e-9, f
    assert all(T[(w, f)] == 'AHEAD' for f in G.FAMILY)
assert 'LAW-20' in T['reading'][1] and 'ahead of the strongest' in T['reading'][2]
# the other readings
lev = MULT | {'e0cm5_med': 1.3}
_, T = G.report(features(G.FLYERS, lev), refs(lev), SEG, REPS)
assert T[(20, 'LAW')] == 'LEVEL' and T[(20, 'LAW', 'best')] == 'e0cm5_med' and 'LAW-LEVEL' in T['reading'][1]
_, T = G.report(features(G.FLYERS, lev, far=1.2), refs(lev), SEG, REPS)
assert T[(20, 'LAW')] == 'LEVEL' and T[(50, 'LAW')] == 'AHEAD' and 'LAW-50' in T['reading'][1]
beh = MULT | {'e0cm5_q05': 1.5, 'iaer1005_med': 1.5}
_, T = G.report(features(G.FLYERS, beh), refs(beh), SEG, REPS)
assert T[(20, 'LAW')] == 'BEHIND' and 'LAW-BEHIND' in T['reading'][1] and 'IAE at W 20, IAE at W 50' in T['reading'][2] and 'VB' not in T['reading'][2]
assert (G.label(1.01, 1.2), G.label(0.9, 1.1), G.label(0.8, 0.99)) == ('AHEAD', 'LEVEL', 'BEHIND')
# mechanics violations
s0 = int(SEG.seed[5])


def bad(name, flyer, **kv):
    d = FL.copy()
    k = (d.seed == s0) & (d.flyer == flyer)
    for c, v in kv.items():
        d[c] = d[c].astype(object)
        d.loc[k, c] = v
    assert fails(G.mechanics(d, FT, RF, True)) == [name], (name, flyer, kv, fails(G.mechanics(d, FT, RF, True)))


bad('L', 'e0cm5_pool', em_q_wbar=0.01)
bad('L', 'iaer1005_med', em_sig_h=1.43)
bad('L', 'vb5_q05', em_sig_h=0.7)
bad('L', 'iaer1005_our', em_q_wbar=0.05)
bad('L', 'e0cm5_q10', n_law_app=3)
bad('L', 'e2cm5', n_law_app=0)
bad('L', 'vb5_pool', strap_flag=0)
bad('K2', 'iaer1005_q05', cfg_sim_n=1)
bad('K1', 'e0cm5_med', log_finite=0)
assert 'K0' in fails(G.mechanics(FL.iloc[1:], FT, RF, True)) and 'K3' in fails(G.mechanics(FL, FT.iloc[1:], RF, True))
x = FT.copy()
x.loc[(x.seed == s0) & (x.flyer == G.OURS), 'L50'] *= 1 + 1e-4
assert fails(G.mechanics(FL, x, RF, True)) == ['X']
assert fails(G.mechanics(FL, FT, RF | {'v5': RF['v5'][RF['v5'].flyer != 'e0cm5']}, True)) == ['X']
# the constants: the MATLAB file, the evaluator and the S7 table say the same; the flyer list is that of checks/s5_check.m
src = open(os.path.join(ROOT, 'config', 'p3n_wlaw.m')).read()
for key, want in G.WLAW.items():
    block = src[src.index(f"case '{key}'"):].split('case ', 2)[1]
    got = {a: float(b) for a, b in re.findall(r'w\.(sig|T|q) = ([0-9.]+);', block)}
    assert got == {a: b for a, b in zip(('sig', 'T', 'q'), want) if b is not None}, (key, got)
med, pool, res = W.constants(pd.read_csv(W.CSV))
assert np.allclose(med, G.WLAW['med'], rtol=2e-4) and np.allclose(pool, G.WLAW['pool'], rtol=2e-4) and res < 0.1
one = pd.DataFrame(dict(law_sig=[0.5] * 5, law_T=[8.0] * 5, law_q=[0.04] * 5))
assert np.allclose(W.constants(one)[1], [0.5, 8.0, 0.04], rtol=1e-5)
src = open(os.path.join(ROOT, 'checks', 's5_check.m')).read()
m = re.search(r"flyers = \{([^}]*)\}", src[src.index("case 'fc'"):])
assert tuple(re.findall(r"'([^']+)'", m.group(1))) == G.FLYERS
assert C.OURS == G.OURS
print('test_fc_eval: ALL PASS')
