"""Planted tests of the S8 judge of version v5d (analysis/staged/env/S78_criteria.md Sections 18 and 19, bug L33): flyer set, completeness gate, P3, S9. Synthetic tables only, no S8 wind.
Run: python3 -I experiments/ml/test_s8_judge.py"""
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
with contextlib.redirect_stdout(io.StringIO()):
    import test_s7e as T7  # noqa: E402  (its planted 23-flyer tables; importing it also runs its checks and those of test_s7d)
T = T7.T
FAILS = []


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + '[s8] ' + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


check('test_s7e itself passes', not T7.FAILS, T7.FAILS)
cal = json.loads(json.dumps(T7.cal))
F8 = S.s8_flyers(cal)
check('S8 flyers: e2cm5, both twins, per family the W 20 choice, the W 50 choice and the published member', set(F8) == {'e2cm5', 'e0cm5', 'e0cm5_pool', 'iaer1005', 'vb5', 'e0p_def'} | set(cal['chosen'].values()) | set(cal['chosen_w50'].values()) | {'e0p_def_cm', 'e0p_def_hd'}
      and len(F8) <= 12 and F8[0] == 'e2cm5' and S.s8_flyers(T7.T7.old) == S.VERSIONS['v5b']['flyers'], F8)

# ---- a clean S8 set from the planted S7 rows (seeds moved to the S8 block, tag s8, strap_flag added), distances of a second planted table
OFF = S.S8_RANGE[0] - S.S7_RANGE[0]
sg8 = T7.T7.sg.assign(seed=T7.T7.sg.seed + OFF)
fl8 = T7.FL[T7.FL.flyer.isin(F8)].assign(tag='s8', seed=lambda t: t.seed + OFF, strap_flag=lambda t: (~t.flyer.str.startswith('e0p')).astype(int))
dcols = [f'{a}{w}_{i + 1}' for a in ('ds', 'dg') for w in S.WV for i in range(len(S.CF))]


def features(ov, seed=2):
    t = T.table(sg8, {f: dict(D=ov.get(f, 30.0), cs=1.0) for f in F8}, seed).set_index(['seed', 'flyer'])[dcols]
    base = T7.FT[T7.FT.flyer.isin(F8)].assign(seed=lambda x: x.seed + OFF).drop(columns=dcols)
    return base.merge(t.reset_index(), on=['seed', 'flyer'])


ft8 = features(T7.OV)


def cli(fl, ft, green=True, calib=cal):
    with tempfile.TemporaryDirectory() as td, contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        p = {k: os.path.join(td, k) for k in ('fl', 'ft', 'sg', 'cal', 'out')}
        fl.to_csv(p['fl'], index=False), ft.to_csv(p['ft'], index=False), sg8.to_csv(p['sg'], index=False)
        json.dump(calib, open(p['cal'], 'w'))
        try:
            rc = S.main(['judge', '--features', p['ft'], '--flights', p['fl'], '--segments', p['sg'], '--calib', p['cal'], '--out', p['out']] + (['--tests-green'] if green else []))
        except SystemExit as e:
            return e.code, ''
        return rc, open(p['out']).read()


rc, txt = cli(fl8, ft8)
check('clean complete set -> judged, WIN, P3 PASS against e0cm5_pool, S9 and S3b printed', rc == 0 and 'VERDICT: C1-EQ WIN' in txt and 'e0cm5_pool, chosen on S7): R_law' in txt and ': PASS' in txt.split('P3 learning')[1].split('\n')[0]
      and 'S10 PX4 by compass' in txt and txt.count('    e0p_def_hd W ') == 2 and 'S9 lost flights at EQUAL' in txt and 'S3b W 50' in txt, (rc, txt[:600]))


def refused(name, fl, ft, row, **k):
    rc_, t_ = cli(fl, ft, **k)
    bad = [x.split()[1] for x in t_.split('\n') if x.strip().startswith('FAIL')]
    check(name + ' -> no ratio printed', rc_ == 4 and 'R =' not in t_ and 'VERDICT' not in t_ and (row in bad or row == 'INCOMPLETE' and 'INCOMPLETE' in t_), (rc_, bad, t_[-300:]))


pick = fl8.seed.isin(sg8.seed[:75]) & (fl8.flyer == 'iaer1005')
refused('L33: 75 iaer1005 flights missing in both tables', fl8[~pick], ft8[~(ft8.seed.isin(sg8.seed[:75]) & (ft8.flyer == 'iaer1005'))], 'M0')
refused('75 iaer1005 rows missing in the export only', fl8, ft8[~(ft8.seed.isin(sg8.seed[:75]) & (ft8.flyer == 'iaer1005'))], 'M2')
refused('one unreadable file', T.setr(fl8, 'vb5', int(sg8.seed[3]), readable=0), ft8, 'M1')
refused('e2cm5 without the strapdown base', T.setr(fl8, 'e2cm5', int(sg8.seed[3]), strap_flag=0), ft8, 'M5s')
refused('a rival without its constant law', T.setr(fl8, 'e0cm5_pool', int(sg8.seed[3]), em_q_wbar=0.01), ft8, 'M4k')
refused('a wrong tag', fl8.assign(tag='s7'), ft8, 'M0')
refused('tests not confirmed', fl8, ft8, 'INCOMPLETE', green=False)
check('an older calibration file is refused (v5c, v5b)', all(cli(fl8, ft8, calib=json.loads(json.dumps(c)))[0] == 2 for c in (T7.old, T7.T7.old)))

# ---- P3: fixed sequence
_, r = S.judge(features(T7.OV | {'e0cm5_pool': 60.0}), sg8, cal)
check('P3 with a twin as good as E2 -> tested, not passed; verdict unchanged', r['verdict'] == 'C1-EQ WIN' and r['p3']['tested'] and not r['p3']['passed'], r['p3'])
t_, r = S.judge(features(T7.OV | {'e0p_def_cm': 70.0}), sg8, cal)
check('P3 is not tested when P1 fails', r['verdict'] == 'C1-EQ LOSE' and not r['p3']['tested'] and not r['p3']['passed'] and 'NOT TESTED' in t_, r['p3'])

# ---- S9: exact planted curve. e2 commands 100 / c and loses nothing; the rival commands 80 / c and loses 10 % of the flights at every scale below 1, 30 % below 0.75
n = 600
seg = T.segments(n, 5000)
rows = []
for i, sd in enumerate(seg.seed):
    for f, d0 in (('a', 100.0), ('b', 80.0), ('c', 5.0)):
        x = dict(seed=sd, flyer=f, cls='light')
        for w in S.WV:
            for k, c in enumerate(S.CF):
                x[f'ds{w}_{k + 1}'] = d0 / c
                x[f'dg{w}_{k + 1}'] = float(f != 'a' and ((c < 0.95 and i % 10 == 0) or (c < 0.75 and i % 10 in (1, 2))))
        rows.append(x)
df = pd.DataFrame(rows)
fds = {f: S.FlyerData(df, seg, f) for f in 'abc'}
q = S.equal_distance(fds, S.day_codes(seg), 'a', S.I_C1, ['b', 'c'], 20, reps=200)
b = q['rivals']['b']
check('S9: D = 100 m; the rival lies exactly at its scale 0.8 (80 / 0.8 = 100): 10 % lost, +10 points, interval around it', abs(q['D'] - 100) < 1e-9 and q['ours'] == 0 and abs(b['share'] - 0.1) < 1e-9 and b['diff_ci'][0] <= 0.1 <= b['diff_ci'][1]
      and b['reached'], q)
q2 = S.equal_distance(fds, S.day_codes(seg), 'a', S.I_C1 - 1, ['b'], 20, reps=50)          # a at c = 0.9: D = 111.11 m, between 80 / 0.8 = 100 (10 %) and 80 / 0.7 = 114.29 (30 %)
lam = (100 / 0.9 - 100) / (80 / 0.7 - 100)
check('S9: between two scales the loss is the mixture that gives exactly D', abs(q2['rivals']['b']['share'] - (0.1 + 0.2 * lam)) < 1e-9, (q2['rivals']['b'], lam))
check('S9: a rival that cannot reach D is labelled', not q['rivals']['c']['reached'] and abs(q['rivals']['c']['dmax'] - 50) < 1e-9, q['rivals']['c'])
up = df.copy()
up['ds20_40'] = 1e4
check('S9: a commanded distance that grows with the scale -> STOP', T.raises(S.MonotoneError, lambda: S.equal_distance({f: S.FlyerData(up, seg, f) for f in 'ab'}, S.day_codes(seg), 'a', S.I_C1, ['b'], 20, reps=5)))
print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == '__main__':
    sys.exit(1 if FAILS else 0)
