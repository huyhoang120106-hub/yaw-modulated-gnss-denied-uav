"""PLAN_v5 S3 (analysis/staged/env/S3_criteria.md): draw the 150 dev segments (50 per class) and export them.

From <bank>/segments.csv: quality-passed segments of calibration/dev days. Per class, the 50 are spread over the
sources as evenly as the class allows (round robin over the sources in a seeded random order), drawn at random
(SEED). Each gets one dev seed of block J (92651-92800) and a vibration group rotated within its class.
Writes data/s3_segments.csv and data/s3_wind.mat (segs_cms rows x 3 x samples, int16 cm/s; fs).
Usage: python3 s3_select.py <bank dir> <out dir (repo data/)>
"""
import csv
import os
import sys

import numpy as np
import scipy.io

SEED = 20261129          # CHECK: S3_criteria.md
N_CLASS = 50             # CHECK
CLASSES = ('light', 'moderate', 'strong')
VIB = ('vrlo', 'vrmid', 'vrhi')
SEED0 = 92651            # CHECK: dev block J


def main(bank, out):
    rows = [r for r in csv.DictReader(open(os.path.join(bank, 'segments.csv')))
            if r['ok'] == '1' and r['split'].startswith('calibration')]
    rng = np.random.default_rng(SEED)
    pick = []
    for c in CLASSES:
        by = {}
        for r in rows:
            if r['class'] == c:
                by.setdefault(r['source'], []).append(r)
        srcs = sorted(by)
        for s in srcs:
            rng.shuffle(by[s])
        order = list(rng.permutation(srcs))
        got = []
        i = 0
        while len(got) < N_CLASS and any(by[s] for s in order):
            s = order[i % len(order)]
            if by[s]:
                got.append(by[s].pop())
            i += 1
        print('%s: %d segments (%s)' % (c, len(got), ', '.join('%s %d' % (s, sum(g['source'] == s for g in got))
                                                            for s in srcs)))
        for j, g in enumerate(got):
            g = dict(g)
            g['vib'] = VIB[j % 3]
            pick.append(g)
    segs = []
    cache = {}
    for k, g in enumerate(pick):
        key = (g['source'], g['day'])
        if key not in cache:
            cache = {key: scipy.io.loadmat(os.path.join(bank, '%s_%s.mat' % key))['segs_cms']}
        segs.append(cache[key][int(g['seg'])])
        g['row'] = k + 1                      # MATLAB row in s3_wind.mat
        g['seed'] = SEED0 + k
    scipy.io.savemat(os.path.join(out, 's3_wind.mat'), {'segs_cms': np.stack(segs), 'fs': 20.0,
                     'components': 'north east down (toward)'}, do_compression=True)
    keys = ['seed', 'row', 'class', 'vib', 'source', 'day', 'seg', 'start_sample', 'u_mean_20m', 'sigma_u', 'split']
    with open(os.path.join(out, 's3_segments.csv'), 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(keys)
        for g in pick:
            w.writerow([g[k] for k in keys])
    print('wrote %d segments' % len(pick))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
