"""Stage P1 wind-day classification and split (rules R1-R4, analysis/staged/P1_rules.md).
Input: per-day CSV files in the MoTUS format of wpn_motus_convert.py (n, e, valid at 20 Hz).
Usage: python3 wind_classify.py <source name> <sensor height m> <out json> <csv> [<csv> ...]
Prints one row per day and writes the per-day statistics, class and split to <out json>.
"""
import json
import os
import re
import sys

import numpy as np

FS = 20.0            # sample rate of the converted files [Hz]
SEG = int(600*FS)    # 10-minute segment [samples]
VALID_MIN = 0.9      # R3: fraction of valid samples per segment
SEG_MIN = 72         # R3: valid segments for a classified day (12 h)
ALPHA = 0.2          # R2: IEC 61400-1 normal wind profile exponent
Z_FLY = 20.0         # flight altitude [m]
Z_REF = 10.0         # Beaufort reference height [m]
BFT = (5.5, 10.8)    # R1: light / moderate / strong edges at 10 m [m/s]
NAMES = ('light', 'moderate', 'strong')
MOTUS_TEST = ('2018-11-01', '2018-11-08', '2018-11-28', '2018-12-03', '2018-12-06', '2018-12-27')
MOTUS_CAL = ('2018-11-15', '2018-11-25', '2018-12-20')


def cls(u20, alpha):
    edges = [b*(Z_FLY/Z_REF)**alpha for b in BFT]
    return NAMES[int(np.searchsorted(edges, u20, side='right'))]


def day_stats(path, z, alpha):
    a = np.loadtxt(path, delimiter=',')
    n = a.shape[0]//SEG
    a = a[:n*SEG].reshape(n, SEG, 3)
    ok = a[:, :, 2].mean(axis=1) >= VALID_MIN
    spd = np.hypot(a[:, :, 0], a[:, :, 1])
    m = spd.mean(axis=1)[ok]*(Z_FLY/z)**alpha
    s = spd.std(axis=1)[ok]*(Z_FLY/z)**alpha
    return m, s


def main(src, z, out, files):
    days = []
    for f in sorted(files):
        day = re.search(r'\d{4}-\d{2}-\d{2}', os.path.basename(f)).group(0)
        m, s = day_stats(f, z, ALPHA)
        m0, _ = day_stats(f, z, 0.0)
        d = {'day': day, 'n_seg': int(m.size)}
        if m.size:
            d.update(med_mean=float(np.median(m)), med_std=float(np.median(s)),
                     p90_mean=float(np.percentile(m, 90)), max_mean=float(m.max()),
                     frac={k: float(np.mean([cls(x, ALPHA) == k for x in m])) for k in NAMES},
                     cls_alpha0=cls(float(np.median(m0)), 0.0))
        d['cls'] = cls(d['med_mean'], ALPHA) if m.size >= SEG_MIN else 'short'
        days.append(d)
    # R4 split
    for k in NAMES:
        ds = [d for d in days if d['cls'] == k]
        frozen = src == 'MoTUS' and any(d['day'] in MOTUS_TEST for d in ds)
        ds.sort(key=lambda d: (d['med_mean'], d['day']))
        for r, d in enumerate(ds):
            if src == 'MoTUS' and d['day'] in MOTUS_TEST:
                d['split'] = 'test (frozen 069bf6c)'
            elif src == 'MoTUS' and d['day'] in MOTUS_CAL:
                d['split'] = 'calibration (frozen v1)'
            elif frozen:
                d['split'] = 'calibration/dev'
            else:
                d['split'] = 'calibration/dev' if r % 2 == 0 else 'test'
    for d in days:
        d.setdefault('split', 'unused (short)')
        if 'med_mean' in d:
            print('%s %-8s n=%3d med %.2f std %.2f p90 %.2f max %.2f light %.2f mod %.2f str %.2f a0 %-8s %s' % (
                d['day'], d['cls'], d['n_seg'], d['med_mean'], d['med_std'], d['p90_mean'], d['max_mean'],
                d['frac']['light'], d['frac']['moderate'], d['frac']['strong'], d['cls_alpha0'], d['split']))
        else:
            print('%s short n=0' % d['day'])
    json.dump({'source': src, 'z': z, 'alpha': ALPHA, 'days': days}, open(out, 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1], float(sys.argv[2]), sys.argv[3], sys.argv[4:])
