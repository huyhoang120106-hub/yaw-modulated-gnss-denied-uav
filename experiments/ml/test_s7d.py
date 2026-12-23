"""Planted tests of the S7d / v5c additions (analysis/staged/env/S78_criteria.md Section 18): s78_eval.py --version v5c and s7c_merge.py --to v5c. Synthetic tables only.
The last block (local only) reproduces S7_calib_v5b.json byte for byte: version v5b must not move. Run: python3 -I experiments/ml/test_s7d.py"""
import contextlib
import io
import json
import os
import re
import sys
import tempfile

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import s78_eval as S  # noqa: E402
import s7c_merge as C  # noqa: E402
with contextlib.redirect_stdout(io.StringIO()):
    import test_s7c as T7  # noqa: E402  (its planted 16-flyer tables; importing it also runs its checks)
T = T7.T

FAILS = []
F22 = S.VERSIONS['v5c']['flyers']
BASE = {v: v.rsplit('_', 1)[0] for v in S.NEW5C}


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + '[s7d] ' + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


check('test_s7c itself passes', not T7.FAILS, T7.FAILS)
check('v5c flyers: the 16 of v5b plus six, 22 in all; the twins are e0cm5 and e0cm5_pool', len(F22) == 22 == len(set(F22)) and set(F22) == set(S.VERSIONS['v5b']['flyers']) | set(S.NEW5C)
      and S.vcfg('v5c')['noapply'] == ('e0cm5', 'e0cm5_pool') and S.vcfg('v5b')['noapply'] == ('e0cm5',) and S.vcfg('v3')['noapply'] == ('e0cm3',))
src = open(os.path.join(ROOT, 'config', 'p3n_wlaw.m')).read()
for key, want in S.CONST_LAW.items():
    got = {a: float(b) for a, b in re.findall(r'w\.(sig|T|q) = ([0-9.]+);', src[src.index(f"case '{key}'"):].split('case ', 2)[1])}
    check(f'constant law {key} equals config/p3n_wlaw.m', got == {a: b for a, b in zip(('sig', 'T', 'q'), want) if b is not None}, got)

# ---- mechanics
sg, ref = T7.sg, T7.ref
E0 = dict(em0_sig_h=1.5, em0_tau_h=16.0, em0_q_wbar=0.01)
f16 = T7.fl6.assign(**E0, em_sig_h=1.5, em_tau_h=16.0, em_q_wbar=0.01)
ds = [k for k in T7.ft6.columns if k.startswith('ds')]
nf, nx = [], []
for i, v in enumerate(S.NEW5C):
    a = f16[f16.flyer == BASE[v]].assign(flyer=v)
    w = S.CONST_LAW.get(v.rsplit('_', 1)[1], (None,) * 3)
    for col, x in zip(('sig_h', 'tau_h', 'q_wbar'), w):
        if x is not None:
            a['em_' + col] = x
    nf.append(a)
    b = T7.ft6[T7.ft6.flyer == BASE[v]].assign(flyer=v)
    b[ds] = b[ds] * (1.05 + 0.01 * i)
    nx.append(b)
nf, nx = pd.concat(nf, ignore_index=True), pd.concat(nx, ignore_index=True)
m = C.merge(f16, T7.ft6, nf, nx, sg.seed, to='v5c')
FL, FT = m['flights'], m['features']


def mech(fl, ft, **k):
    v, st = T.mech(fl, ft, sg, ref, version='v5c', **k)
    return v, sorted(a for a, b in st.items() if b == 'FAIL')


SD = int(sg.seed[5])
check('clean planted 13200 rows -> PASS', len(FL) == 13200 and mech(FL, FT) == ('PASS', []), mech(FL, FT))
check('M3 not confirmed -> INCOMPLETE', mech(FL, FT, green=False)[0] == 'INCOMPLETE')
for v in S.NEW5C:
    x = FT.copy()
    x.loc[(x.flyer == v) & (x.seed == SD), ds] = x[(x.flyer == BASE[v]) & (x.seed == SD)][ds].to_numpy()
    r = mech(FL, x)
    check(f'fault: {v} flew like {BASE[v]} on one seed -> only M8k-{v} FAIL', r[1] == ['M8k-' + v], r)
for v, kw in (('iaer1005_pool', dict(em_q_wbar=0.01)), ('vb5_q05', dict(em_sig_h=0.7495)), ('e0cm5_pool', dict(em_tau_h=16.0)), ('iaer1005_q10', dict(em_q_wbar=0.05))):
    r = mech(T.setr(FL, v, SD, **kw), FT)
    check(f'fault: {v} with {kw} -> only M4k FAIL', r[1] == ['M4k'], r)
r = mech(T.setr(FL, 'e0cm5_pool', SD, c3_move=0.5), FT)
check('fault: a learned law applied by e0cm5_pool -> M4b FAIL', r[1] == ['M4b'], r)
check('fault: a law on a vb5_pool flight -> M4b FAIL', mech(T.setr(FL, 'vb5_pool', SD, law_present=1), FT)[1] == ['M4b'])
check('fault: e0p_def_cm with GNSS velocity -> M5 FAIL', mech(T.setr(FL, 'e0p_def_cm', SD, vel_fused=1), FT)[1] == ['M5'])
check('fault: a flipped iaer1005_pool flight -> M10 FAIL', mech(T.setr(FL, 'iaer1005_pool', SD, tilt_max=1.7), FT)[1] == ['M10'])
check('fault: one flight missing -> M0 FAIL', 'M0' in mech(FL.iloc[:-1], FT)[1])
check('a v5b table is not a v5c table', 'M0' in mech(f16, T7.ft6)[1])
check('e0cm5_pool on the sig = 0 bound allowed', mech(*T.law0(FL, FT, 'e0cm5_pool', 0.0))[0] == 'PASS', mech(*T.law0(FL, FT, 'e0cm5_pool', 0.0)))


# ---- calibration
def tab(base, seed, over):
    s_ = T.segments(600, base)
    return s_, T.table(s_, {f: dict(D=over.get(f, 30.0), cs=1.0) for f in F22}, seed)


OV = {'e2cm5': 60.0, 'e0cm5': 50.0, 'e0cm5_pool': 53.0, 'iaer1005': 45.0, 'iaer1005_pool': 48.0, 'iaer1005_q10': 46.0, 'vb5': 47.0, 'vb5_q05': 44.0, 'e0p_def': 41.0, 'e0p_def_cm': 43.0}
s7, t7 = tab(1000, 1, OV)
cal = S.calibrate(t7, s7, version='v5c')
check('calibrate: the stronger rivals are chosen, the frozen margin stays', cal['chosen'] == {'IAE': 'iaer1005_pool', 'VB': 'vb5', 'PX4': 'e0p_def_cm'} and cal['chosen_twin']['W20'] == 'e0cm5_pool'
      and set(cal['chosen_w50']) == {'IAE', 'VB', 'PX4'} and cal['deff'] == S.DEFF_V5 and cal['margin']['a'] == 17 and cal['x_max'] == 21, (cal['chosen'], cal['chosen_twin']))
old = S.calibrate(t7[t7.flyer.isin(S.VERSIONS['v5b']['flyers'])], s7, version='v5b')
check('calibrate: the 16 old flyers and the regime entries are identical in v5b and v5c', all(cal['flyers'][f] == old['flyers'][f] for f in old['flyers']) and cal['regime'] == old['regime'] and 'chosen_twin' not in old)
check('the report names the twin', 'strongest E2 without learning (P3): W 20 e0cm5_pool' in S.calib_report(cal) and all(f'  {f}: c' in S.calib_report(cal) for f in F22))

# ---- merge
bad = lambda **k: T.raises(C.MergeError, lambda: C.merge(k.get('a', f16), k.get('b', T7.ft6), k.get('c', nf), k.get('d', nx), k.get('s', sg.seed), to='v5c'))  # noqa: E731
check('merge faults: missing new row, duplicate, extra column, foreign flyer, orphan export row, seed set, v5 tables as old', bad(c=nf.iloc[1:]) and bad(c=pd.concat([nf, nf.iloc[[3]]])) and bad(c=nf.assign(z=1))
      and bad(c=nf.assign(flyer=nf.flyer.replace({'vb5_pool': 'vb5'}))) and bad(d=nx.assign(seed=nx.seed + 1000)) and bad(s=list(sg.seed)[1:]) and bad(a=T7.fl, b=T7.ft))

# ---- version v5b has not moved (local only)
D = os.environ.get('S7C_TABLES', '/tmp/claude-0/-home-user-yaw-modulated-gnss-denied-uav/eee23d57-c007-50cf-bca1-b5965e64a598/scratchpad/s7v5b')
R = os.path.join(os.path.dirname(D), 's7v5', 's7v5_ref_e2cm3.csv')
if os.path.exists(os.path.join(D, 's7v5b_flights.csv')) and os.path.exists(R):
    with tempfile.TemporaryDirectory() as td, contextlib.redirect_stdout(io.StringIO()):
        cj = os.path.join(td, 'x.json')
        S.main(['calibrate', '--features', os.path.join(D, 's7v5b_features.csv'), '--flights', os.path.join(D, 's7v5b_flights.csv'), '--segments', os.path.join(ROOT, 'data', 's7', 's7_segments.csv'),
                '--tests-green', '--version', 'v5b', '--ref-e2cm3', R, '--out', cj])
        same = open(cj, 'rb').read() == open(os.path.join(ROOT, 'analysis', 'staged', 'env', 'S7_calib_v5b.json'), 'rb').read()
    check('version v5b on the S7c tables reproduces the frozen S7_calib_v5b.json byte for byte', same)
else:
    print('SKIP v5b byte-for-byte reproduction (S7c tables not on this machine; set S7C_TABLES)')
print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == '__main__':
    sys.exit(1 if FAILS else 0)
