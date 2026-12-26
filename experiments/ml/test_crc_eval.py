"""Planted-table tests of crc_eval (analysis/staged/env/CRC_criteria.md). No flight, no real distance. Run: python3 -I experiments/ml/test_crc_eval.py"""
import os
import re
import sys

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import crc_eval as G  # noqa: E402
import fc_eval as FC  # noqa: E402
import s5_eval as S5  # noqa: E402
import v5_eval as V5  # noqa: E402

SEG = V5.load_segments(os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv'))
REPS = 40                                                                             # TEST ONLY
MULT = {f: 1.0 for f in G.FLYERS + G.REF} | {'e2cm5': 1.3, 'crc5n_pool': 1.05, 'crc5x_pool': 1.1}      # TEST ONLY


def flights():
    r = []
    for sd in SEG.seed:
        for f in G.FLYERS:
            e2, pool = f == G.OURS, f.endswith('_pool')
            law = FC.WLAW['pool'] if pool else (1.43, 16.3, 0.01)
            r.append(dict(tag='crc', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, commit='x', last_event='t_entry', wall=130.0, strap_flag=1,
                          vel_fused=1, n_law_app=40 if e2 else 0, cal_present=int(e2 or f.startswith('crc5x')), em0_sig_h=1.43, em0_tau_h=16.3, em_sig_h=0.8 if e2 else law[0],
                          em_tau_h=9.0 if e2 else law[1], em_q_wbar=0.03 if e2 else law[2]))
    return pd.DataFrame(r)


def features(flyers, mult=MULT, far=1.0):
    """own bound: the scale j stops at base * mult * 10 / j; every flight is lost for j < 10. far multiplies the W 50 distances of e2cm5."""
    r = []
    for i, sd in enumerate(SEG.seed):
        base = 100.0 + 5 * (i % 7)
        for f in flyers:
            d = base * mult[f]
            est = f in G.CRC
            y = dict(seed=sd, flyer=f, cls=SEG['class'][i], L20=d, L50=2 * d, cen20=0.0, cen50=0.0, kd1=1.2 if est else 1.0, kd2=1.1 if est else 1.0, ram1=2.5 if f == 'crc5' else 2.5 + 0.01 * (i % 5))
            for w, m in ((20, 1), (50, 2 * (far if f == G.OURS else 1))):
                for j in range(40):
                    y[f'ds{w}_{j + 1}'], y[f'dg{w}_{j + 1}'] = d * m * 10 / (j + 1), 1.0 if j < 9 else 0.0
            r.append(y)
    return pd.DataFrame(r)


def ref(mult=MULT):
    return features((G.OURS,) + G.REF, mult)


def fails(rep):
    return [x[0] for x in rep.rows if x[1] == S5.FAIL]


FL, FT, RF = flights(), features(G.FLYERS), ref()
r = G.mechanics(FL, FT, RF, True)
assert r.verdict() == S5.PASS, r.rows
assert G.mechanics(FL, FT, RF, False).verdict() == 'INCOMPLETE'
out, T = G.report(FT, RF, SEG, REPS)
for w in (20, 50):
    assert T[(w, 'best')] == 'crc5x_pool' and T[(w, 'label')] == 'AHEAD'
    assert abs(T[(w, 'learn')][0] - 1.1) < 1e-9
    for f in G.CRC + G.REF:
        assert abs(T[(w, f)][0] - 1.3 / MULT[f]) < 1e-9, f
assert 'AHEAD: at both widths' in T['reading'][1] and len(T['reading']) == 2 and any('own bound untuned' in x and 'lost 0' in x for x in out)
# the other readings
_, T = G.report(features(G.FLYERS, MULT | {'crc5n': 1.3}), RF, SEG, REPS)
assert T[(20, 'best')] == 'crc5n' and 'LEVEL: no claim' in T['reading'][1] and 'only' not in T['reading'][1]
_, T = G.report(features(G.FLYERS, MULT | {'crc5n': 1.3}, far=1.3), RF, SEG, REPS)
assert 'LEVEL' in T['reading'][1] and 'ahead at +-25 m only' in T['reading'][1]
_, T = G.report(features(G.FLYERS, MULT | {'crc5': 1.5}), RF, SEG, REPS)
assert T[(20, 'best')] == 'crc5' and 'BEHIND' in T['reading'][1]
# builds that do not fly: 8 missing entries are flagged, 7 are not; all four: nothing is concluded
cut = SEG.seed[:8]
x = FT[~((FT.flyer == 'crc5') & FT.seed.isin(cut))]
_, T = G.report(x, RF, SEG, REPS)
assert 'WEAK BUILD: crc5 (8)' in T['reading'][1] and 'AHEAD' in T['reading'][2]
_, T = G.report(FT[~((FT.flyer == 'crc5') & FT.seed.isin(cut[:7]))], RF, SEG, REPS)
assert not any('WEAK' in q for q in T['reading'])
_, T = G.report(FT[~(FT.flyer.isin(G.CRC) & FT.seed.isin(cut))], RF, SEG, REPS)
assert 'VOID' in T['reading'][2]
# mechanics violations
s0 = int(SEG.seed[5])


def bad(name, flyer, table='fl', **kv):
    d = (FL if table == 'fl' else FT).copy()
    k = (d.seed == s0) & (d.flyer == flyer)
    for c, v in kv.items():
        d[c] = d[c].astype(object)
        d.loc[k, c] = v
    got = fails(G.mechanics(d, FT, RF, True) if table == 'fl' else G.mechanics(FL, d, RF, True))
    assert got == [name], (name, flyer, kv, got)


bad('L', 'crc5n_pool', em_q_wbar=0.01)
bad('L', 'crc5', em_sig_h=0.7495)
bad('L', 'crc5x_pool', n_law_app=3)
bad('L', 'crc5', cal_present=1)
bad('L', 'crc5x_pool', cal_present=0)
bad('L', 'e2cm5', n_law_app=0)
bad('L', 'crc5n', strap_flag=0)
bad('K2', 'crc5n', cfg_sim_n=1)
bad('K1', 'crc5', log_finite=0)
bad('E', 'crc5n', 'ft', kd1=1.0)
bad('E', 'e2cm5', 'ft', kd2=1.01)
bad('E', 'crc5', 'ft', ram1=2.6)
x = FT.copy()
x.loc[x.flyer == 'crc5n', 'ram1'] = 2.5
assert fails(G.mechanics(FL, x, RF, True)) == ['E']
assert 'K0' in fails(G.mechanics(FL.iloc[1:], FT, RF, True)) and 'K3' in fails(G.mechanics(FL, FT.iloc[1:], RF, True))
x = FT.copy()
x.loc[(x.seed == s0) & (x.flyer == G.OURS), 'L50'] *= 1 + 1e-4
assert fails(G.mechanics(FL, x, RF, True)) == ['X'] and fails(G.mechanics(FL, FT, RF[RF.flyer != 'vb5_q05'], True)) == ['X']
# the flyer list is that of checks/s5_check.m
src = open(os.path.join(ROOT, 'checks', 's5_check.m')).read()
m = re.search(r"flyers = \{([^}]*)\}", src[src.index("case 'crc'"):])
assert tuple(re.findall(r"'([^']+)'", m.group(1))) == G.FLYERS
assert np.isclose(0.1 * (G.IDX1 + 1), 1.0)
print('test_crc_eval: ALL PASS')
