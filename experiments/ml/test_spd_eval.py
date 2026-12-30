"""Planted-table tests of spd_eval (analysis/staged/env/SPEED_criteria.md). No flight, no real distance. Run: python3 -I experiments/ml/test_spd_eval.py"""
import os
import re
import sys

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import s5_eval as S5  # noqa: E402
import spd_eval as G  # noqa: E402
import v5_eval as V5  # noqa: E402

SEG = V5.load_segments(os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv'))
N = len(SEG)
REPS = 40                                                                             # TEST ONLY
SP = list(G.SPEEDS.items())
STRONG = {s: c == 'strong' for s, c in zip(SEG.seed, SEG['class'])}
FM = dict(zip(G.BASES, (1.3, 1.15, 1.0, 1.05, 1.02, 0.9, 0.95, 0.8)))                 # TEST ONLY: planted flyer factor


def plan(choose=lambda b, s: 8.0 if STRONG[s] else 14.0):
    r = []
    for s in SEG.seed:
        for f in G.FLYERS:
            b, k = f.rsplit('_', 1)
            v = choose(b, s)
            y = dict(seed=s, flyer=f, entered=1, t_speed=700.0, v_pass=G.SPEEDS.get(k, v), v_sel20=v, v_sel50=v, gs60=G.SPEEDS.get(k, v) - 0.1, xt60=2.0)
            y |= {f'D{w}_{i + 1}': q * w for w in (20, 50) for i, (_, q) in enumerate(SP)}
            r.append(y)
    return pd.DataFrame(r)


def features(pl, fast_bad=True, fm=FM, c0=9, gain=1.0, same=False):
    """Every flight stops at base x flyer factor x speed^gain x 10 / j for the scale j and is lost for j <= c0. In strong wind a pass at 11 or 14 m/s is lost at every scale (fast_bad)."""
    vp = pl.set_index(['seed', 'flyer']).v_pass
    r = []
    for i, s in enumerate(SEG.seed):
        for f in G.FLYERS:
            v = vp[(s, f)]
            d = (20.0 + i % 7) * (1.0 if same else fm[G.base_of(f)]) * (v / 5) ** gain * 5
            bad = fast_bad and STRONG[s] and v > 8
            y = dict(seed=s, flyer=f, cls=SEG['class'][i], L20=d, L50=2 * d, nees60=1.4)
            for w, m in ((20, 1), (50, 2)):
                for j in range(1, 41):
                    y[f'ds{w}_{j}'], y[f'dg{w}_{j}'] = d * m * 10 / j, 1.0 if bad or j <= c0 else 0.0
            r.append(y)
    return pd.DataFrame(r)


def flights():
    return pd.DataFrame([dict(tag='spd', seed=s, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, commit='x', last_event='t_entry', wall=130.0,
                              strap_flag=0 if f.startswith('e0p') else 1, vel_fused=0, n_law_app=40 if f.startswith('e2cm5') else 0) for s in SEG.seed for f in G.FLYERS])


def fails(rep):
    return [x[0] for x in rep.rows if x[1] == S5.FAIL]


# the flyer list is that of the run
src = open(os.path.join(ROOT, 'experiments', 'p3d', 'spd_flyers.m')).read()
b = re.findall(r"'([^']+)'", re.search(r'^b = \{(.*?)\};', src, re.M).group(1))
v = re.findall(r"'([^']+)'", re.search(r'^v = \{(.*?)\};', src, re.M).group(1))
assert [f'{x}_{y}' for x in b for y in v] + ["e2cm5_va"] == list(G.FLYERS) and len(G.FLYERS) == 33 and "f{end + 1} = 'e2cm5_va';" in src
g = re.search(r'^n3\.pass\.grid = \[([^\]]+)\]', open(os.path.join(ROOT, 'config', 'p3n_params.m')).read(), re.M).group(1)
assert [float(x) for x in g.split()] == list(G.SPEEDS.values())

PL, FL = plan(), flights()
FT = features(PL)
assert G.mechanics(FL, FT, FT, PL, True).verdict() == S5.PASS, G.mechanics(FL, FT, FT, PL, True).rows
assert G.mechanics(FL, FT, FT, PL, False).verdict() == 'INCOMPLETE'

# choosing pays: 29 % of the segments are lost at 11 and 14 m/s, so the best fixed speed is 8 and the own choice wins
_, T = G.report(FT, FT, PL, SEG, REPS)
J, q = T[20], T['gates']
assert q == dict(G0=True, G1=True, G2=True, G3=True, GO=True, G4='AHEAD', G5='AHEAD'), q
base = np.array([20.0 + i % 7 for i in range(N)])
sel = np.where([STRONG[s] for s in SEG.seed], 8.0, 14.0)
assert J['fix'] == 'e2cm5@v08' and abs(J['mean'][G.OWN] - (base * 1.3 * sel).mean()) < 1e-9 and J['lost'][G.OWN] == 0
assert abs(J['R']['e2cm5@v05'][0] - (base * sel).sum() / (base * 5).sum()) < 1e-9 and abs(J['R']['e2cm5@v08'][0] - (base * sel).sum() / (base * 8).sum()) < 1e-9
assert J['best'] == dict(IAE='iaer1005_q10@own', VB='vb5@own', PX4='e0p_def_cm@own', LAW='e0cm5_pool@own')
assert abs(J['R']['iaer1005_q10@own'][0] - 1.3 / 1.05) < 1e-9
assert J['inf']['e2cm5@v14'] and J['inf']['e2cm5@v11'] and not J['inf']['e2cm5@v08'] and J['lost']['e2cm5@v14'] == sum(STRONG.values())
assert J['mean']['e2cm5@v14'] > J['mean']['e2cm5@v08']        # farther on average, but 41 lost: not at equal safety, so not the best fixed speed
# E2's own choice not at equal safety stops the stage, whatever the ratios
PX = plan(lambda b, s: 14.0)
FX = features(PX)
q = G.report(FX, FX, PX, SEG, REPS)[1]['gates']
assert not q['G0'] and not q['GO']
# fast is fine everywhere: the choice (14 m/s) equals the best fixed speed, no claim for the choice
P2 = plan(lambda b, s: 14.0)
F2 = features(P2, fast_bad=False)
_, T = G.report(F2, F2, P2, SEG, REPS)
assert T['gates'] == dict(G0=True, G1=True, G2=True, G3=True, GO=True, G4='LEVEL', G5='AHEAD') and T[20]['fix'] == 'e2cm5@v14' and abs(T[20]['R']['e2cm5@v14'][0] - 1) < 1e-12
# a wrong choice is found: always 8 where 14 is safe
P3 = plan(lambda b, s: 8.0)
F3 = features(P3, fast_bad=False)
_, T = G.report(F3, F3, P3, SEG, REPS)
assert T['gates']['G4'] == 'BEHIND' and not T['gates']['G2'] and not T['gates']['GO']
# no gain from speed; own bound too small; a rival as good: each stops the stage by its own rule
F4 = features(PL, gain=0.2)
q = G.report(F4, F4, PL, SEG, REPS)[1]['gates']
assert not q['G1'] and q['G3'] and not q['GO']
F5 = features(PL, c0=10)
q = G.report(F5, F5, PL, SEG, REPS)[1]['gates']
assert q['G1'] and q['G2'] and not q['G3'] and not q['GO']
F6 = features(PL, same=True)
q = G.report(F6, F6, PL, SEG, REPS)[1]['gates']
assert q['G1'] and not q['G2'] and q['G5'] == 'LEVEL' and not q['GO']
# the lost limit at c = 1: 11 of 139 met, 12 not
for k, want in ((11, True), (12, False)):
    F7 = FT.copy()
    F7.loc[F7.seed.isin(SEG.seed[:k]), 'dg20_10'] = 1.0
    assert G.gates(G.judge(F7, PL, SEG, 20, 5), N)['G3'] is want
# a non-entry is lost for the strategy that flies it
F8 = FT[~((FT.flyer == 'e2cm5_v14') & (FT.seed == int(SEG.seed[0])))]
assert G.judge(F8, PL, SEG, 20, 5)['lost'][G.OWN] == (0 if STRONG[SEG.seed[0]] else 1)

# mechanics violations
s0 = int(SEG.seed[0])
bad = PL.copy(); bad.loc[(bad.seed == s0) & (bad.flyer == 'vb5_v11'), 'v_pass'] = 5.0
assert fails(G.mechanics(FL, FT, FT, bad, True)) == ['SP1']
bad = PL.copy(); bad.loc[(bad.seed == s0) & (bad.flyer == 'vb5_v11'), 't_speed'] = np.nan
assert fails(G.mechanics(FL, FT, FT, bad, True)) == ['SP1']
bad = FT.copy(); bad.loc[(bad.seed == s0) & (bad.flyer == 'e2cm5_va'), 'L20'] *= 1 + 1e-4
assert fails(G.mechanics(FL, bad, bad, PL, True)) == ['SP2']
bad = PL.copy(); bad.loc[(bad.seed == s0) & (bad.flyer == 'e2cm5_v08'), 'D20_3'] *= 1.01
assert fails(G.mechanics(FL, FT, FT, bad, True)) == ['SP3']
bad = FL.copy(); bad.loc[(bad.seed == s0) & (bad.flyer == 'e0cm5_pool_v08'), 'n_law_app'] = 3
assert fails(G.mechanics(bad, FT, FT, PL, True)) == ['SP4']
assert 'SP0' in fails(G.mechanics(FL, FT, FT, PL.iloc[1:], True)) and 'SP0' in fails(G.mechanics(FL, FT, FT.iloc[1:], PL, True))
assert G.mechanics(FL, FT, FT, PL.drop(columns='xt60'), True).verdict() == 'INCOMPLETE'
bad = FL.copy(); bad.loc[0, 'cfg_sim_n'] = 1
assert fails(G.mechanics(bad, FT, FT, PL, True)) == ['K2']
print('test_spd_eval: OK')
