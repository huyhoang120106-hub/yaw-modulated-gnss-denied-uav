"""Stage KS (analysis/staged/env/KS_criteria.md): the claimed relative uncertainty of the calibrated drag, swept.
Same calibrated drag (E2 YC's whole-series fit on the YC mission), claimed uncertainty 1 / 2 / 4 / 8 % or the
calibration's own: e2k1, e2cf (2 %, flown in YD), e2k4, e2k8, e2c (own, flown in YC). From lh_features.csv
(`env_matlab_run('summaryks')`, with the nees60 column). Rules fixed before the run (KS_criteria.md):
  H-con      strong wind, W 100 and 200: e2k4 / e2k8 and e2cf / e2k4 (paired HL of L*) both > 1 with CI lower > 1
  TURN       strong wind, W 100 and 200: e2k1 / e2cf CI upper < 1 -> 'turns above 1 %'; CI lower > 1 at both ->
             'still rising at 1 %'; else 'plateau 1-2 %'
  SAFE(s)    fair-stop danger <= 8 % at every W (LH's 'safe')
  SHIPPED(s) own-bound danger <= 10 % and below every competitor's, at every W (LH's 'safer as shipped')
  HONEST(s)  rho(60) = median NEES(60 s) / 1.386 in [0.67, 1.5] in >= 2 of the 3 classes (V3's G-honest)
  ALL(s)     beats every competitor at W 100 and 200 (LH: fair ratio CI lower > 1)
  ADMISSIBLE = SAFE and ALL; the grid's sensitivity range = the admissible claims.
Decision: H-con and >= 1 admissible -> the claim is a RANGE parameter over the admissible grid, its value picked on
calibration seeds at S7 (largest fair safe distance at W 200 among SAFE claims); H-con false -> stop (hypotheses only);
no admissible claim -> stop."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
from ap_predict import COMP, NAMES  # noqa: E402
from os_eval import hl  # noqa: E402

SWEEP = [('e2k1', '1 %'), ('e2cf', '2 %'), ('e2k4', '4 %'), ('e2k8', '8 %'), ('e2c', 'own')]
RHO_LO, RHO_HI = 0.67, 1.5      # CHECK: as V3's G-honest
DANGER_OWN, DANGER_FAIR = 0.10, 0.08   # CHECK: as LH (SD's R1, AP's R-safe)
NEES_MEDIAN_2DOF = 1.386   # SOURCE: median of chi-square with 2 degrees of freedom (rho = median NEES / it)


def ratios(d):
    res = {}
    for W in (20, 50, 100, 200):
        p = d.pivot(index='seed', columns='flyer', values=f'L{W}')
        cl = d.drop_duplicates('seed').set_index('seed').cls.reindex(p.index)
        for c in ('light', 'moderate', 'strong'):
            q = p[(cl == c).values]
            for a, b in (('e2k4', 'e2k8'), ('e2cf', 'e2k4'), ('e2k1', 'e2cf'), ('e2k8', 'e2c'), ('e2cf', 'e2c'), ('e2k1', 'e2c')):
                res[(W, c, a, b)] = hl(q[a].to_numpy(float), q[b].to_numpy(float))
    return res


def main(csv='results/env/lh_features.csv'):
    d = pd.read_csv(csv)
    miss = [f for f, _ in SWEEP if not (d.flyer == f).any()]
    assert not miss and 'nees60' in d, f'missing flyers {miss} or the nees60 column: run summaryks'
    r = ratios(d)
    print('Paired HL of L* (95 % CI); same calibrated drag, only the claimed uncertainty differs')
    for W in (20, 50, 100, 200):
        for c in ('light', 'moderate', 'strong'):
            print(f'  W {W:3d} {c:8s}: ' + '; '.join(f'{a}/{b} {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}]'
                                                for (W2, c2, a, b), v in r.items() if W2 == W and c2 == c))
    hcon = all(r[(W, 'strong', 'e2k4', 'e2k8')][1] > 1 and r[(W, 'strong', 'e2cf', 'e2k4')][1] > 1 for W in (100, 200))
    t = [r[(W, 'strong', 'e2k1', 'e2cf')] for W in (100, 200)]
    turn = ('turns above 1 %' if all(x[2] < 1 for x in t) else 'still rising at 1 %' if all(x[1] > 1 for x in t)
            else 'plateau 1-2 %')
    print(f'\nH-con (strong, W 100 and 200: e2k4/e2k8 and e2cf/e2k4 CI lower > 1): {hcon}')
    print(f'TURN (strong, e2k1/e2cf at W 100, 200: {t[0][0]:.2f} [{t[0][1]:.2f}, {t[0][2]:.2f}], '
          f'{t[1][0]:.2f} [{t[1][1]:.2f}, {t[1][2]:.2f}]): {turn}')
    cls = d.drop_duplicates('seed').set_index('seed').cls
    print('\nPer claim: rho(60) light / moderate / strong | own-bound danger % W 20/50/100/200 | fair danger % | '
          'fair ratio vs the weakest-ratio competitor at W 100, 200 | labels')
    adm = []
    for f, lab in SWEEP:
        seeds, cl, res = lh_eval.evaluate(d, ours=f)
        rho = []
        for c in ('light', 'moderate', 'strong'):
            x = d[(d.flyer == f) & d.seed.map(cls).eq(c)].nees60.to_numpy(float)
            rho.append(np.nanmedian(x) / NEES_MEDIAN_2DOF)
        honest = sum(RHO_LO <= x <= RHO_HI for x in rho) >= 2
        dg_own = [res[(f, W)]['acc']['own']['g'].mean() for W in lh_eval.WV]
        dg_fair = [res[(f, W)]['acc'][res[(f, W)]['fair']]['g'].mean() for W in lh_eval.WV]
        safe = max(dg_fair) <= DANGER_FAIR
        shipped = all(dg_own[i] <= DANGER_OWN and all(dg_own[i] < res[(c, W)]['acc']['own']['g'].mean() for c in COMP)
                      for i, W in enumerate(lh_eval.WV))
        mins = {}
        for W in (100, 200):
            so = res[(f, W)]['acc'][res[(f, W)]['fair']]['S']
            rr = [(c, lh_eval.boot_ratio(so, res[(c, W)]['acc'][res[(c, W)]['fair']]['S'])) for c in COMP]
            mins[W] = min(rr, key=lambda x: x[1][0])
        alll = all(mins[W][1][1] > 1 for W in (100, 200))
        if safe and alll:
            adm.append(lab)
        print(f'  {lab:4s} ({f}, n {len(seeds)}): rho {rho[0]:.2f} / {rho[1]:.2f} / {rho[2]:.2f} | '
              f'{" / ".join(f"{100 * x:.1f}" for x in dg_own)} | {" / ".join(f"{100 * x:.1f}" for x in dg_fair)} | '
              + ', '.join(f'{mins[W][1][0]:.2f} [{mins[W][1][1]:.2f}, {mins[W][1][2]:.2f}] ({NAMES.get(mins[W][0], mins[W][0])})' for W in (100, 200))
              + f' | SAFE {safe}, SHIPPED {shipped}, HONEST {honest}, ALL {alll}')
    print(f'\nAdmissible claims (SAFE and ALL): {adm if adm else "none"}')
    if hcon and adm:
        dec = f'H-con CONFIRMED; RANGE over {adm}; value picked on calibration seeds at S7'
    elif not hcon:
        dec = 'STOP: H-con not confirmed (the claimed variance does not explain YD); hypotheses only, to the user'
    else:
        dec = 'STOP: no admissible claim (none both safe and beating every competitor)'
    print(f'KS decision (KS_criteria.md): {dec}')
    return hcon, turn, adm


if __name__ == '__main__':
    main(*sys.argv[1:])
