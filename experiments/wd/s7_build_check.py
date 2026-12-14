"""Checks D-1 .. D-6 and B1 of the S7 / S8 build (analysis/staged/env/S7_data_criteria.md section 8), pre-registered, evaluated after the
S7 build and again after the S8 build. Prints PASS / FAIL per check and a verdict; for S8 every line goes through the strict print gate
(integers and words only). A FAIL is reported and stops; no threshold, cap or window is changed after a count.
Usage: python3 -I s7_build_check.py <s7|s8> <out dir> <bank dir> --constants <json from export_fly_constants.m>
         [--other <out dir of the other set>] [--log <file with the build's stdout + stderr>] [--data-dir DIR] [--dev FILE]
Exit code 0 only if the verdict is PASS.
  D-1 rule constants = the MATLAB parameter files (JSON), and the WQC constants unchanged
  D-2 every drawn segment: bank ok = 1, qc_ok = 1, fly_ok = 1 (and rule H holds on the stored series), split as the set requires, not a dev segment;
      table u_mean_20m / sigma_u / class equal the recomputation on the stored series
  D-3 C-REBUILD (dev rows of the bank equal data/s3_segments.csv) and C-DISJOINT (S7 days calibration/dev, S8 days test, no common day)
  D-4 class counts 200 / 200 / 200 (below: STOP, the user decides), >= 40 distinct days per set, >= 25 for the strong class (200 / CAP)
  D-5 (S8 only) B1 build log passes the print gate; B2 no test file in git history; B3 the day-guard test passes; B4-B7 are procedural: listed, not checked
  D-6 each file < 100 MB, the three tables have their expected headers and row counts, the wind files have the rows of the tables
"""
import csv
import json
import math
import os
import subprocess
import sys

import numpy as np
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s7_build as B  # noqa: E402
import s7_dayplan as P  # noqa: E402
import wind_fly as F  # noqa: E402
import wind_qc as Q  # noqa: E402
from blind_say import Say, line_ok  # noqa: E402

MIN_DAYS_SET = 40                  # CHECK: S7_data_criteria.md D-4
MIN_DAYS_STRONG = 25               # CHECK: S7_data_criteria.md D-4, 200 / CAP 8
MAX_BYTES = 100*10**6              # CHECK: GitHub hard limit per file, 100 MB
WQC_EXPECTED = {'STUCK_N': 20, 'WIN_S': 300.0, 'K_SIG': (3.5, 3.5, 5.0), 'MAX_RUN': 3, 'N_PASS': 20, 'REJECT_FRAC': 0.01}   # WQC_criteria.md, frozen
HEAD = {'segments': B.COLS, 'qc': ['seed', 'qc_stuck', 'qc_spike', 'qc_ok'], 'fly': ['seed', 'mean_horizontal_wind', 'peak_thrust_N', 'fly_ok']}
HEIGHT = {'wfip2': 21.0, 'asit': 21.0, 'motus': 20.0}      # [m] SOURCE: sensor heights of wd_segments (WFIP2 z21 21 m, ASIT 21 m, MoTUS 20 m); read from the bank when it is given


def table(out, which, name):
    with open(os.path.join(out, '%s_%s.csv' % (which, name)), newline='') as f:
        return list(csv.reader(f))


def close(a, b, rel=1e-9):
    return abs(a - b) <= rel*max(1.0, abs(a), abs(b))


def d1(which, out, constants):
    c = json.load(open(constants))
    bad = 0
    for k in ('g', 'm', 'D2', 'T_rotor', 'n_rotor', 'tilt_max', 'K_R'):
        mine = F.constants()[k]
        bad += not close(float(c[k]), float(mine))
    v45 = math.sqrt(c['m']*c['g']*math.tan(c['tilt_max'])/c['D2'])
    bad += not close(v45, F.V45) + (not close(c['n_rotor']*c['T_rotor'], F.T_MAX)) + (not close(3.0/c['K_R'], F.WIN_S))
    for k, v in WQC_EXPECTED.items():
        got = getattr(Q, k)
        bad += (tuple(got) != v) if isinstance(v, tuple) else (got != v)
    meta = json.load(open(os.path.join(out, '%s_meta.json' % which)))
    bad += meta['rule_H'] != json.loads(json.dumps(F.constants()))
    return bad == 0, 'constants differing %d' % bad


def d2(which, out, bank, dev_file):
    seg = table(out, which, 'segments')[1:]
    qc, fly = table(out, which, 'qc')[1:], table(out, which, 'fly')[1:]
    brow = {(r['source'], r['day'], int(r['seg'])): r for r in csv.DictReader(open(os.path.join(bank, 'segments.csv'), newline=''))}
    dev = B.dev_keys(dev_file) if which == 's7' else {}
    arrs = {c: scipy.io.loadmat(os.path.join(out, '%s_wind_%s.mat' % (which, c)))['segs_cms'] for c in P.CLASSES}
    bad, idx = 0, {c: 0 for c in P.CLASSES}
    for r, q, f in zip(seg, qc, fly):
        r = dict(zip(B.COLS, r))
        key = (r['source'], r['day'], int(r['seg']))
        b = brow.get(key)
        ok = b is not None and b['ok'] == '1' and int(q[3]) == 1 and int(f[3]) == 1 and q[0] == r['seed'] == f[0]
        ok = ok and key not in dev and ((r['split'] == 'calibration/dev') if which == 's7' else r['split'].startswith('test'))
        if ok:
            w = arrs[r['class']][idx[r['class']]].astype(float)/100.0
            u20, su, c = B.stats(w, float(b['height_m']))
            fr = F.fly_check(w, B.FS)
            ok = fr['fly_ok'] and c == r['class'] and abs(u20 - float(r['u_mean_20m'])) < 6e-5 and abs(su - float(r['sigma_u'])) < 6e-5 \
                and abs(fr['mean_horizontal_wind'] - float(f[1])) < 6e-5
        idx[r['class']] += 1
        bad += not ok
    return bad == 0, 'segments checked %d bad %d' % (len(seg), bad)


def d3(which, out, bank, dev_file, other, data_dir):
    n_dev = bad = 0
    if which == 's7':
        dev = B.dev_keys(dev_file)
        for r in csv.DictReader(open(os.path.join(bank, 'segments.csv'), newline='')):
            d = dev.get((r['source'], r['day'], int(r['seg'])))
            if d is not None and r['split'] == 'calibration/dev':
                n_dev += 1
                bad += int(r['start_sample']) != int(d['start_sample']) or round(float(r['u_mean_20m']), 4) != round(float(d['u_mean_20m']), 4)
    seg = table(out, which, 'segments')[1:]
    days = {(P.day_guard.list_key(r[B.COLS.index('source')]), r[B.COLS.index('day')]) for r in seg}
    wrong = 0
    for s, d in days:                                              # sides from the public day lists
        sp = P.day_guard.split_table(s, data_dir)[d]
        wrong += not (sp == 'calibration/dev' if which == 's7' else sp.startswith('test'))
    common = 0
    if other:
        o = {(P.day_guard.list_key(r[B.COLS.index('source')]), r[B.COLS.index('day')]) for r in table(other, 's8' if which == 's7' else 's7', 'segments')[1:]}
        common = len(days & o)
    return bad == 0 and wrong == 0 and common == 0, 'rebuild rows checked %d mismatched %d days on the wrong side %d common days %d other table %d' % (
        n_dev, bad, wrong, common, int(bool(other)))


def d4(which, out):
    seg = [dict(zip(B.COLS, r)) for r in table(out, which, 'segments')[1:]]
    n = {c: sum(r['class'] == c for r in seg) for c in P.CLASSES}
    days = {(r['source'], r['day']) for r in seg}
    strong = {(r['source'], r['day']) for r in seg if r['class'] == 'strong'}
    ok = all(v == P.N_CLASS for v in n.values()) and len(days) >= MIN_DAYS_SET and len(strong) >= MIN_DAYS_STRONG
    short = any(v < P.N_CLASS for v in n.values())
    cells = ' '.join('%s_%s=%d' % (c[:3], s, sum(r['class'] == c and P.day_guard.list_key(r['source']) == s for r in seg)) for c in P.CLASSES for s in P.SOURCES)
    return ok, '%slight %d moderate %d strong %d days %d strong days %d %s' % ('STOP the user decides: ' if short else '', n['light'], n['moderate'],
                                                                              n['strong'], len(days), len(strong), cells)


def d5(which, log, repo):
    res = {}
    if log is None or not os.path.exists(log):
        res['B1'] = (False, 'no build log given')
    else:
        lines = open(log).read().splitlines()
        bad = sum(not line_ok(x) for x in lines)
        res['B1'] = (bad == 0 and len(lines) > 0, 'log lines %d refused %d' % (len(lines), bad))
    try:
        g = subprocess.run(['git', '-C', repo, 'log', '--all', '--oneline', '--', 'data/s8*', 'data/*test*'], capture_output=True, text=True, timeout=120)
        res['B2'] = (g.returncode == 0 and g.stdout.strip() == '', 'commits touching s8 or test data files %d' % len([x for x in g.stdout.splitlines() if x]))
    except (OSError, subprocess.SubprocessError):
        res['B2'] = (False, 'git not run')
    t = subprocess.run([sys.executable, '-I', os.path.join(HERE, 'test_day_guard.py')], capture_output=True, text=True, timeout=600)
    res['B3'] = (t.returncode == 0, 'day guard test exit %d' % t.returncode)
    return res


def d6(which, out):
    bad = 0
    names = ['%s_wind_%s.mat' % (which, c) for c in P.CLASSES] + ['%s_%s.csv' % (which, n) for n in HEAD] + ['%s_meta.json' % which]
    over = sum(os.path.getsize(os.path.join(out, x)) >= MAX_BYTES for x in names)
    rows = {}
    for n, h in HEAD.items():
        t = table(out, which, n)
        bad += t[0] != h
        rows[n] = len(t) - 1
    bad += len(set(rows.values())) != 1
    per = {c: sum(1 for r in table(out, which, 'segments')[1:] if r[B.COLS.index('class')] == c) for c in P.CLASSES}
    for c in P.CLASSES:
        bad += scipy.io.loadmat(os.path.join(out, '%s_wind_%s.mat' % (which, c)))['segs_cms'].shape[0] != per[c]
    return bad == 0 and over == 0, 'files over the limit %d header or row count mismatches %d' % (over, bad)


def main(argv):
    which = argv[0]
    opt = {'--constants': None, '--other': None, '--log': None, '--data-dir': None, '--dev': None}
    pos, i = [], 1
    while i < len(argv):
        if argv[i] in opt:
            opt[argv[i]] = argv[i + 1]
            i += 1
        else:
            pos.append(argv[i])
        i += 1
    out, bank = pos[0], pos[1]
    say = Say(strict=(which == 's8'))
    dev = opt['--dev'] or B.DEV_FILE
    repo = os.path.join(HERE, '..', '..')
    results = [('D-1', *d1(which, out, opt['--constants'])), ('D-2', *d2(which, out, bank, dev)),
               ('D-3', *d3(which, out, bank, dev, opt['--other'], opt['--data-dir'])), ('D-4', *d4(which, out))]
    if which == 's8':
        for k, (ok, msg) in d5(which, opt['--log'], repo).items():
            results.append(('D-5 ' + k, ok, msg))
    results.append(('D-6', *d6(which, out)))
    for name, ok, msg in results:
        say(name, 'PASS' if ok else 'FAIL', msg)
    if which == 's8':
        say('D-5 B4 B5 B6 B7 MANUAL procedural: confirmed by the director and not checked here')
    allok = all(ok for _, ok, _ in results)
    say('verdict', which, 'PASS' if allok else 'FAIL')
    return 0 if allok else 1


if __name__ == '__main__':
    if len(sys.argv) < 3 or sys.argv[1] not in P.SEEDS:
        raise SystemExit('usage: s7_build_check.py <s7|s8> <out dir> <bank dir> --constants <json> [--other D] [--log F] [--data-dir D] [--dev F]')
    sys.exit(main(sys.argv[1:]))
