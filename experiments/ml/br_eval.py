"""Stage BR (analysis/staged/env/BR_criteria.md): the accelerometer bias re-initialised from the drag calibration's
own offset. From lh_features.csv (`env_matlab_run('summarybr')`). Rules fixed before the run:
  B-gain   e2b1 / e2k1 (paired HL of L*) >= 1.10 with CI lower > 1 at W 100 and 200, over all segments and in strong
  B-safe   e2b1's fair-stop danger <= 8 % at every W
  B-all    e2b1 beats every competitor at W 100 and 200 (LH fair ratio CI lower > 1)
  reported B-honest (rho(60) in [0.67, 1.5] in >= 2 of 3 classes) and B-shipped (own danger <= 10 % and below all)."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
from ap_predict import COMP, NAMES  # noqa: E402
from os_eval import hl  # noqa: E402

RHO_LO, RHO_HI = 0.67, 1.5      # CHECK: as V3's G-honest
DANGER_OWN, DANGER_FAIR = 0.10, 0.08   # CHECK: as LH


def pair(d, a, b, W, cls=None):
    p = d.pivot(index='seed', columns='flyer', values=f'L{W}')
    if cls is not None:
        c = d.drop_duplicates('seed').set_index('seed').cls.reindex(p.index)
        p = p[(c == cls).values]
    return hl(p[a].to_numpy(float), p[b].to_numpy(float))


def main(csv='results/env/lh_features.csv'):
    d = pd.read_csv(csv)
    miss = [f for f in ('e2b1', 'e2b2', 'e2b8', 'e2k1', 'e2k8', 'e2cf') if not (d.flyer == f).any()]
    assert not miss and 'nees60' in d, f'missing flyers {miss} or nees60: run summarybr'
    print('Paired HL of L* (95 % CI)')
    gain = True
    for W in (20, 50, 100, 200):
        for cls in (None, 'light', 'moderate', 'strong'):
            r = [(a, b, pair(d, a, b, W, cls)) for a, b in (('e2b1', 'e2k1'), ('e2b2', 'e2cf'), ('e2b8', 'e2k8'),
                                                             ('e2b1', 'e2b8'), ('e2b2', 'e2b8'))]
            print(f'  W {W:3d} {cls or "all":8s}: ' + '; '.join(f'{a}/{b} {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}]' for a, b, v in r))
            if W in (100, 200) and cls in (None, 'strong'):
                v = r[0][2]
                gain = gain and v[0] >= 1.10 and v[1] > 1
    lh_eval.OURS = 'e2b1'
    NAMES.setdefault('e2b1', 'e2b1')
    seeds, cl, res = lh_eval.evaluate(d)
    lh_eval.report(seeds, cl, res)
    dg_fair = [res[('e2b1', W)]['acc'][res[('e2b1', W)]['fair']]['g'].mean() for W in lh_eval.WV]
    dg_own = [res[('e2b1', W)]['acc']['own']['g'].mean() for W in lh_eval.WV]
    safe = max(dg_fair) <= DANGER_FAIR
    shipped = all(dg_own[i] <= DANGER_OWN and all(dg_own[i] < res[(c, W)]['acc']['own']['g'].mean() for c in COMP)
                  for i, W in enumerate(lh_eval.WV))
    alll = True
    for W in (100, 200):
        so = res[('e2b1', W)]['acc'][res[('e2b1', W)]['fair']]['S']
        alll = alll and all(lh_eval.boot_ratio(so, res[(c, W)]['acc'][res[(c, W)]['fair']]['S'])[1] > 1 for c in COMP)
    cls = d.drop_duplicates('seed').set_index('seed').cls
    rho = [np.nanmedian(d[(d.flyer == 'e2b1') & d.seed.map(cls).eq(c)].nees60.to_numpy(float)) / 1.386
           for c in ('light', 'moderate', 'strong')]
    honest = sum(RHO_LO <= x <= RHO_HI for x in rho) >= 2
    print(f'\nB-gain {gain}; B-safe {safe} (fair danger % {np.round(100 * np.array(dg_fair), 1).tolist()}); B-all {alll}; '
          f'B-honest {honest} (rho {np.round(rho, 2).tolist()}); B-shipped {shipped} (own danger % '
          f'{np.round(100 * np.array(dg_own), 1).tolist()})')
    if gain and safe:
        dec = 'BR ADOPTED into ours; claim range re-read on the BR flyers by KS rules'
    elif not safe:
        dec = 'STOP: B-safe not met'
    else:
        dec = 'BR NOT adopted (B-gain not met); hypotheses only'
    print(f'BR decision (BR_criteria.md): {dec}')
    return gain, safe, alll


if __name__ == '__main__':
    main(*sys.argv[1:])
