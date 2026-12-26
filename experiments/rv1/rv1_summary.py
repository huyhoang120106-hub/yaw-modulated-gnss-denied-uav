"""Stage RV1 summary (analysis/staged/env/RV1_criteria.md). Usage: python3 -I rv1_summary.py <out dir>"""
import glob
import json
import os
import sys

import numpy as np

SIM = (0.15, 0.85)     # [m/s^2] SOURCE: the simulated post-filter range (B2a, wpn_params n.vib entries 4-5)
OUTLIER = 2.8          # [m/s^2] SOURCE: B2a outlier (entry 6)
N_MIN = 30             # CHECK: eligible logs needed for a verdict


def main(out):
    R = [json.load(open(f)) for f in sorted(glob.glob(os.path.join(out, '*.json'))) if not os.path.basename(f).startswith('_')]
    ok = [r for r in R if r.get('eligible')]
    notes = {}
    for r in R:
        if not r.get('eligible'):
            k = r.get('note', '?').split(':')[0]
            notes[k] = notes.get(k, 0) + 1
    print('RV1: accelerometer white-noise level of real Pixhawk 4 quadrotors (PX4 Flight Review), E1g statistic')
    print('downloaded %d, eligible %d; not eligible: %s' % (len(R), len(ok), notes))
    if len(ok) < N_MIN:
        print('DECISION RV1: INSUFFICIENT (%d < %d eligible logs)' % (len(ok), N_MIN))
        return
    s = np.array([r['sigma'] for r in ok])
    mv = np.array([r['moving'] for r in ok])
    rho = np.array([np.mean(r['rho_diff']) for r in ok])
    q = lambda x: np.percentile(x, [10, 25, 50, 75, 90])
    print('sigma per log [m/s^2]: p10 %.3f  p25 %.3f  median %.3f  p75 %.3f  p90 %.3f  (min %.3f, max %.3f)' % (*q(s), s.min(), s.max()))
    for lab, k in (('moving', mv), ('hover', ~mv)):
        if k.any():
            print('  %-6s n %2d: median %.3f [p10 %.3f, p90 %.3f]' % (lab, k.sum(), np.median(s[k]), *np.percentile(s[k], [10, 90])))
    print('share below %.2f: %.2f; inside [%.2f, %.2f]: %.2f; above %.2f: %.2f; above %.1f: %.2f' % (
        SIM[0], np.mean(s < SIM[0]), SIM[0], SIM[1], np.mean((s >= SIM[0]) & (s <= SIM[1])), SIM[1],
        np.mean(s > SIM[1]), OUTLIER, np.mean(s > OUTLIER)))
    print('lag-1 correlation of the first differences (white: -0.50): median %.2f [p10 %.2f, p90 %.2f]' % (
        np.median(rho), *np.percentile(rho, [10, 90])))
    p10, p90 = np.percentile(s, [10, 90])
    v = 'CONSISTENT' if (p10 >= SIM[0] and p90 <= SIM[1]) else 'REVISE'
    print('DECISION RV1: %s (p10 %.3f vs %.2f, p90 %.3f vs %.2f)' % (v, p10, SIM[0], p90, SIM[1]))
    print('log ids: ' + ' '.join(r['log_id'] for r in ok))


if __name__ == '__main__':
    main(sys.argv[1])
