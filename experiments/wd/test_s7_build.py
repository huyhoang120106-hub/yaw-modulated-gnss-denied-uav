"""Test of s7_dayplan.py and s7_build.py on SYNTHETIC fixtures only (S7_data_criteria.md sections 1-3). Run: python3 -I experiments/wd/test_s7_build.py"""
import contextlib
import csv
import io
import json
import os
import sys
import tempfile

import numpy as np
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s7_build as B  # noqa: E402
import s7_dayplan as P  # noqa: E402
import s7_fixtures as X  # noqa: E402

tmp = tempfile.mkdtemp(prefix='s7b_')
P.N_CLASS, P.CAP = 6, 2                         # small fixtures: 6 per class, at most 2 per (source, day)


def quiet(f, *a, **k):
    with contextlib.redirect_stdout(io.StringIO()) as o:
        r = f(*a, **k)
    return r, o.getvalue()


def raises(exc, f, *a, **k):
    try:
        quiet(f, *a, **k)
    except exc as e:
        return e
    raise AssertionError('no %s' % exc.__name__)


def table(out, which, name):
    return list(csv.DictReader(open(os.path.join(out, '%s_%s.csv' % (which, name)))))


# 0 dayplan: water-filling, eligibility by side, dev subtracted, determinism
cal, test = X.lists('cal'), X.lists('test')
X.day_lists(os.path.join(tmp, 'data'), {s: cal[s] + test[s] for s in cal})
dd = os.path.join(tmp, 'data')
assert P.water_fill({'a': 1102, 'b': 329, 'c': 48}, 200) == {'a': 76, 'b': 76, 'c': 48}
assert P.water_fill({'a': 5, 'b': 0, 'c': 100}, 10) == {'a': 5, 'b': 0, 'c': 5}
assert sum(P.water_fill({'a': 50, 'b': 50, 'c': 50}, 100).values()) == 100 and P.water_fill({'a': 1, 'b': 1}, 7) == {'a': 1, 'b': 1}
tg = P.cell_targets(dd)
assert tg['light'] == {'wfip2': 2, 'asit': 2, 'motus': 2}, tg
assert tg['moderate'] == {'wfip2': 3, 'asit': 3, 'motus': 0} and tg['strong'] == tg['moderate'], tg
d7, _, det7 = P.plan('s7', dd, dev={})
d8, _, _ = P.plan('s8', dd, dev={})
for s in P.SOURCES:
    assert d7[s] and all(d in {x[0] for x in cal[s]} for d in d7[s]), 's7 plan holds only calibration days'
    assert d8[s] and all(d in {x[0] for x in test[s]} for d in d8[s]), 's8 plan holds only test days'
assert P.plan('s7', dd, dev={}) == P.plan('s7', dd, dev={})
dev = {('wfip2', cal['wfip2'][0][0], 'light'): 99}              # a day whose light segments were all spent on dev
e = P.day_estimates('wfip2', 's7', dd, dev)
assert e[cal['wfip2'][0][0]]['light'] == 0.0 and e[cal['wfip2'][1][0]]['light'] > 0
assert cal['wfip2'][0][0] not in P.plan('s7', dd, dev=dev)[0]['wfip2']
print('test_s7_build 0: targets 2/2/2 3/3/0 3/3/0 by water-filling, plans keep the sides apart, dev spent days drop out, deterministic')

# 1 S7 build on a synthetic bank (calibration days + a too-strong day + a stuck day + a frozen-split day)
c7 = {s: list(v) for s, v in cal.items()}
c7['wfip2'] += [('20180920', 'toostrong', 'calibration/dev'), ('20180921', 'stuck', 'calibration/dev')]
c7['motus'] += [('20180930', 'light', 'calibration (frozen v1)')]
bank = os.path.join(tmp, 'bank7')
quiet(X.make_bank, bank, c7)
rows = list(csv.DictReader(open(os.path.join(bank, 'segments.csv'))))
dev_src = rows[0]                                               # dev segment: wfip2 first day, seg 0 -> must not be drawn, must be rebuilt equal
devf = os.path.join(tmp, 'dev.csv')
with open(devf, 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(B.COLS)
    w.writerow([92651, 1, dev_src['class'], 'vrlo', dev_src['source'], dev_src['day'], dev_src['seg'], dev_src['start_sample'],
                dev_src['u_mean_20m'], dev_src['sigma_u'], dev_src['split']])
out = os.path.join(tmp, 'out7')
(n, picks, stages), log = quiet(B.run, 's7', bank, out, dd, devf)
assert n['dev_excluded'] == 1 and n['rebuild_checked'] == 1
assert n['cut'] == len(rows) and n['quality'] <= n['cut'] - 1 and n['wqc'] < n['quality'] and n['h'] < n['wqc'], n
seg = table(out, 's7', 'segments')
assert list(seg[0]) == B.COLS and len(B.COLS) == 11
assert [int(r['seed']) for r in seg] == list(range(94001, 94001 + len(seg))) and [int(r['row']) for r in seg] == list(range(1, len(seg) + 1))
for ci, c in enumerate(P.CLASSES):
    mine = [r for r in seg if r['class'] == c]
    assert len(mine) == 6 and stages[c] == 0, (c, len(mine), stages)
    assert [r['vib'] for r in mine] == [B.VIB[j % 3] for j in range(6)]
    a = scipy.io.loadmat(os.path.join(out, 's7_wind_%s.mat' % c))
    assert a['segs_cms'].shape == (6, 3, X.N) and a['segs_cms'].dtype == np.int16 and float(np.ravel(a['fs'])[0]) == 20.0
    for j, r in enumerate(mine):                                # table values are those of the stored (cleaned) series
        u20, su, cc = B.stats(a['segs_cms'][j].astype(float)/100.0, {'wfip2': 21.0, 'asit': 21.0, 'motus': 20.0}[P.day_guard.list_key(r['source'])])
        assert cc == c and abs(u20 - float(r['u_mean_20m'])) < 6e-5 and abs(su - float(r['sigma_u'])) < 6e-5
cell = {(r['class'], P.day_guard.list_key(r['source'])): 0 for r in seg}
for r in seg:
    cell[(r['class'], P.day_guard.list_key(r['source']))] += 1
assert cell[('light', 'motus')] == 2 and cell[('moderate', 'wfip2')] == 3 and cell[('strong', 'asit')] == 3 and ('moderate', 'motus') not in cell, cell
per_day = {}
for r in seg:
    per_day[(r['source'], r['day'])] = per_day.get((r['source'], r['day']), 0) + 1
assert max(per_day.values()) <= P.CAP
assert all(r['split'] == 'calibration/dev' for r in seg), 'frozen / test days never drawn'
assert not any((r['source'], r['day'], r['seg']) == (dev_src['source'], dev_src['day'], dev_src['seg']) for r in seg), 'dev segment drawn'
assert not any(r['day'] in ('20180920', '20180921') for r in seg), 'too-strong (H1) and stuck (WQC) days are out'
qc, fly = table(out, 's7', 'qc'), table(out, 's7', 'fly')
assert all(r['qc_ok'] == '1' for r in qc) and all(r['fly_ok'] == '1' for r in fly) and [r['seed'] for r in qc] == [r['seed'] for r in seg]
assert max(float(r['mean_horizontal_wind']) for r in fly) <= B.F.V45
meta = json.load(open(os.path.join(out, 's7_meta.json')))
assert meta['rule_H']['V45'] == B.F.V45 and meta['wqc']['STUCK_N'] == 20 and meta['counts']['wqc'] == n['wqc']
print('test_s7_build 1: S7 build: %d segments, 6 per class, quotas, cap, seeds 94001.., 11 columns, dev / frozen / H / WQC rejects absent' % len(seg))

# 2 same input, same output (rerun), and C-REBUILD mismatch stops the build
out2 = os.path.join(tmp, 'out7b')
quiet(B.run, 's7', bank, out2, dd, devf)
for nm in ('segments', 'qc', 'fly'):
    assert open(os.path.join(out, 's7_%s.csv' % nm)).read() == open(os.path.join(out2, 's7_%s.csv' % nm)).read()
bad = open(devf).read().replace(dev_src['u_mean_20m'], '99.0000')
open(devf + '.bad', 'w').write(bad)
raises(RuntimeError, B.run, 's7', bank, os.path.join(tmp, 'o3'), dd, devf + '.bad')
print('test_s7_build 2: rerun is identical, a changed dev u_mean stops the build (C-REBUILD)')

# 3 sides never mix: a test row in an S7 bank, a calibration row in an S8 bank
b3 = os.path.join(tmp, 'bank_mixed')
quiet(X.make_bank, b3, {'wfip2': [cal['wfip2'][0], test['wfip2'][0]]})
raises(PermissionError, B.run, 's7', b3, os.path.join(tmp, 'o4'), dd, devf)
raises(PermissionError, B.run, 's8', b3, os.path.join(tmp, 'o5'), dd, devf)
print('test_s7_build 3: S7 refuses a bank with a test row, S8 refuses one with a calibration row')

# 4 select_class stages: cap CAP, cap raised, all passing (fake pool entries)
def fake(src, day, k):
    return {'source': src, 'src_key': src, 'day': day, 'seg': k}

pool = [fake('asit', 'd%d' % (i//2), i) for i in range(12)] + [fake('wfip2', 'e%d' % (i//2), i) for i in range(12)]
p, st = B.select_class(pool, {'asit': 3, 'wfip2': 3}, 6, 1)
assert st == 0 and len(p) == 6 and sum(e['src_key'] == 'asit' for e in p) == 3 and len({id(e) for e in p}) == 6
p, st = B.select_class(pool, {'asit': 6, 'wfip2': 0}, 6, 1)                    # shortfall phase: quota 0 source still helps when asit is capped
assert st == 0 and len(p) == 6
one = [fake('asit', 'x', i) for i in range(5)] + [fake('wfip2', 'y', i) for i in range(4)]
p, st = B.select_class(one, {'asit': 3, 'wfip2': 3}, 8, 1)                     # cap 2 gives 4; cap 12 gives all 9 -> 8 picked
assert st == 1 and len(p) == 8, (st, len(p))
p, st = B.select_class(one, {'asit': 3, 'wfip2': 3}, 20, 1)                    # even all passing are fewer than 20
assert st == 2 and len(p) == 9 and len({id(e) for e in p}) == 9
print('test_s7_build 4: cap 2 -> cap 12 -> all passing, no segment twice, shortfall goes to the other source')
print('test_s7_build: pass')
