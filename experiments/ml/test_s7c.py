"""Planted tests of the S7c / v5b additions (analysis/staged/env/S78_criteria.md Section 15): s78_eval.py --version v5b and s7c_merge.py. Synthetic tables only.
The last block (local only) reproduces S7_calib_v5.json byte for byte from the S7b tables: version v5 must not move. Run: python3 -I experiments/ml/test_s7c.py"""
import contextlib
import io
import json
import os
import sys
import tempfile

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s78_eval as S  # noqa: E402
import s7c_merge as C  # noqa: E402
import test_s7b as T  # noqa: E402  (its planted tables; importing it also runs its checks)

FAILS = []
O5, A5 = S.OURS5, S.ABL5
F16 = S.VERSIONS['v5b']['flyers']


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + '[s7c] ' + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


check('test_s7b itself passes', not T.FAILS)
check('v5b flyers: the 10 of v5 plus six, 16 in all; the *5 members first in each family',
      len(F16) == 16 == len(set(F16)) and set(F16) == set(S.VERSIONS['v5']['flyers']) | set(S.NEW5) and S.FAMILIES_V5B['IAE'][0] == 'iaer5' and S.FAMILIES_V5B['VB'][0] == 'vb5'
      and S.FAMILIES_V5B['PX4'] == ['e0p', 'e0p_def'] and all(v[:-1] + '2' in S.COMPETITORS for v in S.NEW5))
fz = json.load(open(os.path.join(HERE, '..', '..', 'analysis', 'staged', 'env', 'S7_calib_v5.json')))
check('the frozen DEFF is the one of S7_calib_v5.json, and it gives a = 17, x_max 21', S.DEFF_V5 == fz['deff'] and S.margin(600, S.DEFF_V5) == fz['margin'] and fz['margin']['a'] == 17 and S.x_max(fz['margin']) == 21 == fz['x_max'])
check('v5 has no same-base family and the old families', S.vcfg('v5')['same_base'] == {} and S.vcfg('v5')['families'] is S.FAMILIES)

# ---- mechanics
sg, fl, ft, ref = T.planted_v5()
nf = pd.concat([fl[fl.flyer == v[:-1] + '2'].assign(flyer=v) for v in S.NEW5], ignore_index=True)
nx = pd.concat([ft[ft.flyer == v[:-1] + '2'].assign(flyer=v) for v in S.NEW5], ignore_index=True)
ds = [k for k in nx.columns if k.startswith('ds')]
nx[ds] = nx[ds] * 1.1
m = C.merge(fl, ft, nf, nx, sg.seed)
fl6, ft6 = m['flights'], m['features']
v_, st = T.mech(fl6, ft6, sg, ref, version='v5b')
check('clean planted 9600 rows -> PASS, with one M8c line per new flyer', len(fl6) == 9600 and v_ == 'PASS' and all('M8c-' + v in st for v in S.NEW5), (v_, st))
SD = int(sg.seed[5])
check('M3 not confirmed -> INCOMPLETE', T.mech(fl6, ft6, sg, ref, green=False, version='v5b')[0] == 'INCOMPLETE')
same = ft6.copy()
same.loc[(same.flyer == 'vb5') & (same.seed == SD), ds] = same[(same.flyer == 'vb2') & (same.seed == SD)][ds].to_numpy()
_, st = T.mech(fl6, same, sg, ref, version='v5b')
check('fault: vb5 curve identical to vb2 on one seed -> only M8c-vb5 FAIL', st['M8c-vb5'] == 'FAIL' and st['M8c-vbt5'] == 'PASS' and st['M8s'] == 'PASS', st)
check('fault: a flipped iaer5 flight -> M10 FAIL', T.mech(T.setr(fl6, 'iaer5', SD, tilt_max=1.7), ft6, sg, ref, version='v5b')[1]['M10'] == 'FAIL')
check('fault: a law on an iaer1005 flight -> M4b FAIL', T.mech(T.setr(fl6, 'iaer1005', SD, law_present=1), ft6, sg, ref, version='v5b')[1]['M4b'] == 'FAIL')
check('fault: vbt5 without GNSS velocity -> M5 FAIL', T.mech(T.setr(fl6, 'vbt5', SD, vel_fused=0), ft6, sg, ref, version='v5b')[1]['M5'] == 'FAIL')
check('e2cm5 on the sig = 0 bound still allowed (Section 14)', T.mech(*T.law0(fl6, ft6, O5, 0.0), sg, ref, version='v5b')[0] == 'PASS')
check('the v5 table is not a v5b table, nor the reverse', T.mech(fl, ft, sg, ref, version='v5b')[1]['M0'] == 'FAIL' and T.mech(fl6, ft6, sg, ref)[1]['M0'] == 'FAIL')


# ---- calibration, choice of the opponent, judgement
def tab(base, seed, over):
    s_ = T.segments(600, base)
    d = {f: dict(D=30.0, cs=1.0) for f in F16}
    for k, x in over.items():
        d[k] = dict(D=x, cs=1.0)
    return s_, T.table(s_, d, seed)


s7, t7 = tab(1000, 1, {O5: 60.0, A5: 50.0, 'iaert5': 55.0, 'iaer2': 40.0, 'vb2': 48.0, 'vbt5': 45.0, 'e0p': 50.0})
cal = S.calibrate(t7, s7, version='v5b')
check('calibrate: the stronger member over both bases is the opponent (IAE new base, VB old base)', cal['chosen'] == {'IAE': 'iaert5', 'VB': 'vb2', 'PX4': 'e0p'}, cal['chosen'])
check('calibrate: the strongest same-base member is stored apart', cal['chosen_same_base'] == {'IAE': 'iaert5', 'VB': 'vbt5'}, cal['chosen_same_base'])
check('calibrate: DEFF, a and x_max are the frozen ones whatever the data say; the new estimates are logged', cal['deff'] == S.DEFF_V5 and cal['margin']['a'] == 17 and cal['x_max'] == 21 and len(cal['deff_by_flyer']) == 16)
_, tt = tab(1000, 1, {O5: 60.0, 'iaer5': 50.0, 'iaer2': 50.0})
check('a tie goes to the same-base member', S.calibrate(tt, s7, version='v5b')['chosen']['IAE'] == 'iaer5')
s8, t8 = tab(50000, 2, {O5: 60.0, A5: 50.0, 'iaert5': 55.0, 'iaer2': 40.0, 'vb2': 48.0, 'vbt5': 45.0, 'e0p': 50.0})
txt, res = S.judge(t8, s8, json.loads(json.dumps(cal)))
check('judge v5b: WIN, against iaert5 / vb2 / e0p; S1b printed; all other members in S1', res['verdict'] == 'C1-EQ WIN' and res['R']['IAE']['member'] == 'iaert5' and 'S1b same base' in txt and 'IAE (iaer1005)' in txt and 'VB (vbt5)' in txt, txt[:500])
check('calib report lists the 16 flyers', all(f'  {f}: c' in S.calib_report(cal) for f in F16))

# ---- merge faults
bad = lambda **k: T.raises(C.MergeError, lambda: C.merge(k.get('a', fl), k.get('b', ft), k.get('c', nf), k.get('d', nx), k.get('s', sg.seed)))  # noqa: E731
check('merge faults: missing new row, duplicate, extra column, wrong tag, foreign flyer, orphan export row, seed set', bad(c=nf.iloc[1:]) and bad(c=pd.concat([nf, nf.iloc[[3]]])) and bad(c=nf.assign(z=1))
      and bad(c=nf.assign(tag='v5')) and bad(c=nf.assign(flyer=nf.flyer.replace({'vb5': 'vb2'}))) and bad(d=nx.assign(seed=nx.seed + 1000)) and bad(s=list(sg.seed)[1:]))
with tempfile.TemporaryDirectory() as td:
    ps = {}
    for k, t in dict(a=fl, b=ft, c=nf, d=nx, seg=sg, ref=ref).items():
        ps[k] = os.path.join(td, k + '.csv')
        t.to_csv(ps[k], index=False)
    o = os.path.join(td, 'o')
    cj = os.path.join(td, 'cal.json')
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        r1 = C.main(['--old-flights', ps['a'], '--old-features', ps['b'], '--new-flights', ps['c'], '--new-features', ps['d'], '--out-dir', o])
        r2 = S.main(['calibrate', '--features', os.path.join(o, 's7v5b_features.csv'), '--flights', os.path.join(o, 's7v5b_flights.csv'), '--segments', ps['seg'], '--tests-green', '--version', 'v5b',
                     '--ref-e2cm3', ps['ref'], '--out', cj])
    check('CLI: merge then calibrate v5b writes a freeze file with version v5b', r1 == 0 and r2 in (0, 3) and json.load(open(cj))['version'] == 'v5b', (r1, r2, buf.getvalue()[-400:]))

# ---- version v5 has not moved (local only)
D = os.environ.get('S7B_TABLES', '/tmp/claude-0/-home-user-yaw-modulated-gnss-denied-uav/eee23d57-c007-50cf-bca1-b5965e64a598/scratchpad/s7v5')
if os.path.exists(os.path.join(D, 's7v5_flights.csv')):
    with tempfile.TemporaryDirectory() as td, contextlib.redirect_stdout(io.StringIO()):
        cj = os.path.join(td, 'x.json')
        S.main(['calibrate', '--features', os.path.join(D, 's7v5_features.csv'), '--flights', os.path.join(D, 's7v5_flights.csv'), '--segments', os.path.join(HERE, '..', '..', 'data', 's7', 's7_segments.csv'),
                '--tests-green', '--version', 'v5', '--ref-e2cm3', os.path.join(D, 's7v5_ref_e2cm3.csv'), '--out', cj])
        same = open(cj, 'rb').read() == open(os.path.join(HERE, '..', '..', 'analysis', 'staged', 'env', 'S7_calib_v5.json'), 'rb').read()
    check('version v5 on the S7b tables reproduces the frozen S7_calib_v5.json byte for byte', same)
else:
    print('SKIP v5 byte-for-byte reproduction (S7b tables not on this machine; set S7B_TABLES)')
print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == '__main__':
    sys.exit(1 if FAILS else 0)
