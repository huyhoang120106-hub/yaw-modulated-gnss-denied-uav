"""Stage OS (analysis/staged/env/OS_criteria.md): where is the room between E2 v2 and O-init? Drag (e2od) or the
state at the final-pass loss (e2ow)? From lh_features.csv (AP_EXPORT, 'lhexport'): per class and W (20, 50, 100, 200),
paired Hodges-Lehmann ratios of L* with bootstrap 95 % CIs: O-drag / E2 v2, O-state / E2 v2, O-init / E2 v2, and each
part's share of O-init's log gain. Label per point: DRAG if O-drag's CI lower bound > 1.05 and its share >= 0.6; STATE
likewise for O-state; BOTH if both CI lower bounds > 1.05 and neither share >= 0.6; NEITHER otherwise."""
import sys

import numpy as np
import pandas as pd

WV = (20, 50, 100, 200)
CI_FLOOR = 1.05         # CHECK: OS_criteria, a part's CI lower bound
SHARE_MIN = 0.6         # CHECK: OS_criteria, a part's share of O-init's log gain


def pair_counts(a, b, ca=None, cb=None):
    """n of the pairs HL uses, the pairs it drops (a value missing), and the pairs with a censored value (logged)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    k = np.isfinite(a) & np.isfinite(b)
    nc = 0
    if ca is not None and cb is not None:
        nc = int(np.sum(k & ((np.asarray(ca) == 1) | (np.asarray(cb) == 1))))
    return int(k.sum()), int((~k).sum()), nc


def hl(a, b, nb=2000, seed=1, groups=None):
    """groups (one label per pair, optional): the bootstrap draws whole groups (stage RN revision 6: wind days)."""
    from ap_predict import cluster_draw, group_index
    k = np.isfinite(a) & np.isfinite(b)
    lr = np.log(np.maximum(a[k], 1) / np.maximum(b[k], 1))
    gk = group_index(None if groups is None else np.asarray(groups)[k])

    def est(x):
        i, j = np.triu_indices(len(x))
        return np.median((x[i] + x[j]) / 2)
    rng = np.random.default_rng(seed)
    bs = [est(lr[cluster_draw(rng, len(lr), gk)]) for _ in range(nb)]
    return np.exp(est(lr)), np.exp(np.quantile(bs, .025)), np.exp(np.quantile(bs, .975))


def main(csv='results/env/lh_features.csv'):
    d = pd.read_csv(csv)
    lab = {}
    for W in WV:
        p = d.pivot(index='seed', columns='flyer', values=f'L{W}')
        cl = d.drop_duplicates('seed').set_index('seed').cls.reindex(p.index)
        print(f'\nW {W}: class | O-drag / E2 v2 | O-state / E2 v2 | O-init / E2 v2 | shares drag / state | label')
        for c in ['light', 'moderate', 'strong']:
            q = p[(cl == c).values]
            rd, rs, ri = (hl(q[f].values, q.e2o.values) for f in ('e2od', 'e2ow', 'e2oi'))
            sd = ss = np.nan
            if ri[1] > 1:           # review: shares only where O-init's gain is significant (else undefined)
                sd, ss = np.log(rd[0]) / np.log(ri[0]), np.log(rs[0]) / np.log(ri[0])
            dr = rd[1] > CI_FLOOR and sd >= SHARE_MIN
            st = rs[1] > CI_FLOOR and ss >= SHARE_MIN
            if dr and st:
                l = 'BOTH (both shares high)'
            elif dr:
                l = 'DRAG'
            elif st:
                l = 'STATE'
            elif rd[1] > CI_FLOOR and rs[1] > CI_FLOOR:
                l = 'BOTH'
            elif not ri[1] > 1:
                l = 'NEITHER (O-init not significant)'
            else:
                l = 'NEITHER'
            lab[(W, c)] = l
            print(f'  {c:8s} | {rd[0]:.2f} [{rd[1]:.2f}, {rd[2]:.2f}] | {rs[0]:.2f} [{rs[1]:.2f}, {rs[2]:.2f}] | '
                  f'{ri[0]:.2f} [{ri[1]:.2f}, {ri[2]:.2f}] | {sd:.2f} / {ss:.2f} | {l}')
    lw = [lab[(W, 'strong')] for W in (100, 200)]
    print(f'\nStrong wind at W 100 / 200 (the room that matters, OS_criteria.md): {lw}')
    return lab


if __name__ == '__main__':
    main(*sys.argv[1:])
