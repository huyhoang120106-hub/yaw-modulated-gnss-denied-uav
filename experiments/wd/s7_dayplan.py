"""S7 / S8 day plan (S7_data_criteria.md step 0, section 3.4): which days to fetch, from the day lists only. No wind is opened.

Targets: 200 per class (N_CLASS), split over the sources by water-filling: equal shares, each source capped by what the TEST side
of its day list can give at CAP per (source, day) (so S7 mirrors S8; GIẢ THUYẾT supply = min(CAP, k frac_class) per day,
k = floor(day seconds / 1600), MoTUS k = 54), the remainder to the others. Fetch list: per source and class the eligible days in a seeded
random order until the summed estimated yield reaches MARGIN x the cell target; the union over classes. For S7 the estimated yield of a
day excludes the dev segments of the 150 (data/s3_segments.csv). Eligible: S7 = split 'calibration/dev' (not the 3 frozen MoTUS days),
S8 = split starts with 'test'.
Usage: python3 -I s7_dayplan.py <s7|s8> <out dir>   -> <out dir>/days_<source>.txt (wd_segments.py --days / motus_fetch.py --days)
       and <out dir>/dayplan_<set>.json. Prints integers only (blind print gate).
"""
import collections
import csv
import json
import math
import os
import sys
import zlib

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import day_guard  # noqa: E402
from blind_say import Say  # noqa: E402

SEEDS = {'s7': 94000, 's8': 93200}         # CHECK: S7_data_criteria.md 3.4 (seeds 94001-94600 / 93201-93800 are SEED + 1 ...)
N_CLASS = 200                              # CHECK: PLAN_v5 section 6, 200 per class
CAP = 8                                    # CHECK: D2 = option A, at most 8 segments per (source, day)
CAP_RAISED = 12                            # CHECK: S7_data_criteria.md 3.3 order (2), only if a class falls short
MARGIN = 1.5                               # CHECK: S7_data_criteria.md 3.4, fetch until the estimate reaches 1.5 x the target
CLASSES = ('light', 'moderate', 'strong')
SOURCES = ('wfip2', 'asit', 'motus')       # fixed order (tie-breaks)
SEG_S = 1600                               # [s] SOURCE: wd_segments.SEG_S, one segment
DAY_SEC = {'wfip2': 900, 'asit': 1200}     # [s] one record of the day list: 15 min (n_15min) / 20 min (n_20min)
N_COL = {'wfip2': 'n_15min', 'asit': 'n_20min'}
MOTUS_K = 54                               # [segments] floor(86400 s / 1600 s), S7_inventory.py
DEV_FILE = os.path.join(day_guard.DATA, 's3_segments.csv')


def side_ok(split, which):
    return split == 'calibration/dev' if which == 's7' else split.startswith('test')


def day_estimates(source, which, data_dir=None, dev=None):
    """{yyyymmdd: {class: estimated segments}} of the eligible days of one source (day list only; dev excluded for S7)."""
    path = os.path.join(data_dir or day_guard.DATA, day_guard.LISTS[source])
    out = {}
    with open(path, newline='') as f:
        for r in csv.DictReader(f):
            if not side_ok(r['split'], which):
                continue
            d = day_guard.norm_day(r['day'])
            k = MOTUS_K if source == 'motus' else (int(r[N_COL[source]])*DAY_SEC[source])//SEG_S
            out[d] = {c: k*float(r['frac_' + c]) for c in CLASSES}
            if which == 's7' and dev:
                for c in CLASSES:
                    out[d][c] = max(0.0, out[d][c] - dev.get((source, d, c), 0))
    return out


def dev_counts(path=DEV_FILE):
    """{(source key, yyyymmdd, class): number of dev segments} from data/s3_segments.csv."""
    n = collections.Counter()
    with open(path, newline='') as f:
        for r in csv.DictReader(f):
            n[(day_guard.list_key(r['source']), day_guard.norm_day(r['day']), r['class'])] += 1
    return n


def capacity(source, cls, which='s8', data_dir=None, dev=None):
    return sum(min(CAP, e[cls]) for e in day_estimates(source, which, data_dir, dev).values())


def water_fill(caps, total):
    """Integer equal shares of total over the keys of caps (ordered), each at most its cap, remainder to the others."""
    keys = list(caps)
    got = {k: 0 for k in keys}
    left = total
    open_ = [k for k in keys if caps[k] >= 1]
    while left > 0 and open_:
        share = left//len(open_)
        if share == 0:
            for k in open_[:left]:
                got[k] += 1
            break
        spent = 0
        nxt = []
        for k in open_:
            g = min(share, int(math.floor(caps[k])) - got[k])
            got[k] += g
            spent += g
            if got[k] < int(math.floor(caps[k])):
                nxt.append(k)
        left -= spent
        open_ = nxt
    return got


def cell_targets(data_dir=None):
    """{class: {source: target}}: the same table for S7 and S8, capped by the test-side capacity."""
    return {c: water_fill({s: capacity(s, c, 's8', data_dir) for s in SOURCES}, N_CLASS) for c in CLASSES}


def plan(which, data_dir=None, dev=None):
    """{source: sorted yyyymmdd} to fetch, plus the details."""
    seed0 = SEEDS[which]
    targets = cell_targets(data_dir)
    if dev is None and which == 's7':
        dev = dev_counts()
    days, detail = {}, {}
    for s in SOURCES:
        est = day_estimates(s, which, data_dir, dev if which == 's7' else None)
        chosen = set()
        for c in CLASSES:
            t = targets[c][s]
            if t == 0:
                continue
            pool = sorted(d for d, e in est.items() if min(CAP, e[c]) > 0)
            rng = np.random.default_rng(seed0 + zlib.crc32(('%s_%s' % (s, c)).encode()) % 1000000)
            order = [pool[i] for i in rng.permutation(len(pool))]
            cum = 0.0
            for d in order:
                if cum >= MARGIN*t:
                    break
                chosen.add(d)
                cum += min(CAP, est[d][c])
            detail['%s_%s' % (s, c)] = {'target': t, 'est_yield': round(cum, 1), 'reaches_margin': bool(cum >= MARGIN*t)}
        days[s] = sorted(chosen)
    return days, targets, detail


def main(which, out):
    say = Say(strict=True)
    days, targets, detail = plan(which)
    os.makedirs(out, exist_ok=True)
    for s in SOURCES:
        with open(os.path.join(out, 'days_%s.txt' % s), 'w') as f:
            f.write('# %s day plan, source %s: %d days (s7_dayplan.py; list built from the day lists only)\n' % (which, s, len(days[s])))
            f.write(''.join(d + '\n' for d in days[s]))
    with open(os.path.join(out, 'dayplan_%s.json' % which), 'w') as f:
        json.dump({'set': which, 'seed': SEEDS[which], 'cap': CAP, 'margin': MARGIN, 'n_class': N_CLASS, 'targets': targets,
                   'days': days, 'cells': detail}, f, indent=1)
    for s in SOURCES:
        say('dayplan', which, 'source', s, 'days', len(days[s]))
    for c in CLASSES:
        say('dayplan', which, 'class', c, 'targets', ' '.join('%s=%d' % (s, targets[c][s]) for s in SOURCES))
    short = sum(not v['reaches_margin'] for v in detail.values())
    say('dayplan', which, 'cells below the margin', short)


if __name__ == '__main__':
    if sys.argv[1] not in SEEDS:
        raise SystemExit('usage: s7_dayplan.py <s7|s8> <out dir>')
    main(sys.argv[1], sys.argv[2])
