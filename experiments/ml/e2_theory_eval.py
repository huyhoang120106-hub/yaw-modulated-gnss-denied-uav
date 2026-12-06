"""E2 theory predictions P1-P5 (analysis/staged/env/E2_theory.md), written before RN's results. Logged, not a gate.
Usage: python3 e2_theory_eval.py [results/env/lh_features_rn.csv]. Reads e2cm and e0cm only (RN's NM table)."""
import os
import sys

import numpy as np
import pandas as pd
from scipy.stats import spearmanr

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
import rn_eval  # noqa: E402

Q_NOM = 0.01            # SOURCE: params_default e.q_wbar (E0's nominal mean-wind random walk)
Q_HI = 0.03             # CHECK: E2_theory.md P5
P1_BAND = (0.90, 1.15)  # CHECK: E2_theory.md P1
P1_CLASS = 1.2          # CHECK: E2_theory.md P1


def main(csv='results/env/lh_features_rn.csv', reps=10, log=print):
    d = pd.read_csv(csv)
    d = d[d.flyer.isin(['e2cm', 'e0cm'])]
    G = rn_eval.day_groups()
    out = {}
    v = rn_eval.pair(d, 'e2cm', 'e0cm', 200, None, fail_missing=True, groups=G)[0]
    cl = [rn_eval.pair(d, 'e2cm', 'e0cm', 200, c, fail_missing=True, groups=G)[0] for c in ('light', 'moderate', 'strong')]
    out['P1'] = P1_BAND[0] <= v[0] <= P1_BAND[1] and all(x[1] <= P1_CLASS for x in cl)
    log(f'P1 L* e2cm / e0cm W 200: all {v[0]:.2f} [{v[1]:.2f}, {v[2]:.2f}]; classes '
        + ', '.join(f'{x[0]:.2f} [{x[1]:.2f}, {x[2]:.2f}]' for x in cl) + f' -> {out["P1"]}')
    seeds, cls, res = lh_eval.evaluate(d, reps=reps, ours='e2cm', comp=['e0cm'], groups=G)
    so, sc = res[('e2cm', 200)]['acc']['own']['S'], res[('e0cm', 200)]['acc']['own']['S']
    rc = {c: so[cls == c].mean() / max(sc[cls == c].mean(), 1e-9) for c in ('light', 'moderate', 'strong')}
    out['P2'] = rc['strong'] > rc['light']
    log('P2 own-bound safe distance e2cm / e0cm W 200 per class: '
        + ', '.join(f'{c} {r:.2f}' for c, r in rc.items()) + f' -> {out["P2"]}')
    r2, r0 = rn_eval.rho(d, 'e2cm'), rn_eval.rho(d, 'e0cm')
    out['P3'] = r0[0] < r0[1] < r0[2] and sum(abs(np.log(a)) < abs(np.log(b)) for a, b in zip(r2, r0)) >= 2
    log(f'P3 rho(60) light / moderate / strong: e2cm {np.round(r2, 2).tolist()}, e0cm {np.round(r0, 2).tolist()} -> {out["P3"]}')
    q = d[d.flyer == 'e2cm'].set_index('seed').law_q.reindex(seeds).to_numpy(float)
    y = np.log(np.maximum(so, 1.0) / np.maximum(sc, 1.0))
    k = np.isfinite(q) & (q > 0)
    rs = spearmanr(np.abs(np.log(q[k] / Q_NOM)), y[k]).correlation
    out['P4'] = rs > 0
    log(f'P4 Spearman(|log(q_day / {Q_NOM})|, log own-bound ratio) = {rs:.2f} (n {k.sum()}) -> {out["P4"]}')
    n0 = d[d.flyer == 'e0cm'].set_index('seed').nees60
    qh = d[d.flyer == 'e2cm'].set_index('seed').law_q
    hi = qh[qh > Q_HI].index
    m = float(np.nanmedian(n0.reindex(hi))) if len(hi) else float('nan')
    out['P5'] = m > 2.1
    log(f'P5 e0cm NEES60 median on {len(hi)} segments with law_q > {Q_HI}: {m:.2f} -> {out["P5"]}')
    return out


if __name__ == '__main__':
    main(*sys.argv[1:])
