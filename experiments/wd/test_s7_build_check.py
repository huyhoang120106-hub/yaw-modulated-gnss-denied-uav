"""Test of s7_build_check.py (D-1 .. D-6, B1) on SYNTHETIC fixtures: a good build passes, each tampering fails the check that owns it.
Run: python3 -I experiments/wd/test_s7_build_check.py"""
import contextlib
import csv
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s7_build as B  # noqa: E402
import s7_build_check as C  # noqa: E402
import s7_dayplan as P  # noqa: E402
import s7_fixtures as X  # noqa: E402
import wind_fly as F  # noqa: E402
import wind_qc as Q  # noqa: E402

tmp = tempfile.mkdtemp(prefix='s7c_')
P.N_CLASS, P.CAP = 6, 2
C.MIN_DAYS_SET, C.MIN_DAYS_STRONG = 6, 3          # fixture-sized (the real values are 40 and 25)
cal, test = X.lists('cal'), X.lists('test')
dd = os.path.join(tmp, 'data')
X.day_lists(dd, {s: cal[s] + test[s] for s in cal})
consts = os.path.join(tmp, 'c.json')
c = F.constants()
json.dump({'g': c['g'], 'm': c['m'], 'D2': c['D2'], 'T_rotor': c['T_rotor'], 'n_rotor': c['n_rotor'], 'tilt_max': c['tilt_max'],
           'K_R': c['K_R'], 'va_max': 14.7}, open(consts, 'w'))


def quiet(f, *a):
    with contextlib.redirect_stdout(io.StringIO()):
        return f(*a)


def check(which, out, bank, extra=()):
    o = io.StringIO()
    with contextlib.redirect_stdout(o):
        rc = C.main([which, out, bank, '--constants', consts, '--data-dir', dd] + list(extra))
    return rc, o.getvalue()


# a good S7 build: c7 has 8 days per set... the fixtures give 7 wfip2 + 7 asit + 3 motus days; the dev file holds one dev segment
bank = os.path.join(tmp, 'bank7')
quiet(X.make_bank, bank, cal)
first = next(csv.DictReader(open(os.path.join(bank, 'segments.csv'))))
devf = os.path.join(tmp, 'dev.csv')
with open(devf, 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(B.COLS)
    w.writerow([92651, 1, first['class'], 'vrlo', first['source'], first['day'], first['seg'], first['start_sample'], first['u_mean_20m'],
                first['sigma_u'], first['split']])
out = os.path.join(tmp, 'o7')
quiet(B.run, 's7', bank, out, dd, devf)
rc, txt = check('s7', out, bank, ['--dev', devf])
assert rc == 0 and txt.count('PASS') == 6 and 'FAIL' not in txt and 'verdict s7 PASS' in txt, txt
print('test_s7_build_check 1: good S7 build: D-1..D-6 PASS, verdict PASS')
print(txt.rstrip())


def tampered(name, fn):
    o = os.path.join(tmp, 'o_' + name)
    shutil.copytree(out, o)
    fn(o)
    return check('s7', o, bank, ['--dev', devf])


def edit_csv(o, name, fn):
    p = os.path.join(o, 's7_%s.csv' % name)
    rows = list(csv.reader(open(p)))
    fn(rows)
    csv.writer(open(p, 'w', newline='')).writerows(rows)


# 2 each tampering fails the owning check (and the verdict)
rc, t = tampered('fly', lambda o: edit_csv(o, 'fly', lambda r: r[1].__setitem__(3, '0')))
assert rc == 1 and 'D-2 FAIL' in t and 'verdict s7 FAIL' in t, t
rc, t = tampered('mean', lambda o: edit_csv(o, 'segments', lambda r: r[2].__setitem__(8, '9.9999')))
assert rc == 1 and 'D-2 FAIL' in t, t
rc, t = tampered('short', lambda o: edit_csv(o, 'segments', lambda r: r.pop()))
assert rc == 1 and 'D-4 FAIL' in t and 'D-6 FAIL' in t and 'STOP' in t, t
rc, t = tampered('hdr', lambda o: edit_csv(o, 'qc', lambda r: r[0].__setitem__(1, 'x')))
assert rc == 1 and 'D-6 FAIL' in t, t
rc, t = tampered('split', lambda o: edit_csv(o, 'segments', lambda r: r[1].__setitem__(10, 'test')))
assert rc == 1 and 'D-2 FAIL' in t, t
rc, t = tampered('day', lambda o: edit_csv(o, 'segments', lambda r: r[1].__setitem__(5, test['wfip2'][0][0])))
assert rc == 1 and 'D-3 FAIL' in t and 'wrong side 1' in t, t        # a test-side day inside the S7 table
bad_c = os.path.join(tmp, 'c_bad.json')
json.dump({**json.load(open(consts)), 'D2': 0.28}, open(bad_c, 'w'))
o = io.StringIO()
with contextlib.redirect_stdout(o):
    rc = C.main(['s7', out, bank, '--constants', bad_c, '--data-dir', dd, '--dev', devf])
assert rc == 1 and 'D-1 FAIL' in o.getvalue()
Q.STUCK_N = 21                                                  # a changed WQC constant is caught
rc, t = check('s7', out, bank, ['--dev', devf])
assert rc == 1 and 'D-1 FAIL' in t
Q.STUCK_N = 20
print('test_s7_build_check 2: flipped fly_ok, wrong u_mean, dropped row, bad header, wrong split, a test-side day, wrong D2 in the JSON, changed WQC constant all FAIL')

# 3 C-DISJOINT against the other set's table: a common day fails
oo = os.path.join(tmp, 'o_other')
os.makedirs(oo)
shutil.copy(os.path.join(out, 's7_segments.csv'), os.path.join(oo, 's8_segments.csv'))
rc, t = check('s7', out, bank, ['--dev', devf, '--other', oo])
assert rc == 1 and 'D-3 FAIL' in t and re.search(r'common days [1-9]', t), t
print('test_s7_build_check 3: C-DISJOINT fails when the other table shares days')

# 4 S8: strict print gate in the check, B1 on a log, B3 runs the day-guard test, B4-B7 listed as manual
b8 = os.path.join(tmp, 'bank8')
quiet(X.make_bank, b8, test)
o8 = os.path.join(tmp, 'o8')
wrap = ("import sys; sys.path.insert(0, %r); import s7_dayplan as P, s7_build as B; P.N_CLASS, P.CAP = 6, 2; B.main(sys.argv[1:])" % HERE)
r = subprocess.run([sys.executable, '-I', '-c', wrap, 's8', b8, o8, '--data-dir', dd], capture_output=True, text=True)
assert r.returncode == 0, r.stderr
log = os.path.join(tmp, 'build.log')
open(log, 'w').write(r.stdout + r.stderr)
rc, t = check('s8', o8, b8, ['--log', log])
assert rc == 0 and 'D-5 B1 PASS' in t and 'D-5 B2 PASS' in t and 'D-5 B3 PASS' in t and 'MANUAL' in t and 'verdict s8 PASS' in t, t
assert all(re.match(r'^[A-Za-z0-9_ :/()=-]*$', ln) and not re.search(r'\d\.\d', ln) for ln in t.splitlines()), t
open(log, 'a').write('mean wind 12.5 m/s\n')                    # a value in the log: B1 fails
rc, t = check('s8', o8, b8, ['--log', log])
assert rc == 1 and 'D-5 B1 FAIL' in t
rc, t = check('s8', o8, b8)
assert rc == 1 and 'D-5 B1 FAIL' in t                            # no log given: B1 cannot pass
print('test_s7_build_check 4: S8 check output passes the print gate; B1 fails on a value in the log or a missing log')
print('test_s7_build_check: pass')
