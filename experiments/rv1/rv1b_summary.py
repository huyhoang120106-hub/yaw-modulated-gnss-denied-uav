"""Stage RV1b summary (analysis/staged/env/RV1b_criteria.md). Usage: python3 -I rv1b_summary.py <out dir>"""
import glob
import json
import os
import sys

import numpy as np

N_MIN = 15             # CHECK: healthy logs needed to use their distribution in simulation


def main(out):
    R = [json.load(open(f)) for f in sorted(glob.glob(os.path.join(out, '*.json')))]
    print('RV1b: health of the RV1 vehicles by PX4 criteria (H1 raw-acceleration rule, H2 clipping)')
    print('logs %d; errors %d' % (len(R), sum('note' in r for r in R)))
    for k in ('h1', 'h2'):
        vals = {}
        for r in R:
            vals[r.get(k, 'error')] = vals.get(r.get(k, 'error'), 0) + 1
        print('  %s: %s' % (k.upper(), vals))
    h = np.array([r['sigma'] for r in R if r.get('healthy')])
    u = np.array([r['sigma'] for r in R if not r.get('healthy') and 'sigma' in r])
    pct = lambda x: np.percentile(x, [10, 25, 50, 75, 90])
    if u.size:
        print('not healthy / not evaluable n %d: sigma median %.3f [p10 %.3f, p90 %.3f]' % (u.size, np.median(u), *np.percentile(u, [10, 90])))
    if h.size < N_MIN:
        print('healthy n %d' % h.size)
        print('DECISION RV1b: INSUFFICIENT (%d healthy < %d)' % (h.size, N_MIN))
        return
    print('healthy n %d: sigma p10 %.3f  p25 %.3f  median %.3f  p75 %.3f  p90 %.3f  (min %.3f, max %.3f)' % (h.size, *pct(h), h.min(), h.max()))
    print('healthy sigma values (sorted): ' + ' '.join('%.3f' % v for v in np.sort(h)))
    print('DECISION RV1b: USE the healthy distribution (n %d) for the simulated vibration' % h.size)


if __name__ == '__main__':
    main(sys.argv[1])
