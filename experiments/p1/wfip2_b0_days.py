"""Stage P1, WFIP2: day classification and split from the b0 EddyPro outputs (rules R7, R8,
analysis/staged/P1_rules.md). Reads met.z2?.b0.<yyyymmdd>.000000.<sonic>.full_output.csv
(15-min records; copies named '... - Copy' and biomet files are ignored).
Usage: python3 wfip2_b0_days.py <dir> <sonic, e.g. son21m> <out csv>
"""
import csv
import glob
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wind_classify import NAMES, cls  # R1 classes (20 m column)

REC = 15*60*20     # records per 15-min block at 20 Hz
VALID_MIN = 0.9    # R3
SEG_MIN = 48       # R7: 12 h of 15-min blocks
BAD = -9000.0      # EddyPro missing value is -9999
VAR_MIN = 1e-4     # R8: frozen sonic, u_var + v_var below this [m^2/s^2]


def main(d, sonic, out):
    pat = os.path.join(d, 'met.z2?.b0.*.000000.%s.full_output.csv' % sonic)
    files = sorted(f for f in glob.glob(pat) if 'Copy' not in f)
    days = []
    for f in files:
        r = list(csv.reader(open(f)))
        h, rec = r[1], r[3:]
        i, u = h.index('wind_speed'), h.index('used_records')
        ws = np.array([float(x[i]) for x in rec])
        used = np.array([float(x[u]) for x in rec])
        var = np.array([float(x[h.index('u_var')]) + float(x[h.index('v_var')]) for x in rec])
        ok = (ws > BAD) & (ws < 99.99) & (used >= VALID_MIN*REC) & (var >= VAR_MIN)
        m = ws[ok]
        dd = {'day': re.search(r'\.b0\.(\d{8})\.', f).group(1), 'n_seg': int(ok.sum())}
        if m.size:
            dd.update(med=float(np.median(m)), p90=float(np.percentile(m, 90)), mx=float(m.max()),
                      frac={k: float(np.mean([cls(x, 0.2) == k for x in m])) for k in NAMES})
        dd['cls'] = cls(dd['med'], 0.2) if m.size >= SEG_MIN else 'short'
        days.append(dd)
    for k in NAMES:   # R4 alternating split, by median then date
        ds = sorted([x for x in days if x['cls'] == k], key=lambda x: (x['med'], x['day']))
        for rk, x in enumerate(ds):
            x['split'] = 'calibration/dev' if rk % 2 == 0 else 'test'
    with open(out, 'w') as fh:
        fh.write('day,class,n_15min,median_15min_mean,p90,max,frac_light,frac_moderate,frac_strong,split\n')
        for x in days:
            x.setdefault('split', 'unused (short)')
            fr = x.get('frac', {k: float('nan') for k in NAMES})
            fh.write('%s,%s,%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%s\n' % (
                x['day'], x['cls'], x['n_seg'], x.get('med', float('nan')), x.get('p90', float('nan')),
                x.get('mx', float('nan')), fr['light'], fr['moderate'], fr['strong'], x['split']))
    print(open(out).read())


if __name__ == '__main__':
    main(*sys.argv[1:4])
