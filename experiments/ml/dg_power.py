"""Planning numbers for the DG gate (DG_dev_criteria.md Section 8): the spread of the gate's own pooled ratio, measured on the OLD flyers of the S6
re-run (tables of run 49227633116, commit 7e77d74, 36-scale grid 0.5:0.1:4), with the DG rule (cross-fit, nested bootstrap) from dg_eval.py.
Planning only: these segments were seen in S6; the numbers say how wide the DG interval is, not what the new flyers will do.

  python3 -I dg_power.py <s6_features.csv> <DG_dev_segments.csv>
"""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dg_eval as D  # noqa: E402
import s78_eval as S78  # noqa: E402

if __name__ == '__main__':
    ft = pd.read_csv(sys.argv[1])
    seg = pd.read_csv(sys.argv[2])
    ncol = sum(c.startswith('ds20_') for c in ft.columns)
    grid = np.round(np.arange(41 - ncol, 41) * 0.1, 1)        # 36 columns: 0.5:0.1:4; 40: 0.1:0.1:4
    S78.CF = D.CF = grid
    S78.check_columns = lambda df, W=20: None
    fly = [f for f in ('e2cm', 'e0cm', 'e0p', 'e0p_def') if f in set(ft.flyer)]
    fds = {f: S78.FlyerData(ft, seg, f) for f in fly}
    ma = D.half_mask(seg)
    codes = S78.day_codes(seg)
    cf = D.crossfit(fds, np.flatnonzero(ma), np.flatnonzero(~ma))
    pairs = [('e2cm', 'e0p_def'), ('e2cm', 'e0p'), ('e2cm', 'e0cm')]
    boot = D.bootstrap(fds, codes, ma, pairs)
    for p in pairs:
        x = boot[p][np.isfinite(boot[p])]
        sd = float(np.log(x).std())
        lo, hi, _ = D.interval(boot[p])
        print(f'{p[0]} / {p[1]}: R {D.ratio(cf, *p):.3f}, 90 % interval [{lo:.3f}, {hi:.3f}], sd of log R over replicates {sd:.3f}; '
              f'true R with 50 % / 80 % chance that the lower bound clears 1: {np.exp(1.645 * sd):.2f} / {np.exp((1.645 + 0.842) * sd):.2f} (normal approximation)')
