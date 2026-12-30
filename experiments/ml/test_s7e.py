"""Planted tests of the S7e / v5d additions (analysis/staged/env/S78_criteria.md Section 19): s78_eval.py --version v5d and s7c_merge.py --to v5d. Synthetic tables only.
The last block (local only) reproduces S7_calib_v5c.json byte for byte: version v5c must not move. Run: python3 -I experiments/ml/test_s7e.py"""
import contextlib
import io
import os
import sys
import tempfile

import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import s78_eval as S  # noqa: E402
import s7c_merge as C  # noqa: E402
with contextlib.redirect_stdout(io.StringIO()):
    import test_s7d as T7  # noqa: E402  (its planted 22-flyer tables; importing it also runs its checks)
T = T7.T
FAILS = []
HD = 'e0p_def_hd'
F23 = S.VERSIONS['v5d']['flyers']


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + '[s7e] ' + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


check('test_s7d itself passes', not T7.FAILS, T7.FAILS)
check('v5d: the 22 flyers of v5c plus e0p_def_hd in the PX4 family; v5c itself unchanged', len(F23) == 23 == len(set(F23)) and set(F23) - set(T7.F22) == {HD} and len(S.VERSIONS['v5c']['flyers']) == 22
      and S.vcfg('v5d')['families']['PX4'] == ['e0p', 'e0p_def', 'e0p_def_cm', HD] and HD not in S.vcfg('v5c')['families']['PX4'] and S.vcfg('v5d')['noapply'] == S.vcfg('v5c')['noapply'])

# ---- merge and mechanics
nf = T7.FL[T7.FL.flyer == 'e0p_def'].assign(flyer=HD)
nx = T7.FT[T7.FT.flyer == 'e0p_def'].assign(flyer=HD)
nx[T7.ds] = nx[T7.ds] * 1.13
m = C.merge(T7.FL, T7.FT, nf, nx, T7.sg.seed, to='v5d')
FL, FT = m['flights'], m['features']


def mech(fl, ft, **k):
    v, st = T.mech(fl, ft, T7.sg, T7.ref, version='v5d', **k)
    return v, sorted(a for a, b in st.items() if b == 'FAIL')


SD = T7.SD
check('clean planted 13800 rows -> PASS', len(FL) == 13800 and mech(FL, FT) == ('PASS', []), mech(FL, FT))
x = FT.copy()
x.loc[(x.flyer == HD) & (x.seed == SD), T7.ds] = x[(x.flyer == 'e0p_def') & (x.seed == SD)][T7.ds].to_numpy()
check('fault: e0p_def_hd flew like e0p_def on one seed -> only M8k FAIL', mech(FL, x)[1] == ['M8k-' + HD], mech(FL, x))
check('fault: e0p_def_hd with the GNSS velocity flag of the E2 base -> M5 FAIL', mech(T.setr(FL, HD, SD, vel_fused=1), FT)[1] == ['M5'])
check('fault: a law on an e0p_def_hd flight -> M4b FAIL', mech(T.setr(FL, HD, SD, law_present=1), FT)[1] == ['M4b'])
check('fault: one e0p_def_hd flight missing -> M0 FAIL', 'M0' in mech(FL.iloc[:-1], FT)[1])
check('a v5c table is not a v5d table', 'M0' in mech(T7.FL, T7.FT)[1])
raised = lambda **k: T.raises(C.MergeError, lambda: C.merge(k.get('a', T7.FL), T7.FT, k.get('c', nf), nx, T7.sg.seed, to='v5d'))  # noqa: E731
check('merge faults: a missing new row, a duplicate, a foreign flyer, the v5b tables as old', raised(c=nf.iloc[1:]) and raised(c=pd.concat([nf, nf.iloc[[3]]])) and raised(c=nf.assign(flyer='e0p_def_cm')) and raised(a=T7.f16))

# ---- calibration
s7 = T.segments(600, 1000)
OV = T7.OV | {HD: 42.0}
t7 = T.table(s7, {f: dict(D=OV.get(f, 30.0), cs=1.0) for f in F23}, 1)
cal = S.calibrate(t7, s7, version='v5d')
old = S.calibrate(t7[t7.flyer != HD], s7, version='v5c')
check('calibrate: all 22 old entries, the regime, the margin and x_max identical to v5c', all(cal['flyers'][f] == old['flyers'][f] for f in old['flyers']) and set(cal['flyers']) == set(F23)
      and all(cal[k] == old[k] for k in ('regime', 'margin', 'x_max', 'deff', 'chosen_twin')))
check('the strongest PX4 stays the opponent, whatever its compass', cal['chosen']['PX4'] == 'e0p_def_cm')
t2 = T.table(s7, {f: dict(D=(OV | {HD: 55.0}).get(f, 30.0), cs=1.0) for f in F23}, 1)
c2 = S.calibrate(t2, s7, version='v5d')
f2 = S.s8_flyers(c2)
check('both compass variants fly at S8 whatever S7 chooses', c2['chosen']['PX4'] == HD and {HD, 'e0p_def_cm', 'e0p_def'} <= set(f2) and len(f2) == len(set(f2)) <= 14
      and {HD, 'e0p_def_cm', 'e0p_def'} <= set(S.s8_flyers(cal)) and HD not in S.s8_flyers(old), f2)

# ---- version v5c has not moved (local only)
D = os.environ.get('S7D_TABLES', '/tmp/claude-0/-home-user-yaw-modulated-gnss-denied-uav/eee23d57-c007-50cf-bca1-b5965e64a598/scratchpad/s7v5c')
R = os.path.join(os.path.dirname(D), 's7v5', 's7v5_ref_e2cm3.csv')
if os.path.exists(os.path.join(D, 's7v5c_flights.csv')) and os.path.exists(R):
    with tempfile.TemporaryDirectory() as td, contextlib.redirect_stdout(io.StringIO()):
        cj = os.path.join(td, 'x.json')
        S.main(['calibrate', '--features', os.path.join(D, 's7v5c_features.csv'), '--flights', os.path.join(D, 's7v5c_flights.csv'), '--segments', os.path.join(ROOT, 'data', 's7', 's7_segments.csv'),
                '--tests-green', '--version', 'v5c', '--ref-e2cm3', R, '--out', cj])
        same = open(cj, 'rb').read() == open(os.path.join(ROOT, 'analysis', 'staged', 'env', 'S7_calib_v5c.json'), 'rb').read()
    check('version v5c on the S7d tables reproduces the frozen S7_calib_v5c.json byte for byte', same)
else:
    print('SKIP v5c byte-for-byte reproduction (S7d tables not on this machine; set S7D_TABLES)')
print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == '__main__':
    sys.exit(1 if FAILS else 0)
