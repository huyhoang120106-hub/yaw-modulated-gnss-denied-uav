"""Stage RV1c summary (analysis/staged/env/RV1c_criteria.md): RV1b's 40 vehicles + RV1c's new ones.
Usage: python3 -I rv1c_summary.py <RV1b out dir> <RV1c out dir>"""
import glob
import json
import math
import os
import sys

import numpy as np

N_MIN = 15             # CHECK: healthy logs needed (as RV1b)
CORE_TOP = 2.2         # [m/s^2] SOURCE: user decision 2026-11-14 (core upper level, RV1b)


def load(d, need_eligible):
    R = [json.load(open(f)) for f in sorted(glob.glob(os.path.join(d, '*.json'))) if not os.path.basename(f).startswith('_')]
    return [r for r in R if (r.get('eligible') or not need_eligible) and 'sigma' in r and 'h1' in r]


def main(d_b, d_c):
    A = load(d_b, False) + load(d_c, True)
    h = np.array([r['sigma'] for r in A if r.get('healthy')])
    u = np.array([r['sigma'] for r in A if not r.get('healthy')])
    print('RV1c: Pixhawk 4 vehicles, RV1b (40) + RV1c (new); health by PX4 rules (H1 raw acceleration, H2 clipping)')
    print('vehicles %d: healthy %d, not healthy / not evaluable %d' % (len(A), h.size, u.size))
    if h.size < N_MIN:
        print('DECISION RV1c: INSUFFICIENT (%d healthy < %d)' % (h.size, N_MIN))
        return
    q = np.percentile(h, [10, 25, 50, 75, 90])
    print('healthy sigma [m/s^2]: p10 %.3f  p25 %.3f  median %.3f  p75 %.3f  p90 %.3f  (min %.3f, max %.3f)' % (*q, h.min(), h.max()))
    print('healthy sigma values: ' + ' '.join('%.3f' % v for v in np.sort(h)))
    print('healthy above %.1f: %d of %d; not healthy at or below %.1f: %d of %d' % (CORE_TOP, (h > CORE_TOP).sum(), h.size,
          CORE_TOP, (u <= CORE_TOP).sum(), u.size))
    top = max(CORE_TOP, math.ceil(q[4]*10)/10)
    print('DECISION RV1c: USE the healthy distribution (n %d); upper core level %.1f m/s^2 (%s)' % (
        h.size, top, 'unchanged' if top == CORE_TOP else 'raised to the healthy p90'))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
