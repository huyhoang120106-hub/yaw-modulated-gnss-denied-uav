"""Stage BR (analysis/staged/env/BR_criteria.md): the accelerometer bias re-initialised from the drag calibration's
own offset. From lh_features.csv (`env_matlab_run('summarybr')`). Rules fixed before the run:
  B-gain   e2b1 / e2k1 (paired HL of L*) >= GAIN with CI lower > 1 at W 100 and 200, over all segments and in strong
           wind; a segment where e2k1 entered and e2b1 did not counts as an e2b1 failure (L* = 0)
  B-safe   e2b1's fair-stop danger <= 8 % at every W, on the segments common to all competitors AND on all of
           e2b1's own segments
  B-all    e2b1 beats every competitor at W 100 and 200 (LH's rule: the smallest point ratio, CI lower > 1)
  reported B-honest (rho(60) in [0.67, 1.5] in >= 2 of 3 classes) and B-shipped (own danger <= 10 % and below all).
Every compared row must use the same distance reference (column dref, AP_EXPORT). n, the dropped pairs and the
censored pairs are printed per ratio (logged)."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
from ap_predict import COMP  # noqa: E402
from os_eval import hl, pair_counts  # noqa: E402

OURS = 'e2b1'
RHO_LO, RHO_HI = 0.67, 1.5      # CHECK: as V3's G-honest
DANGER_OWN, DANGER_FAIR = 0.10, 0.08   # CHECK: as LH
GAIN = 1.10                     # CHECK: BR_criteria B-gain
NEES_MEDIAN_2DOF = 1.386        # SOURCE: median of chi-square with 2 degrees of freedom
PAIRS = (('e2b1', 'e2k1'), ('e2b2', 'e2cf'), ('e2b8', 'e2k8'), ('e2b1', 'e2b8'), ('e2b2', 'e2b8'))


def pair(d, a, b, W, cls=None, fail_missing=False, groups=None):
    """Paired HL of L*_W, a over b; fail_missing: a missing where b exists counts as L* = 0 for a; groups: a mapping
    seed -> cluster label (wind day) for the bootstrap (stage RN revision 6), None = i.i.d. segments."""
    p = d.pivot(index='seed', columns='flyer', values=f'L{W}')
    c = d.pivot(index='seed', columns='flyer', values=f'cen{W}')
    if cls is not None:
        k = (d.drop_duplicates('seed').set_index('seed').cls.reindex(p.index) == cls).values
        p, c = p[k], c[k]
    x, y = p[a].to_numpy(float), p[b].to_numpy(float)
    if fail_missing:
        x = np.where(np.isnan(x) & np.isfinite(y), 0.0, x)
    n, nd, nc = pair_counts(x, y, c[a].to_numpy(float), c[b].to_numpy(float))
    g = None if groups is None else np.array([groups[s] for s in p.index])
    return hl(x, y, groups=g), (n, nd, nc)


def main(csv='results/env/lh_features.csv'):
    d = pd.read_csv(csv)
    miss = [f for f in ('e2b1', 'e2b2', 'e2b8', 'e2k1', 'e2k8', 'e2cf') if not (d.flyer == f).any()]
    assert not miss and 'nees60' in d, f'missing flyers {miss} or nees60: run summarybr'
    if 'dref' in d:
        assert d.dref.nunique() == 1, 'rows with different distance references (AP_EXPORT dref): re-export with one'
    print('Paired HL of L* (95 % CI) | n pairs, dropped, censored')
    gain = True
    for W in (20, 50, 100, 200):
        for cls in (None, 'light', 'moderate', 'strong'):
            out = []
            for a, b in PAIRS:
                v, (n, nd, nc) = pair(d, a, b, W, cls, fail_missing=(a, b) == ('e2b1', 'e2k1'))
                out.append(f'{a}/{b} {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}] (n {n}, drop {nd}, cens {nc})')
                if (a, b) == ('e2b1', 'e2k1') and W in (100, 200) and cls in (None, 'strong'):
                    gain = gain and v[0] >= GAIN and v[1] > 1
            print(f'  W {W:3d} {cls or "all":8s}: ' + '; '.join(out))
    seeds, cl, res = lh_eval.evaluate(d, ours=OURS)
    lh_eval.report(seeds, cl, res, ours=OURS, name='E2 YC + BR (e2b1)', decide=False)
    s_all, _, r_all = lh_eval.evaluate(d, ours=OURS, comp=[])   # e2b1 alone, all of its segments
    dg_fair = [res[(OURS, W)]['acc'][res[(OURS, W)]['fair']]['g'].mean() for W in lh_eval.WV]
    dg_fair_all = [r_all[(OURS, W)]['acc'][r_all[(OURS, W)]['fair']]['g'].mean() for W in lh_eval.WV]
    dg_own = [res[(OURS, W)]['acc']['own']['g'].mean() for W in lh_eval.WV]
    safe = max(dg_fair) <= DANGER_FAIR and max(dg_fair_all) <= DANGER_FAIR
    shipped = all(dg_own[i] <= DANGER_OWN and all(dg_own[i] < res[(c, W)]['acc']['own']['g'].mean() for c in COMP)
                  for i, W in enumerate(lh_eval.WV))
    alll = True
    for W in (100, 200):
        so = res[(OURS, W)]['acc'][res[(OURS, W)]['fair']]['S']
        rr = [(c, lh_eval.boot_ratio(so, res[(c, W)]['acc'][res[(c, W)]['fair']]['S'])) for c in COMP]
        alll = alll and min(rr, key=lambda x: x[1][0])[1][1] > 1   # LH's rule: the smallest point ratio's CI
    cls = d.drop_duplicates('seed').set_index('seed').cls
    rho = [np.nanmedian(d[(d.flyer == OURS) & d.seed.map(cls).eq(c)].nees60.to_numpy(float)) / NEES_MEDIAN_2DOF
           for c in ('light', 'moderate', 'strong')]
    honest = sum(RHO_LO <= x <= RHO_HI for x in rho) >= 2
    print(f'\nB-gain {gain}; B-safe {safe} (fair danger % on the {len(seeds)} common segments '
          f'{np.round(100 * np.array(dg_fair), 1).tolist()}, on all {len(s_all)} of its own '
          f'{np.round(100 * np.array(dg_fair_all), 1).tolist()}); B-all {alll}; B-honest {honest} '
          f'(rho {np.round(rho, 2).tolist()}); B-shipped {shipped} (own danger % {np.round(100 * np.array(dg_own), 1).tolist()})')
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
