"""Synthetic fixtures for the S7 / S8 build tests (no real wind, no real day list): small day lists and a bank written through
wd_segments.cut / write, so the segment files have exactly the layout of a real bank."""
import csv
import os

import numpy as np

import wd_segments as W

N = int(W.SEG_S*W.FS)                          # samples per segment
SRC = {'wfip2': 'wfip2_z21_son21m', 'asit': 'asit', 'motus': 'motus'}
Z = {'wfip2': 21.0, 'asit': 21.0, 'motus': 20.0}
# (day, kind, side): kind = mean east wind and quirk of the synthetic day
KINDS = {'light': 3.0, 'moderate': 9.0, 'strong': 13.0, 'toostrong': 16.0, 'stuck': 3.0}


def day_lists(root, days):
    """days: {source: [(yyyymmdd, kind, split)]} -> root/<source>_days.csv with the columns the build reads."""
    os.makedirs(root, exist_ok=True)
    for s, lst in days.items():
        with open(os.path.join(root, '%s_days.csv' % s), 'w', newline='') as f:
            cols = ['day', 'class'] + ([] if s == 'motus' else ['n_15min' if s == 'wfip2' else 'n_20min']) + \
                   ['frac_light', 'frac_moderate', 'frac_strong', 'split']
            w = csv.writer(f)
            w.writerow(cols)
            for d, kind, sp in lst:
                fr = [1.0 if kind == 'light' else 0.0, 1.0 if kind == 'moderate' else 0.0, 1.0 if kind in ('strong', 'toostrong') else 0.0]
                n = [] if s == 'motus' else [96 if s == 'wfip2' else 72]
                w.writerow(['%s-%s-%s' % (d[:4], d[4:6], d[6:]), kind] + n + fr + [sp])


def make_day(kind, seed, nseg=3):
    rng = np.random.default_rng(seed)
    n = nseg*N + 4000
    w = np.vstack([rng.normal(0, 0.8, n), KINDS[kind] + rng.normal(0, 1.0, n), rng.normal(0, 0.3, n)])
    w = np.round(w*100)/100
    if kind == 'stuck':
        for k in range(0, n, 4000):                 # stuck 25.00 runs on 2.5 % of the samples: WQC rejects every segment
            w[:, k:k + 100] = 25.0
    return np.column_stack([w.T, np.ones(n)])


def make_bank(bank, days, nseg=3):
    """days as for day_lists; writes bank/segments.csv and the .mat files. Returns the rows."""
    rows = []
    for s, lst in days.items():
        for i, (d, kind, sp) in enumerate(lst):
            r, segs = W.cut(make_day(kind, 1000*len(rows) + i + 1, nseg), SRC[s], d, -120.0, Z[s], sp)
            W.write(bank, SRC[s], d, r, segs)
            rows += r
    return rows


def lists(side):
    """Same days for the day lists and the bank: side = 'cal' or 'test' (the S7 / S8 bank)."""
    sp = 'calibration/dev' if side == 'cal' else 'test'
    base = '2018' if side == 'cal' else '2019'
    out = {}
    for s in ('wfip2', 'asit', 'motus'):
        kinds = ['light', 'light', 'light', 'moderate', 'moderate', 'strong', 'strong'] if s != 'motus' else ['light', 'light', 'light']
        out[s] = [('%s%02d%02d' % (base, 1 + j, 10 + i), k, sp) for i, (j, k) in enumerate(zip(range(len(kinds)), kinds))]
    return out
