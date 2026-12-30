"""Planted-table tests of c0e_eval (C0_criteria.md Section 9) and cond_eval (S78_criteria.md Section 17). No flight, no real number. Run: python3 -I experiments/ml/test_c0e_cond_eval.py"""
import json
import os
import re
import sys

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import c0_eval as C  # noqa: E402
import c0e_eval as G  # noqa: E402
import cond_eval as K  # noqa: E402
import s5_eval as S5  # noqa: E402
import v5_eval as V5  # noqa: E402

SEG = V5.load_segments(os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv'))
MULT = {'e2cm5': 1.2, 'e0cm5': 1.1, 'iaer1005': 1.0, 'vb5': 0.99, 'e0p_def': 0.9, 'e2oi5': 1.0, 'e2of5': 9.0, 'e2oxoff5': 1.8, 'e2oxw25': 1.3, 'e2oxw35': 1.5}      # TEST ONLY
REPS = 40                                                                                                                                                  # TEST ONLY


def planted(tag, flyers, mult=MULT, sim_n=0, seed0=0):
    fl, ft = [], []
    for i, sd in enumerate(SEG.seed):
        base = 100.0 + 5 * (i % 7)
        for f in flyers:
            o, full, e2 = f.startswith('e2o'), f == C.OF, f.startswith('e2')
            x = dict(tag=tag, seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='oracle' if o else 'flyer', cfg_sim_n=sim_n, commit='x', last_event='t_entry',
                     wall=130.0, t_loss=100.0, t_regain=140.0, t_entry=450.05, e_first=1.0, law_sig=1.0 if e2 else np.nan, law_T=20.0 if e2 else np.nan, law_q=0.02 if e2 else np.nan,
                     strap_flag=0 if f == C.PX4 else 1, vel_fused=0 if f == C.PX4 else 1, tilt_max=0.8, oracle_present=int(o))
            x |= {k: np.nan for k in C.REQ if k.startswith('oracle_') and k != 'oracle_present'}
            if o:
                x |= dict(oracle_n_read=1, oracle_t_read=450.2, oracle_n_future=2000 if full else 0, oracle_n_out=2000, oracle_e_p=0.0, oracle_e_v=0.0, oracle_e_att=0.0, oracle_dw=0.0, oracle_ew_post=0.0)
            fl.append(x)
            rng = np.random.default_rng([sd, sorted(mult).index(f), seed0])
            d = base * mult[f] * (1 + 0.05 * rng.standard_normal())
            y = dict(seed=sd, flyer=f, cls=SEG['class'][i], L20=d, L50=2 * d, cen20=0.0, cen50=0.0)
            for w, m in ((20, 1), (50, 2)):
                for j in range(40):
                    y[f'ds{w}_{j + 1}'], y[f'dg{w}_{j + 1}'] = base * mult[f] * m * 10 / (j + 1), 1.0 if j < 9 else 0.0
            ft.append(y)
    return pd.DataFrame(fl), pd.DataFrame(ft)


def fails(rep):
    return [r[0] for r in rep.rows if r[1] == S5.FAIL]


# --- c0e
_, REFT = planted('c0d', C.FLYERS)
FL, FT = planted('c0e', G.FLYERS)


def run(fl, ft, ref=REFT, green=True):
    rep = C.mechanics(fl, ft, green, 'c0e', (C.OURS,), G.NEW, ())
    G.check_x(rep, ft, ref)
    return rep


r = run(FL, FT)
assert r.verdict() == S5.PASS, r.rows
assert run(FL, FT, green=False).verdict() == 'INCOMPLETE'
_, T = G.report(FT, REFT, SEG, REPS)
for w in (20, 50):
    assert T[(w, 'bound')] == 'e2oxoff5' and abs(T[(w, 'R2')][0] - 1.5) < 0.03 and T[(w, 'R2')][4] == 'not NEAR' and abs(T[(w, 'RI')][0] - 1.8) < 0.03
    assert abs(T[(w, 'S', 'bound', 'e2cm5')][0] - 1.5) < 1e-9 and abs(T[(w, 'S', 'ours', 'iaer1005')][0] - 1.2) < 1e-9
    assert abs(T[(w, 'share', 'S')] - np.log(1.2) / np.log(1.8)) < 1e-9
low = {k: (0.9 if k.startswith('e2ox') or k == 'e2oi5' else v) for k, v in MULT.items()}
_, T0 = G.report(planted('c0e', G.FLYERS, low)[1], planted('c0d', C.FLYERS, low)[1], SEG, REPS)
assert T0[(20, 'R2')][4] == 'NOT A BOUND' and np.isnan(T0[(20, 'share', 'S')])
_, T1 = G.report(planted('c0e', G.FLYERS, low | {'e2oxw25': 1.26})[1], planted('c0d', C.FLYERS, low)[1], SEG, REPS)
assert T1[(20, 'bound')] == 'e2oxw25' and T1[(20, 'R2')][4] == 'NEAR'
s0 = int(SEG.seed[5])


def bad(name, flyer, **kv):
    d = FL.copy()
    k = (d.seed == s0) & (d.flyer == flyer)
    for c, v in kv.items():
        d[c] = d[c].astype(object)
        d.loc[k, c] = v
    assert name in fails(run(d, FT)), (name, flyer, kv)


bad('M1', 'e2oxw25', cfg_sim_n=1)
bad('M2', 'e2oxoff5', oracle_n_read=2)
bad('M2', 'e2oxw35', oracle_e_v=1e-3)
for g in G.NEW:
    bad('M3', g, oracle_n_future=1)
    bad('M5', g, law_sig=1.1)
bad('M4', 'e2cm5', oracle_present=1)
assert 'M0' in fails(run(FL.iloc[1:], FT)) and 'M0' in fails(run(FL.assign(tag='c0d'), FT)) and 'M7' in fails(run(FL, FT.iloc[1:]))
x = FT.copy()
x.loc[(x.seed == s0) & (x.flyer == 'e2cm5'), 'L20'] *= 1 + 1e-4
assert fails(run(FL, x)) == ['X'] and fails(run(FL, FT, REFT[REFT.flyer != 'vb5'])) == ['X']
# --- conditions
CAL = json.load(open(os.path.join(ROOT, 'analysis', 'staged', 'env', 'S7_calib_v5b.json')))
assert set(K.FLYERS) <= set(CAL['flyers'])
FC, XC = planted('cimu', K.FLYERS, sim_n=1)
assert K.mechanics(FC, XC, 'cimu', True).verdict() == S5.PASS and K.mechanics(FC, XC, 'cimu', False).verdict() == 'INCOMPLETE'
assert fails(K.mechanics(FC, XC, 'cmas', True)) == ['K0'] and fails(K.mechanics(FC.assign(cfg_sim_n=0), XC, 'cimu', True)) == ['K2']
assert fails(K.mechanics(FC.assign(mode='oracle'), XC, 'cimu', True)) == ['K1'] and 'K3' in fails(K.mechanics(FC, XC.iloc[2:], 'cimu', True))
half = MULT | {'iaer1005': 0.5}
_, A, N = K.report(planted('cimu', K.FLYERS, half)[1], XC, SEG, CAL)
for w in (20, 50):
    i, j = CAL['flyers']['e2cm5'][f'W{w}']['idx'] + 1, CAL['flyers']['iaer1005'][f'W{w}']['idx'] + 1
    if min(i, j) >= 10:                               # both frozen scales keep the planted flights (dg = 0 from the 10th scale)
        assert abs(N[(w, 'iaer1005')][2] - 1.2 * j / i) < 1e-9 and abs(A[(w, 'iaer1005')][2] / N[(w, 'iaer1005')][2] - 2) < 1e-9, (w, i, j)
        assert A[(w, 'e2cm5')][1] == 0
# --- cdrag (Section 20 item 8): its own flyers, the v5d scales, the reading fixed before the run
CD = json.load(open(os.path.join(ROOT, 'analysis', 'staged', 'env', 'S7_calib_v5d.json')))
FD = K.TAG_FLYERS['cdrag']
assert set(FD) <= set(CD['flyers']) and set(K.KEPT_AGAINST['cdrag']) == {CD['chosen'][k] for k in ('IAE', 'VB', 'PX4')} and CD['chosen_twin']['W20'] in FD
MD = MULT | {f: 1.0 for f in FD if f not in MULT}
FC, XC = planted('cdrag', FD, MD, sim_n=1)
assert K.mechanics(FC, XC, 'cdrag', True, FD).verdict() == S5.PASS and fails(K.mechanics(FC, XC, 'cdrag', True)) != []
AD = {(20, f): (1.0, 0, 1.2, 1.1, 1.3) for f in FD}
AD[(20, 'e2cm5')] = (1.0, 7)
assert K.reading(AD, 'cdrag').endswith(': KEPT')
for ch in ({(20, 'vb5'): (1.0, 0, 1.1, 1.0, 1.2)}, {(20, 'e2cm5'): (1.0, 8)}):
    assert K.reading(AD | ch, 'cdrag').endswith('NOT KEPT')
assert K.reading(AD | {(20, 'e0cm5_pool'): (1.0, 0, 0.9, 0.8, 1.0)}, 'cdrag').endswith(': KEPT')      # the law twin is printed, not judged
# --- the flyer orders are those of checks/s5_check.m
src = open(os.path.join(ROOT, 'checks', 's5_check.m')).read()
for case, want in (("case 'c0e'", G.FLYERS), ("case {'cimu', 'cmas'}", K.FLYERS), ("case 'cdrag'", FD)):
    m = re.search(r"flyers = \{([^}]*)\}", src[src.index(case):])
    assert tuple(re.findall(r"'([^']+)'", m.group(1))) == tuple(want), case
print('test_c0e_cond_eval: ALL PASS')
