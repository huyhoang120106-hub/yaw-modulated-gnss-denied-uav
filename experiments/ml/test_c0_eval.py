"""Planted-table test of c0_eval (C0_criteria.md Section 7): known ratios are recovered, every mechanics check fails on its planted violation, no ratio is printed on a
failed run, the flyer order is that of checks/s5_check.m. Planted tables only: no flight, no real number. Run: python3 -I experiments/ml/test_c0_eval.py"""
import contextlib
import io
import os
import re
import sys
import tempfile

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import c0_eval as C  # noqa: E402
import s5_eval as S5  # noqa: E402
import v5_eval as V5  # noqa: E402

SEGF = os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv')
SEG = V5.load_segments(SEGF)
MULT = {'e2cm5': 1.2, 'iaer1005': 1.0, 'vb5': 0.99, 'e0p_def': 0.9, 'e2oi5': 1.8, 'e2of5': 9.0}      # TEST ONLY: planted distance per flyer
REPS = 40                                                                                          # TEST ONLY


def planted(mult=MULT, noise=0.05, cen_of=0.0):
    rng = np.random.default_rng(3)
    fl, ft = [], []
    for i, sd in enumerate(SEG.seed):
        base = 100.0 + 5 * (i % 7)
        for f in C.FLYERS:
            o, full = f in C.ORACLES, f == C.OF
            e2 = o or f == C.OURS
            x = dict(tag='c0d', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='oracle' if o else 'flyer', cfg_sim_n=0, commit='x', last_event='t_entry',
                     wall=130.0, t_loss=100.0, t_regain=140.0, t_entry=450.05 + 0.001 * i, e_first=1.0 + (0.0 if e2 else 0.1), law_sig=1.0 + 0.01 * i if e2 else np.nan,
                     law_T=20.0 if e2 else np.nan, law_q=0.02 if e2 else np.nan, strap_flag=0 if f == C.PX4 else 1, tilt_max=0.8, oracle_present=int(o))
            x |= {k: np.nan for k in C.REQ if k.startswith('oracle_') and k != 'oracle_present'}
            if o:
                x |= dict(oracle_n_read=1, oracle_t_read=x['t_entry'] + 0.15, oracle_n_future=2000 if full else 0, oracle_n_out=2000, oracle_e_p=0.0, oracle_e_v=0.0, oracle_e_att=1e-8,
                          oracle_dw=0.0, oracle_ew_post=0.0)
            fl.append(x)
            d = base * mult[f] * (1 + noise * rng.standard_normal())
            y = dict(seed=sd, flyer=f, cls=SEG['class'][i], L20=d, L50=2 * d, cen20=float(full and rng.random() < cen_of), cen50=0.0)
            for w, m in ((20, 1), (50, 2)):
                for j in range(40):
                    c = (j + 1) / 10
                    y[f'ds{w}_{j + 1}'] = base * mult[f] * m / c
                    y[f'dg{w}_{j + 1}'] = 1.0 if j < 9 else 0.0
            ft.append(y)
    return pd.DataFrame(fl), pd.DataFrame(ft)


def status(fl, ft, green=True):
    r = C.mechanics(fl, ft, green)
    return r.verdict(), [x[0] for x in r.rows if x[1] == S5.FAIL]


FL, FT = planted()
assert status(FL, FT) == (S5.PASS, []), status(FL, FT)
assert status(FL, FT, False)[0] == 'INCOMPLETE'
# 1 the planted ratios
_, T = C.report(FT, SEG, REPS)
for k, want in {'R1': 1.5, 'R2': 1.5, 'RI': 1.8, 'RE': 1.2, 'RF': 5.0}.items():
    r = T[(20, k)]
    assert abs(r[0] / want - 1) < 0.02 and r[1] < r[0] < r[2] and r[3] == 139, (k, r)
assert T[(20, 'R1')][4] == 'TIGHT' and T[(20, 'RF')][4] == 'FW-4' and T[(20, 'R2')][4] == 'not NEAR'
assert abs(T[(20, 'S', ('e2cm5', 'iaer1005'))][0] - 1.2) < 1e-9 and abs(T[(50, 'S', ('e2oi5', 'e2cm5'))][0] - 1.5) < 1e-9
assert abs(T[(20, 'share')] - np.log(1.2) / np.log(1.8)) < 1e-9
# 2 the labels at their limits
assert C.label_room((1.9, 1.7, 1.99)) == 'TIGHT' and C.label_room((1.9, 1.7, 2.0)) == 'UNRESOLVED' and C.label_room((2.0, 1.51, 2.4)) == 'ROOM-B'
assert C.label_room((2.0, 1.5, 2.4)) == 'UNRESOLVED' and C.label_room((3.0, 1.0, 9.0)) == 'ROOM-C'
assert [C.label_fw((9, x, 9)) for x in (4.0, 3.99, 2.0, 1.99)] == ['FW-4', 'FW-2', 'FW-2', 'FW-0']
_, T2 = C.report(planted(MULT | {'e2oi5': 1.25})[1], SEG, REPS)
assert T2[(20, 'R2')][4] == 'NEAR'
_, T3 = C.report(planted(cen_of=0.5)[1], SEG, REPS)
assert 'lower bound' in T3[(20, 'RF')][4] and 'lower bound' not in T3[(20, 'R1')][4]
assert abs(C.hl(np.array([0.0, 1.0, 5.0])) - np.median([0, 1, 5, 0.5, 2.5, 3.0])) < 1e-15
# 3 each planted violation fails its own check
s0 = int(SEG.seed[5])


def bad(name, flyer, **kv):
    d = FL.copy()
    k = (d.seed == s0) & (d.flyer == flyer)
    for c, v in kv.items():
        d.loc[k, c] = v
    v, f = status(d, FT)
    assert v == S5.FAIL and name in f, (name, kv, v, f)


bad('M1', 'vb5', readable=0)
bad('M1', 'e2cm5', cfg_sim_n=1)
bad('M2', 'e2oi5', oracle_n_read=2)
bad('M2', 'e2oi5', oracle_t_read=451.0)
bad('M2', 'e2of5', oracle_e_p=1e-3)
bad('M2', 'e2oi5', oracle_dw=0.01)
bad('M2', 'e2oi5', oracle_e_v=np.nan)
bad('M3', 'e2oi5', oracle_n_future=1)
bad('M3', 'e2of5', oracle_n_future=1999)
bad('M3', 'e2of5', oracle_ew_post=0.1)
bad('M4', 'iaer1005', oracle_present=1)
bad('M4', 'e2oi5', mode='flyer')
bad('M5', 'e2oi5', law_sig=9.0)
bad('M5', 'e2of5', t_entry=450.0)
# M5 round-off between runner machines (C0_criteria.md Section 8): relative 1e-12 passes, 1e-6 fails, on each column with a tolerance; times and entry stay exact
for g in ('e2oi5', 'e2of5'):
    for c in ('e_first', 'law_sig', 'law_T', 'law_q'):
        k = (FL.seed == s0) & (FL.flyer == g)
        x = float(FL.loc[k, c].iloc[0])
        assert x != 0, c
        d = FL.copy()
        d[c] = d[c].astype(float)
        d.loc[k, c] = x * (1 + 1e-12)
        assert float(d.loc[k, c].iloc[0]) != x and status(d, FT)[0] == S5.PASS, (g, c)
        bad('M5', g, **{c: x * (1 + 1e-6)})
        bad('M5', g, **{c: np.nan})
    bad('M5', g, t_entry=float(FL.loc[k, 't_entry'].iloc[0]) + 1e-10)
bad('M6', 'e0p_def', wall=4000.0)
bad('M6', 'e2oi5', tilt_max=1.6)
bad('M7', 'e2cm5', entered=0)
assert 'M0' in status(FL.iloc[1:], FT)[1]
assert 'M7' in status(FL, FT.iloc[1:])[1]
assert C.mechanics(FL.drop(columns='oracle_dw'), FT, True).verdict() == 'INCOMPLETE'
# 4 the command line: exit codes; a failed run prints no ratio
with tempfile.TemporaryDirectory() as td:
    a, b = os.path.join(td, 'f.csv'), os.path.join(td, 'x.csv')
    C.report = (lambda rep: lambda ft, seg, reps=REPS: rep(ft, seg, reps))(C.report)
    FL.to_csv(a, index=False), FT.to_csv(b, index=False)
    arg = ['--flights', a, '--features', b, '--segments', SEGF]
    for extra, code, has in ((['--tests-green'], 0, True), ([], 2, False)):
        s = io.StringIO()
        with contextlib.redirect_stdout(s):
            rc = C.main(arg + extra)
        assert rc == code and ('R1 O-init' in s.getvalue()) == has, (extra, rc)
    d = FL.copy()
    d.loc[0, 'readable'] = 0
    d.to_csv(a, index=False)
    s = io.StringIO()
    with contextlib.redirect_stdout(s):
        assert C.main(arg + ['--tests-green']) == 1
    assert 'R1 O-init' not in s.getvalue()
# 5 the MATLAB side names the same flyers
m = re.search(r"case 'c0d'.*?flyers = \{(.*?)\};", open(os.path.join(ROOT, 'checks', 's5_check.m')).read(), re.S)
assert tuple(re.findall(r"'(\w+)'", m.group(1))) == C.FLYERS
print('test_c0_eval: ALL PASS')
