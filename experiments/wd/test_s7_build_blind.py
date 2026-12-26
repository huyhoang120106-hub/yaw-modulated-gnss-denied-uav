"""B1 (S7_data_criteria.md section 4): the S8 build prints integers and words only. Runs s7_build.py in a subprocess on a SYNTHETIC
S8 bank and checks every stdout / stderr line with the regex of blind_say.py; also the failure paths (a failing S8 run prints the
exception name only). Run: python3 -I experiments/wd/test_s7_build_blind.py"""
import io
import os
import re
import subprocess
import sys
import tempfile
import contextlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import blind_say as BS  # noqa: E402
import s7_fixtures as X  # noqa: E402

tmp = tempfile.mkdtemp(prefix='s8b_')
cal, test = X.lists('cal'), X.lists('test')
dd = os.path.join(tmp, 'data')
X.day_lists(dd, {s: cal[s] + test[s] for s in cal})
test['wfip2'] = test['wfip2'] + [('20190920', 'toostrong', 'test')]
bank = os.path.join(tmp, 'bank8')
with contextlib.redirect_stdout(io.StringIO()):
    X.make_bank(bank, test)
# the wrapper the test itself runs: small fixture constants, then the real main() of s7_build.py
WRAP = ("import sys; sys.path.insert(0, %r); import s7_dayplan as P, s7_build as B; P.N_CLASS, P.CAP = 6, 2; B.main(sys.argv[1:])" % HERE)


def run(args):
    return subprocess.run([sys.executable, '-I', '-c', WRAP] + args, capture_output=True, text=True, cwd=tmp)


FLOAT = re.compile(r'\d\.\d')

# 1 the regex gate itself
for ok in ('class light pool 12 drawn 6', 'cell light wfip2 pool 3 target 2 drawn 2 days used 1', 'build failed RuntimeError'):
    assert BS.line_ok(ok), ok
for bad in ('mean wind 12.5', 'u = 12 m/s', '12.5', 'a\tb', 'path /x/y.mat', 'sigma 0.3'):
    assert not BS.line_ok(bad), bad
s = BS.Say(strict=True, stream=io.StringIO())
for bad in ('wind 13.2', 'peak 21 m/s'):
    try:
        s(bad)
        raise AssertionError('strict Say printed ' + bad)
    except BS.BlindPrintError:
        pass
BS.Say(strict=False, stream=io.StringIO())('free text 1.5 allowed outside S8')
print('test_s7_build_blind 1: gate refuses decimals and m/s, accepts counts')

# 2 the S8 build on the synthetic bank: exit 0, every line passes, only integers, no day, no segment numbers of a wind
out = os.path.join(tmp, 'out8')
r = run(['s8', bank, out, '--data-dir', dd])
assert r.returncode == 0, (r.returncode, r.stderr)
lines = (r.stdout + r.stderr).splitlines()
assert len(lines) >= 12, lines
for ln in lines:
    assert BS.line_ok(ln) and re.match(r'^[A-Za-z0-9_ :/()=-]*$', ln) and not FLOAT.search(ln), repr(ln)
text = r.stdout + r.stderr
days = {d for v in test.values() for d, _, _ in v}
assert not any(d in text for d in days), 'a test day name was printed'
assert re.search(r'^class light pool \d+ drawn \d+ shortfall \d+ stage \d+ days used \d+$', r.stdout, re.M)
assert os.path.exists(os.path.join(out, 's8_segments.csv')) and os.path.exists(os.path.join(out, 's8_wind_strong.mat'))
seeds = [int(x.split(',')[0]) for x in open(os.path.join(out, 's8_segments.csv')).read().split('\n')[1:] if x]
assert seeds == list(range(93201, 93201 + len(seeds)))
print('test_s7_build_blind 2: S8 build printed %d lines, all integers / words (regex ^[A-Za-z0-9_ :/()=-]*$, no decimals), seeds 93201..' % len(lines))

# 3 failure paths print the exception name only, never a message (a message could hold a wind value or a day)
for args, name in ((['s8', os.path.join(tmp, 'nobank'), os.path.join(tmp, 'o'), '--data-dir', dd], 'FileNotFoundError'),):
    r = run(args)
    assert r.returncode == 2 and r.stdout == '' and r.stderr.strip() == 'build failed ' + name, (r.returncode, r.stdout, r.stderr)
mixed = os.path.join(tmp, 'bank_mixed')
with contextlib.redirect_stdout(io.StringIO()):
    X.make_bank(mixed, {'wfip2': [cal['wfip2'][0], test['wfip2'][0]]})
r = run(['s8', mixed, os.path.join(tmp, 'o'), '--data-dir', dd])
assert r.returncode == 2 and r.stderr.strip() == 'build failed PermissionError' and not os.path.exists(os.path.join(tmp, 'o', 's8_segments.csv'))
r = run(['s8', bank, os.path.join(tmp, 'o9'), '--data-dir', os.path.join(tmp, 'nodata')])
assert r.returncode == 2 and re.match(r'^build failed \w+$', r.stderr.strip()), r.stderr
print('test_s7_build_blind 3: failing S8 runs print "build failed <ExceptionName>" only (exit 2), no message')

# 4 the S7 path is not gated but also prints counts only (nothing in s7_build calls print with a value)
src = open(os.path.join(HERE, 's7_build.py')).read() + open(os.path.join(HERE, 's7_dayplan.py')).read()
assert not re.search(r'(?<![\w.])print\(', src), 'every output line must go through Say'
print('test_s7_build_blind 4: no bare print() in s7_build.py / s7_dayplan.py')
print('test_s7_build_blind: pass')
