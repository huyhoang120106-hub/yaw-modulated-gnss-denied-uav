"""Stage RN sweep (analysis/staged/env/RN_criteria.md, "Sweep"): no single value fixed in advance; curves first.
  (a) the base filter's drag-measurement model error, RNS_VALUES and RN's main value (PX4, sqrt(2.5) m/s^2),
      for ours (e2cm since revision 3; was e2c, its own claim) and the strongest competitor (vbt): lh_features_rn<100 x value>.csv and lh_features_rn.csv;
  (b) the claimed drag uncertainty 1 / 2 / 4 / 8 % and E2 YC's own, on RN's main base: lh_features_rn.csv.
Rules fixed before the run (logged; no value is chosen: the main result uses PX4's sourced value and the filter's own
  claim; the sweep is the sensitivity range reported in the paper):
  ROBUST  e2cm / vbt fair ratio CI lower > 1 at W 100 and 200 at EVERY value of (a)
  HONEST  rho(60) in [0.67, 1.5] in >= 2 of 3 classes (as RN), per flyer and value
  BAND    the values of (a) where e2cm is HONEST with fair danger <= 8 % at every W (PX4's value outside it: STOP)
  ADMIT   the claims of (b) that are HONEST (ours' claim, 'own KM', outside it: STOP)"""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
import rn_eval  # noqa: E402
from ap_predict import boot_ratio  # noqa: E402

VALUES = (0.05, 0.25, 0.5, 1.0, 2.5)    # RANGE: as experiments/p2/rns_values.m
MAIN = float(np.sqrt(2.5))              # SOURCE: PX4 EKF2_DRAG_NOISE default 2.5 (m/s^2)^2, RN's main base
OURS, RIVAL = 'e2cm', 'vbt'            # revision 3: ours = e2cm (PV-lead); was e2c
CLAIMS = (('e2k1', '1 %'), ('e2cf', '2 %'), ('e2k4', '4 %'), ('e2k8', '8 %'), ('e2c', 'own'), ('e2cm', 'own KM'))
OWN = 'own KM'                          # the claim ours uses (revision 3)


def honest(r):
    return sum(rn_eval.RHO_LO <= x <= rn_eval.RHO_HI for x in r) >= 2


def point(d, reps):
    """e2k1 against vbt on one base: fair ratio (all, strong), dangers, median L*, rho(60)."""
    G = rn_eval.day_groups()   # RN revision 6: folds and CIs by wind day
    seeds, cls, res = lh_eval.evaluate(d, reps=reps, ours=OURS, comp=[RIVAL], groups=G)
    g = np.array([G[s] for s in seeds])
    out = {'n': len(seeds), 'rho': {f: rn_eval.rho(d, f) for f in (OURS, RIVAL)}}
    for W in lh_eval.WV:
        o, c = res[(OURS, W)], res[(RIVAL, W)]
        so, sc = o['acc'][o['fair']]['S'], c['acc'][c['fair']]['S']
        k = cls == 'strong'
        out[W] = {'r': boot_ratio(so, sc, groups=g), 'rs': boot_ratio(so[k], sc[k], groups=g[k]),
                  'g': (o['acc'][o['fair']]['g'].mean(), c['acc'][c['fair']]['g'].mean()),
                  'gown': (o['acc']['own']['g'].mean(), c['acc']['own']['g'].mean()),
                  'L': (np.median(o['L']), np.median(c['L']))}
    return out


def main(main_csv='results/env/lh_features_rn.csv', sweep_dir='results/env', reps=10, log=print):
    reps = int(reps)
    files = {v: os.path.join(sweep_dir, f'lh_features_rn{round(100 * v):03d}.csv') for v in VALUES}
    miss = [f for f in files.values() if not os.path.exists(f)]
    assert not miss, f'missing {miss}: run env_matlab_run summaryrns'
    dm = pd.read_csv(main_csv)
    tabs = {v: pd.read_csv(f) for v, f in files.items()}
    tabs[MAIN] = dm
    for v, d in tabs.items():
        assert (d.flyer == OURS).any() and (d.flyer == RIVAL).any() and 'nees60' in d, f'value {v}: flyers or nees60'
        if 'dref' in d:
            assert d.dref.nunique() == 1, f'value {v}: rows with different distance references'
    vals = sorted(tabs)
    pts = {v: point(tabs[v][tabs[v].flyer.isin([OURS, RIVAL])], reps) for v in vals}
    log(f'(a) drag-measurement noise sweep, {OURS} against {RIVAL} (fair stop; ratio [95 % CI]); main = {MAIN:.2f}')
    for v in vals:
        p = pts[v]
        log(f'  {v:4.2f} m/s^2 (n {p["n"]}): rho(60) {OURS} ' + '/'.join(f'{x:.2f}' for x in p['rho'][OURS])
            + f' {RIVAL} ' + '/'.join(f'{x:.2f}' for x in p['rho'][RIVAL]))
        for W in lh_eval.WV:
            q = p[W]
            log(f'      W {W:3d}: ratio {q["r"][0]:.2f} [{q["r"][1]:.2f}, {q["r"][2]:.2f}] strong {q["rs"][0]:.2f} '
                f'[{q["rs"][1]:.2f}, {q["rs"][2]:.2f}] | median L* {q["L"][0]:.0f} / {q["L"][1]:.0f} m | danger fair '
                f'{100 * q["g"][0]:.1f} / {100 * q["g"][1]:.1f} %, own {100 * q["gown"][0]:.1f} / {100 * q["gown"][1]:.1f} %')
    robust = all(pts[v][W]['r'][1] > 1 for v in vals for W in (100, 200))
    band = [v for v in vals if honest(pts[v]['rho'][OURS])
            and all(pts[v][W]['g'][0] <= rn_eval.DANGER_FAIR for W in lh_eval.WV)]
    log(f'\n(b) claimed drag uncertainty on the main base (paired HL of L* over {OURS}, strong; rho(60) l/m/s):')
    admit = []
    for f, nm in CLAIMS:
        if not (dm.flyer == f).any():
            log(f'  {nm:4s} ({f}): not flown')
            continue
        r = rn_eval.rho(dm, f)
        h = honest(r)
        admit += [nm] if h else []
        hl = '' if f == OURS else '; '.join(
            f'W {W} {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}]'
            for W in (100, 200) for v, _ in [rn_eval.pair(dm, f, OURS, W, 'strong', fail_missing=True, groups=rn_eval.day_groups())])
        log(f'  {nm:4s} ({f}): rho ' + '/'.join(f'{x:.2f}' for x in r) + f' HONEST {h}' + (f' | {hl}' if hl else ''))
    log(f'\nROBUST ({OURS} ahead of {RIVAL}, CI lower > 1 at W 100 and 200, every value): {robust}')
    log(f'BAND (values where {OURS} is HONEST and fair danger <= {100 * rn_eval.DANGER_FAIR:.0f} %): '
        + (', '.join(f'{v:.2f}' for v in band) or 'none') + ' m/s^2')
    log(f'ADMIT (HONEST claims): {", ".join(admit) or "none"}')
    stop = not any(abs(v - MAIN) < 1e-9 for v in band) or OWN not in admit
    log('PX4 value in BAND and own claim in ADMIT: ' + ('no -> STOP, to the user' if stop else 'yes'))
    return robust, band, admit, pts, stop


if __name__ == '__main__':
    main(*sys.argv[1:])
