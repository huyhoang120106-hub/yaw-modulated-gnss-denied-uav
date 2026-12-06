"""Stage YD (analysis/staged/env/YD_criteria.md; diagnosis): why E2 YC gains little in strong wind although its drag is
right. From lh_features.csv (with e2cf, e2oy, e2c, e2o, e2od): paired HL ratios of L* with bootstrap 95 % CIs per class
and W (20, 50, 100, 200), and the labels SIG / MISSION-HARM on strong wind at W 100 and 200 (fixed before the run)."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from os_eval import hl  # noqa: E402

SIG_VS_C = 1.10         # CHECK: YD_criteria, e2cf / e2c
SIG_VS_O = 1.15         # CHECK: YD_criteria, e2cf / E2 v2
PAIRS = [('e2cf', 'e2c'), ('e2cf', 'e2o'), ('e2oy', 'e2o'), ('e2c', 'e2o'), ('e2od', 'e2o')]


def main(lh='results/env/lh_features.csv'):
    d = pd.read_csv(lh)
    res = {}
    for W in (20, 50, 100, 200):
        p = d.pivot(index='seed', columns='flyer', values=f'L{W}')
        cl = d.drop_duplicates('seed').set_index('seed').cls.reindex(p.index)
        for c in ['light', 'moderate', 'strong']:
            q = p[(cl == c).values]
            txt = []
            for a, b in PAIRS:
                r = hl(q[a].values, q[b].values)
                res[(W, c, a, b)] = r
                txt.append(f'{a}/{b} {r[0]:.2f} [{r[1]:.2f}, {r[2]:.2f}]')
            print(f'W {W:3d} {c:8s}: ' + '; '.join(txt))
    sig = all(res[(W, 'strong', 'e2cf', 'e2c')][0] >= SIG_VS_C and res[(W, 'strong', 'e2cf', 'e2c')][1] > 1 and
              res[(W, 'strong', 'e2cf', 'e2o')][0] >= SIG_VS_O and res[(W, 'strong', 'e2cf', 'e2o')][1] > 1 for W in (100, 200))
    mis = all(res[(W, 'strong', 'e2oy', 'e2o')][2] < 1 for W in (100, 200))
    print(f'\nSIG (strong, W 100 and 200: e2cf / e2c >= 1.10 and e2cf / E2 v2 >= 1.15, both CI lower > 1): {sig}')
    print(f'MISSION-HARM (strong, W 100 and 200: e2oy / E2 v2 CI upper < 1): {mis}')
    if sig:
        dec = 'SIG: the calibration\'s own uncertainty is the cause; next, its uncertainty estimate'
    elif mis:
        dec = 'MISSION-HARM: the YC mission itself costs in strong wind; next, keep the heading changes out of the law'
    else:
        dec = 'NEITHER: the residual drag error (H-res) or another cause; to the user'
    print(f'YD reading (YD_criteria.md): {dec}')
    return sig, mis


if __name__ == '__main__':
    main(*sys.argv[1:])
