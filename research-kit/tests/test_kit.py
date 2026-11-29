"""Research kit self-test (offline): python3 research-kit/tests/test_kit.py"""
import json
import os
import subprocess
import sys
import tempfile

K = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'skills')
VN = os.path.join(K, 'rk-verify', 'scripts', 'verify_numbers.py')
LS = os.path.join(K, 'rk-lessons', 'scripts', 'lessons.py')
sys.path.insert(0, os.path.join(K, 'rk-verify', 'scripts'))
import verify_citations as VC  # noqa: E402

with tempfile.TemporaryDirectory() as d:
    out = os.path.join(d, 'out.txt')
    open(out, 'w').write('rho 1.2149 median L* 53.6 m; share 0.12; n 8797\n')
    rep = os.path.join(d, 'rep.md')
    open(rep, 'w').write('rho is 1.21; L* 54 m; 12 % outside; 8,797 segments; seed `92651`; 2026-11-29; '
                         'wrong 1.35; https://x.org/1.99\n')
    r = subprocess.run([sys.executable, VN, rep, out], capture_output=True, text=True)
    assert r.returncode == 1 and '1.35' in r.stdout and '1.21 ' not in r.stdout.split('unmatched')[1], r.stdout
    assert '1 unmatched' in r.stdout, r.stdout
    r = subprocess.run([sys.executable, VN, rep, out, '--allow', '1.35'], capture_output=True, text=True)
    assert r.returncode == 0, r.stdout
    lf = os.path.join(d, 'L.jsonl')
    subprocess.run([sys.executable, LS, 'add', lf, '--category', 'claims', '--severity', '1', '--lesson', 'old',
                    '--mitigation', 'm', '--date', '2026-09-01'], check=True, capture_output=True)
    subprocess.run([sys.executable, LS, 'add', lf, '--category', 'claims', '--severity', '0.4', '--lesson', 'new',
                    '--mitigation', 'm', '--date', '2026-11-28'], check=True, capture_output=True)
    r = subprocess.run([sys.executable, LS, 'top', lf, '--today', '2026-11-29'], capture_output=True, text=True)
    first = r.stdout.splitlines()[0]
    assert ' new ' in first + ' ', 'a recent mild lesson outranks a 3-month-old severe one at T 30 d: ' + r.stdout
    r = subprocess.run([sys.executable, LS, 'top', lf, '--today', '2026-11-29', '--half-life', '1000'],
                       capture_output=True, text=True)
    assert ' old ' in r.stdout.splitlines()[0] + ' ', r.stdout
bib = '@article{a1,\n  author = {Lindemann, Lars and Cleaveland, Matthew},\n  title = {Safe Planning in Dynamic Environments Using Conformal Prediction},\n  year = {2023},\n  doi = {10.1109/LRA.2023.3292071}\n}\n'
e = VC.parse_bib(bib)[0]
assert e['key'] == 'a1' and e['year'] == '2023' and e['doi'] == '10.1109/LRA.2023.3292071', e
rec = {'title': 'Safe Planning in Dynamic Environments Using Conformal Prediction', 'year': 2023, 'first': 'Lindemann'}
assert VC.grade(e, rec)[0] == 'VERIFIED'
assert VC.grade(e, dict(rec, year=2021))[0] == 'SUSPICIOUS'
assert VC.grade(e, None)[0] == 'NOT_FOUND'
e2 = VC.parse_bib('@article{s,\n  author = {S{\\"a}rkk{\\"a}, Simo},\n  title = {X},\n  year = {2013}\n}\n')[0]
assert VC.grade(e2, {'title': 'X', 'year': 2013, 'first': 'Särkkä'})[0] == 'VERIFIED', 'LaTeX accents normalised'
print('research-kit test PASS')
