"""Test of day_guard.py and of the guards / --days filter / skip in wd_segments.py and motus_fetch.py (S7_data_criteria.md T2, B3).
Synthetic fixtures only; nothing is fetched. Run: python3 -I experiments/wd/test_day_guard.py"""
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', 'p1'))
import day_guard as G  # noqa: E402
import wd_segments as W  # noqa: E402

PY = [sys.executable, '-I']
tmp = tempfile.mkdtemp(prefix='dg_')


def a_day(src, side):
    for d, sp in G.split_table(src).items():
        if sp.startswith(side):
            return d
    raise AssertionError('no %s day in %s' % (side, src))


def raises(exc, f, *a, **k):
    try:
        f(*a, **k)
    except exc as e:
        return e
    raise AssertionError('%s did not raise %s' % (f.__name__, exc.__name__))


def run(args):
    return subprocess.run(PY + args, capture_output=True, text=True, cwd=tmp)


# 1 guard: a test day without the S8 flag raises, for every source; with the flag only test days pass
for src in ('motus', 'asit', 'wfip2', 'wfip2_z21_son21m'):
    t, c = a_day(src, 'test'), a_day(src, 'calibration')
    raises(G.TestDayError, G.check_day, src, t)
    raises(G.TestDayError, G.check_day, src, G.iso_day(t))           # either date format
    assert G.check_day(src, c).startswith('calibration')
    assert G.check_day(src, t, s8=True).startswith('test')
    raises(G.TestDayError, G.check_day, src, c, s8=True)             # the two kinds never mix
raises(ValueError, G.check_day, 'motus', '20300101')                 # not in the list
raises(ValueError, G.check_day, 'wfip2', a_day('wfip2', 'unused'))   # unused (short)
raises(ValueError, G.check_day, 'other_source', '20181101')          # unknown source
assert issubclass(G.TestDayError, PermissionError)
print('test_day_guard 1: test day without S8 flag raises (4 sources), calibration refused with S8, unlisted refused')

# 2 select_days: default = allowed side only; days file = exactly its days, each checked, nothing silently dropped
for src in ('motus', 'asit', 'wfip2'):
    d0 = G.select_days(src)
    assert d0 and all(G.split_table(src)[d].startswith('calibration') for d in d0)
    d8 = G.select_days(src, s8=True)
    assert d8 and all(G.split_table(src)[d].startswith('test') for d in d8) and not set(d0) & set(d8)
f = os.path.join(tmp, 'days.txt')
c1, c2, t1 = a_day('asit', 'calibration'), sorted(G.select_days('asit'))[1], a_day('asit', 'test')
open(f, 'w').write('# comment\n%s\n\n%s  # same day, other format\n%s\n' % (c1, G.iso_day(c1), c2))
assert G.select_days('asit', f) == sorted({c1, c2})
open(f, 'w').write('%s\n%s\n' % (c1, t1))
raises(G.TestDayError, G.select_days, 'asit', f)                     # one test day in the file: the whole request errors
print('test_day_guard 2: select_days default side / --days exact / test day inside the file raises')

# 3 command line of wd_segments: every mode errors on a test day without --s8, before any file or network access
s = os.path.join(HERE, 'wd_segments.py')
tw, ta, tm = a_day('wfip2', 'test'), a_day('asit', 'test'), a_day('motus', 'test')
nofile = os.path.join(tmp, 'does_not_exist')
runs = {
    'wfip2': ['wfip2', 'z21', 'son21m', '21', tw, nofile, os.path.join(tmp, 'o1')],
    'csv': ['csv', 'motus', '-120', '20', tm, nofile, os.path.join(tmp, 'o2')],
    'csv-iso': ['csv', 'motus', '-120', '20', G.iso_day(tm), nofile, os.path.join(tmp, 'o2')],
    'asit': ['asit', nofile, os.path.join(tmp, 'w'), os.path.join(tmp, 'o3'), '--days', f],
}
open(f, 'w').write('%s\n' % ta)
for k, a in runs.items():
    r = run([s] + a)
    assert r.returncode != 0 and 'TestDayError' in r.stderr, (k, r.returncode, r.stderr[-300:])
    assert not os.path.exists(os.path.join(tmp, 'o1')) and not os.path.exists(os.path.join(tmp, 'o2')) \
        and not os.path.exists(os.path.join(tmp, 'o3')), k
r = run([s, 'csv', 'motus', '-120', '20', tm, nofile, os.path.join(tmp, 'o2'), '--test'])
assert r.returncode != 0 and '--s8' in r.stderr                      # the old --test flag is gone
# with --s8 the guard lets the test day through (then fails on the missing file, which proves the guard passed)
r = run([s, 'csv', 'motus', '-120', '20', tm, nofile, os.path.join(tmp, 'o2'), '--s8'])
assert r.returncode != 0 and 'TestDayError' not in r.stderr and 'does_not_exist' in r.stderr, r.stderr[-300:]
print('test_day_guard 3: wd_segments wfip2 / csv / asit error on a test day without --s8; --test refused; --s8 passes the guard')

# 4 motus_fetch command line: error before the network
m = os.path.join(HERE, '..', 'p1', 'motus_fetch.py')
open(f, 'w').write('%s\n' % tm)
r = run([m, os.path.join(tmp, 'mo'), '--days', f])
assert r.returncode != 0 and 'TestDayError' in r.stderr, r.stderr[-300:]
assert not os.path.exists(os.path.join(tmp, 'mo'))
print('test_day_guard 4: motus_fetch --days with a test day errors (TestDayError) before any network access')

# 5 skip finished days (csv mode, a synthetic day under a real calibration day id) and --days filter in single-day mode
cm = a_day('motus', 'calibration')
n = int(W.SEG_S*W.FS) + 3000
rng = np.random.default_rng(0)
src_csv = os.path.join(tmp, 'day.csv')
np.savetxt(src_csv, np.column_stack([rng.normal(3, 1, n), rng.normal(1, 1, n), np.ones(n)]), delimiter=',')
out = os.path.join(tmp, 'bank')
base = [s, 'csv', 'motus', '-120', '20', cm, src_csv, out]
r1 = run(base)
assert r1.returncode == 0 and '1 segments' in r1.stdout, (r1.stdout, r1.stderr[-300:])
assert W.done(out, 'motus', cm) and not os.path.exists(os.path.join(out, 'motus_%s.mat.part' % cm))
r2 = run(base)
assert r2.returncode == 0 and 'already built, skipped' in r2.stdout
rows = open(os.path.join(out, 'segments.csv')).read().strip().split('\n')
assert len(rows) == 2, rows                                          # header + one row: the second run appended nothing
r3 = run(base + ['wrong split'])
assert r3.returncode != 0 and 'disagrees' in r3.stderr
other = [d for d in G.select_days('motus') if d != cm][0]
open(f, 'w').write('%s\n' % other)
r4 = run(base + ['--days', f])
assert r4.returncode == 0 and 'not in the --days file' in r4.stdout
print('test_day_guard 5: finished day skipped, no duplicate rows, split argument must agree, --days filters the single-day mode')

# 6 asit(): with every requested day finished it returns without opening the tar (the tar path does not exist)
ca = a_day('asit', 'calibration')
W.write(out, 'asit', ca, [{k: 0 for k in W.FIELDS} | {'source': 'asit', 'day': ca}], np.zeros((1, 3, 4), np.int16))
open(f, 'w').write('%s\n' % G.iso_day(ca))
W.asit(nofile, tmp, out, s8=False, days_file=f)                     # would raise FileNotFoundError if it opened the tar
raises(FileNotFoundError, W.asit, nofile, tmp, out, False, None)    # without the filter the other days are open work
open(f, 'w').write('%s\n' % ta)
raises(G.TestDayError, W.asit, nofile, tmp, out, False, f)
print('test_day_guard 6: asit() skips finished days without reading the tar; test day in --days raises')

# 7 motus plan(): existing CSV skipped, day absent from the record reported, order kept
import motus_fetch as M  # noqa: E402
d1, d2, d3 = sorted(G.select_days('motus'))[:3]
od = os.path.join(tmp, 'mf')
os.makedirs(od)
open(os.path.join(od, 'motus_%s_anem7.csv' % G.iso_day(d1)), 'w').close()
keys = [G.iso_day(d1) + '.7z', G.iso_day(d2) + '.7z']
assert M.plan([d1, d2, d3], od, 7, keys) == [(G.iso_day(d2), keys[1])]
print('test_day_guard 7: motus plan skips existing CSV and days missing from the record')
print('test_day_guard: pass')
