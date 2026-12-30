"""Stage DM / YC (analysis/staged/env/DM_criteria.md, YC_criteria.md; python dm_eval.py lh.csv dc.csv e2c): G-gain and long-horizon no-loss from lh_features.csv (with e2m),
and G-drag from dc_drag_e2m.csv. Paired HL of L* with bootstrap 95 % CIs, as os_eval.py."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from os_eval import hl  # noqa: E402

WV = (20, 50, 100, 200)
NOLOSS = 0.97           # CHECK: DM_criteria, no-loss point ratio
GAIN = 1.15             # CHECK: DM_criteria, G-gain
DRAG_BAND = (0.85, 1.15)   # CHECK: DM_criteria, G-drag band
NOLOSS_MIN = 10         # CHECK: DM_criteria, no-loss points of 12


def main(lh='results/env/lh_features.csv', dc='results/env/dc_drag_e2m.csv', fl='e2m'):
    d = pd.read_csv(lh)
    gain = []
    noloss = 0
    for W in WV:
        p = d.pivot(index='seed', columns='flyer', values=f'L{W}')
        cl = d.drop_duplicates('seed').set_index('seed').cls.reindex(p.index)
        for c in ['light', 'moderate', 'strong']:
            q = p[(cl == c).values]
            r = hl(q[fl].values, q.e2o.values)
            noloss += r[0] >= NOLOSS
            if c == 'strong' and W in (100, 200):
                gain.append(r[0] >= GAIN and r[1] > 1)
            print(f'W {W:3d} {c:8s}: {fl} / E2 v2 {r[0]:.2f} [{r[1]:.2f}, {r[2]:.2f}]; [logged] O-drag / E2 v2 '
                  f'{hl(q.e2od.values, q.e2o.values)[0]:.2f}')
    x = pd.read_csv(dc)
    med = {k: x[k].median() for k in ['rx5', 'ry5', 'rx8', 'ry8']}
    gd = all(DRAG_BAND[0] <= v <= DRAG_BAND[1] for v in med.values())
    print(f'\n{fl} forms chosen:', x.form.value_counts().to_dict(), '; calibrated / true drag, median:',
          {k: round(v, 2) for k, v in med.items()})
    print(f'G-drag (medians at 5 and 8 m/s in [0.85, 1.15]): {"PASS" if gd else "FAIL"}')
    print(f'G-gain (strong wind, W 100 and 200: {fl} / E2 v2 >= 1.15, CI lower > 1): {"PASS" if all(gain) else "FAIL"}')
    print(f'G-noloss-long ({fl} / E2 v2 >= 0.97 in >= 10 of 12 points, W 20-200): {noloss} of 12, '
          f'{"PASS" if noloss >= NOLOSS_MIN else "FAIL"}')
    return gd, all(gain), noloss >= NOLOSS_MIN


if __name__ == '__main__':
    main(*sys.argv[1:])
