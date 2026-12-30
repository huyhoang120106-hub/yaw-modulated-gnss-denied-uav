"""S7 / S8 build (analysis/staged/env/S7_data_criteria.md steps 4-7): bank of cut segments -> the 600 selected segments and their tables.

Usage: python3 -I s7_build.py <s7|s8> <bank dir> <out dir> [--data-dir DIR] [--dev FILE]
  bank dir: segments.csv + <source>_<day>.mat written by wd_segments.py (steps 1-3). S7 reads only 'calibration/dev' rows (a test row stops
  the build, B2); S8 reads only 'test' rows. Per segment of the bank that passed the quality filter and is not one of the 150 dev segments:
  WQC (wind_qc.qc_segment, constants unchanged) -> cleaned series stored as int16 cm/s -> u_mean_20m, sigma_u and class recomputed on it ->
  rule H (wind_fly.fly_check) -> pool. Draw per class (section 3.4): the cell quotas of s7_dayplan.cell_targets, round robin over the
  sources in a seeded random order, at most CAP per (source, day); a shortfall goes to the other sources, then the cap rises to CAP_RAISED,
  then all passing segments are taken (3.3 order). Seeds SEED+1.. class-major (light, moderate, strong), vibration group rotated j mod 3.
  S7 only: C-REBUILD (a rebuilt dev segment must equal its row of data/s3_segments.csv, else the build stops).
Files in <out dir> (set = s7 or s8): <set>_wind_{light,moderate,strong}.mat (segs_cms n x 3 x 32000 int16, fs, components),
  <set>_segments.csv (11 columns of s3_segments.csv), <set>_qc.csv, <set>_fly.csv, <set>_meta.json (rule inputs, integer counts).
Printing: every line goes through blind_say.Say; for S8 the gate is strict (integers and words only, B1) and a failure prints the exception
name only, never its message. Nothing here prints a wind value.
"""
import csv
import json
import os
import sys
import warnings

import numpy as np
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', 'p1'))
import day_guard  # noqa: E402
import s7_dayplan as P  # noqa: E402
import wind_fly as F  # noqa: E402
import wind_qc as Q  # noqa: E402
import wd_segments as W  # noqa: E402
from blind_say import Say  # noqa: E402
from wind_classify import ALPHA, Z_FLY, cls  # noqa: E402

FS = W.FS                                   # [Hz] SOURCE: wd_segments.FS
N_SAMPLES = int(W.SEG_S*W.FS)               # [samples] SOURCE: wd_segments, one segment
VIB = ('vrlo', 'vrmid', 'vrhi')             # SOURCE: s3_select.py (vibration groups, rotated j mod 3 inside a class)
COLS = ['seed', 'row', 'class', 'vib', 'source', 'day', 'seg', 'start_sample', 'u_mean_20m', 'sigma_u', 'split']   # 11 columns of s3_segments.csv
DEV_FILE = P.DEV_FILE


def stats(w, z):
    """u_mean_20m, sigma_u of a 3 x n series (the rule of wd_segments.cut), and its class."""
    spd = np.hypot(w[0], w[1])
    um = float(spd.mean())
    u20 = um*(Z_FLY/z)**ALPHA
    return u20, float(spd.std()), cls(u20, ALPHA)


def read_bank(bank, which):
    rows = list(csv.DictReader(open(os.path.join(bank, 'segments.csv'), newline='')))
    for r in rows:
        sp = r['split']
        if which == 's7' and sp.startswith('test'):
            raise PermissionError('test row in an S7 bank')      # B2: the S7 build refuses a test day
        if which == 's8' and not sp.startswith('test'):
            raise PermissionError('non-test row in an S8 bank')  # the two kinds never mix
    return rows


def dev_keys(path):
    out = {}
    with open(path, newline='') as f:
        for r in csv.DictReader(f):
            out[(r['source'], r['day'], int(r['seg']))] = r
    return out


def build_pool(bank, which, dev, say):
    """Steps 3-5 on the bank: {key: entry} of passing segments and the integer counts."""
    rows = read_bank(bank, which)
    n = {'days': len({(r['source'], r['day']) for r in rows}), 'cut': len(rows), 'quality': 0, 'dev_excluded': 0, 'wqc': 0, 'h': 0,
         'rebuild_checked': 0}
    elig = 'calibration/dev' if which == 's7' else 'test'
    by_day = {}
    for r in rows:
        by_day.setdefault((r['source'], r['day']), []).append(r)
    pool = []
    for (src, day), rs in sorted(by_day.items()):
        segs = None
        for r in sorted(rs, key=lambda x: int(x['seg'])):
            if which == 's7' and r['split'] != elig:
                continue                                           # frozen MoTUS days: excluded (3.1)
            key = (r['source'], r['day'], int(r['seg']))
            if key in dev:                                         # C-REBUILD: tiling and converter unchanged
                d = dev[key]
                if int(r['start_sample']) != int(d['start_sample']) or round(float(r['u_mean_20m']), 4) != round(float(d['u_mean_20m']), 4):
                    raise RuntimeError('C-REBUILD mismatch')
                n['rebuild_checked'] += 1
                n['dev_excluded'] += 1
                continue
            if r['ok'] != '1':
                continue
            n['quality'] += 1
            if segs is None:
                segs = scipy.io.loadmat(os.path.join(bank, '%s_%s.mat' % (src, day)))['segs_cms']
            w, info = Q.qc_segment(segs[int(r['seg'])].astype(float)/100.0, FS)
            if not info['ok']:
                continue
            n['wqc'] += 1
            cm = np.round(w*100).astype(np.int16)
            w = cm.astype(float)/100.0                             # what the file holds is what is tested and classified
            fly = F.fly_check(w, FS)
            if not fly['fly_ok']:
                continue
            n['h'] += 1
            u20, su, c = stats(w, float(r['height_m']))
            pool.append({'source': src, 'src_key': day_guard.list_key(src), 'day': day, 'seg': int(r['seg']), 'start_sample': int(r['start_sample']),
                         'split': r['split'], 'class': c, 'u_mean_20m': u20, 'sigma_u': su, 'qc': info, 'fly': fly, 'data': cm})
    return pool, n


def draw(pool_c, quota, cap, n_total, seed):
    """One class: picks in drawn order. Round robin over the sources in a seeded random order, each source's pool shuffled; a segment is
    skipped when its (source, day) already has cap picks. Phase 1 stops a source at its quota; phase 2 (the shortfall goes to the
    other sources) ignores the quotas, still with the cap, over the segments not yet picked."""
    rng = np.random.default_rng(seed)
    srcs = sorted({e['src_key'] for e in pool_c})
    shuffled = {}
    for s in srcs:
        mine = [e for e in pool_c if e['src_key'] == s]
        shuffled[s] = [mine[i] for i in rng.permutation(len(mine))]
    order = [srcs[i] for i in rng.permutation(len(srcs))]
    cnt, per_day, picked, picks = {s: 0 for s in srcs}, {}, set(), []
    for use_quota in (True, False):
        left = {s: [e for e in shuffled[s] if id(e) not in picked] for s in srcs}
        progress = True
        while progress and len(picks) < n_total:
            progress = False
            for s in order:
                if len(picks) >= n_total or (use_quota and cnt[s] >= quota.get(s, 0)):
                    continue
                while left[s]:
                    e = left[s].pop(0)
                    k = (e['source'], e['day'])
                    if per_day.get(k, 0) < cap:
                        per_day[k] = per_day.get(k, 0) + 1
                        cnt[s] += 1
                        picked.add(id(e))
                        picks.append(e)
                        progress = True
                        break
    return picks


def select_class(pool_c, quota, n_total, seed):
    """3.3 order: cap CAP; if short, cap CAP_RAISED; if still short, all passing segments. Returns picks and the stage (0, 1, 2)."""
    picks = draw(pool_c, quota, P.CAP, n_total, seed)
    if len(picks) >= n_total:
        return picks, 0
    picks = draw(pool_c, quota, P.CAP_RAISED, n_total, seed)
    if len(picks) >= n_total:
        return picks, 1
    taken = {id(e) for e in picks}
    rest = [e for e in sorted(pool_c, key=lambda e: (e['source'], e['day'], e['seg'])) if id(e) not in taken]
    return picks + rest, 2


def write_set(out, which, picks_by_class, meta):
    os.makedirs(out, exist_ok=True)
    seed0 = P.SEEDS[which]
    segs_rows, qc_rows, fly_rows = [], [], []
    k = 0
    for c in P.CLASSES:
        picks = picks_by_class[c]
        arr = np.stack([e['data'] for e in picks]) if picks else np.zeros((0, 3, N_SAMPLES), np.int16)
        scipy.io.savemat(os.path.join(out, '%s_wind_%s.mat' % (which, c)),
                         {'segs_cms': arr, 'fs': FS, 'components': 'north east down (toward)'}, do_compression=True)
        for j, e in enumerate(picks):
            k += 1
            sd = seed0 + k
            segs_rows.append([sd, k, c, VIB[j % 3], e['source'], e['day'], e['seg'], e['start_sample'],
                              '%.4f' % e['u_mean_20m'], '%.4f' % e['sigma_u'], e['split']])
            qc_rows.append([sd, '%.6f' % e['qc']['stuck'], '%.6f' % e['qc']['spike'], int(e['qc']['ok'])])
            fly_rows.append([sd, '%.4f' % e['fly']['mean_horizontal_wind'], '%.4f' % e['fly']['peak_thrust_N'], int(e['fly']['fly_ok'])])
    for name, head, rows in (('segments', COLS, segs_rows), ('qc', ['seed', 'qc_stuck', 'qc_spike', 'qc_ok'], qc_rows),
                             ('fly', ['seed', 'mean_horizontal_wind', 'peak_thrust_N', 'fly_ok'], fly_rows)):
        with open(os.path.join(out, '%s_%s.csv' % (which, name)), 'w', newline='') as f:
            w = csv.writer(f)
            w.writerow(head)
            w.writerows(rows)
    with open(os.path.join(out, '%s_meta.json' % which), 'w') as f:
        json.dump(meta, f, indent=1)


def run(which, bank, out, data_dir=None, dev_file=None, say=None):
    say = say or Say(strict=(which == 's8'))
    dev = dev_keys(dev_file or DEV_FILE) if which == 's7' else {}
    pool, n = build_pool(bank, which, dev, say)
    targets = P.cell_targets(data_dir)
    say('build', which, 'days in bank', n['days'], 'segments cut', n['cut'], 'pass quality', n['quality'], 'pass WQC', n['wqc'],
        'pass H', n['h'], 'dev excluded', n['dev_excluded'])
    picks_by_class, stages = {}, {}
    for ci, c in enumerate(P.CLASSES):
        pc = sorted([e for e in pool if e['class'] == c], key=lambda e: (e['source'], e['day'], e['seg']))
        picks, stage = select_class(pc, targets[c], P.N_CLASS, P.SEEDS[which] + 1 + ci)
        picks_by_class[c], stages[c] = picks, stage
        say('class', c, 'pool', len(pc), 'drawn', len(picks), 'shortfall', max(0, P.N_CLASS - len(picks)), 'stage', stage,
            'days used', len({(e['source'], e['day']) for e in picks}))
        for s in P.SOURCES:
            ps = [e for e in pc if e['src_key'] == s]
            gs = [e for e in picks if e['src_key'] == s]
            say('cell', c, s, 'pool', len(ps), 'target', targets[c][s], 'drawn', len(gs), 'days used', len({(e['source'], e['day']) for e in gs}))
    meta = {'set': which, 'seed0': P.SEEDS[which], 'n_class': P.N_CLASS, 'cap': P.CAP, 'cap_raised': P.CAP_RAISED,
            'rule_H': F.constants(), 'wqc': {'STUCK_N': Q.STUCK_N, 'WIN_S': Q.WIN_S, 'K_SIG': list(Q.K_SIG), 'MAX_RUN': Q.MAX_RUN,
                                              'N_PASS': Q.N_PASS, 'REJECT_FRAC': Q.REJECT_FRAC},
            'targets': targets, 'counts': n, 'stage': stages, 'drawn': {c: len(v) for c, v in picks_by_class.items()}}
    write_set(out, which, picks_by_class, meta)
    say('files written', 7)
    return n, picks_by_class, stages


def main(argv):
    which = argv[0]
    if which not in P.SEEDS:
        raise SystemExit('usage: s7_build.py <s7|s8> <bank dir> <out dir> [--data-dir DIR] [--dev FILE]')
    opt = {'--data-dir': None, '--dev': None}
    pos = []
    i = 1
    while i < len(argv):
        if argv[i] in opt:
            opt[argv[i]] = argv[i + 1]
            i += 1
        else:
            pos.append(argv[i])
        i += 1
    if which == 's8':
        warnings.simplefilter('ignore')
        try:
            run(which, pos[0], pos[1], opt['--data-dir'], opt['--dev'])
        except BaseException as e:                                  # the message could hold a value: the name only, on stderr
            Say(strict=True, stream=sys.stderr)('build failed', type(e).__name__)
            sys.exit(2)
    else:
        run(which, pos[0], pos[1], opt['--data-dir'], opt['--dev'])


if __name__ == '__main__':
    main(sys.argv[1:])
