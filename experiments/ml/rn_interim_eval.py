"""Stage RN interim (RN_criteria.md, interim part): safety and distance on the 15 segments of rn_pre_seeds.m, from the
tables of env_matlab_run('summaryrnpre') (results/env/pre/). DESCRIPTIVE ONLY: no RN rule is applied, nothing is changed.
Per flyer, W 100 / 200: median L*; the own-bound stop (as shipped): mean safe distance S and danger (share of stops past
the true exit); the fair stop (LH's: the better of a calibrated scale and a fixed distance, chosen on training folds).
Usage: python3 rn_interim_eval.py <dir with the tables>. A missing table is skipped (logged)."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lh_eval  # noqa: E402
import rn_eval  # noqa: E402

PRE = [92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702,
       92751, 92763, 92775, 92788, 92800]   # CHECK: rn_pre_seeds.m


def load(d):
    ds = [pd.read_csv(os.path.join(d, 'lh_features_rn.csv'))]
    for st, (suf, fl) in rn_eval.EXTRA_SETS.items():
        f = os.path.join(d, f'lh_features_{st}.csv')
        if not os.path.exists(f):
            print(f'(missing {os.path.basename(f)}: its flyers are skipped)')
            continue
        dw = pd.read_csv(f)
        dw['flyer'] = dw.flyer + suf
        ds.append(dw)
    x = pd.concat(ds, ignore_index=True)
    return x[x.seed.isin(PRE)]


def main(d, reps=10, log=print):
    x = load(d)
    G = rn_eval.day_groups()
    fl = [f for f in x.flyer.unique()]
    n = x.groupby('flyer').seed.nunique()
    assert (n == len(PRE)).all(), f'flyers without all 15 segments: {n[n != len(PRE)].to_dict()}'
    comp = [f for f in fl if f != 'e2cm']
    seeds, cls, res = lh_eval.evaluate(x, reps=reps, ours='e2cm', comp=comp, groups=G)
    log(f'{len(seeds)} segments, {len({G[s] for s in seeds})} wind days; danger = share of stops past the true exit')
    out = {}
    for W in (100, 200):
        log(f'\nW {W} m | median L* | own bound: mean S, danger % | fair ({lh_eval.ALPHA:.0%} target): mean S, danger %')
        rows = []
        for f in ['e2cm'] + comp:
            r = res[(f, W)]
            o, fa = r['acc']['own'], r['acc'][r['fair']]
            rows.append((f, np.median(r['L']), o['S'].mean(), 100 * o['g'].mean(), fa['S'].mean(), 100 * fa['g'].mean()))
        rows.sort(key=lambda t: -t[2])
        for t in rows:
            log(f'  {t[0]:10s} | {t[1]:5.0f} | {t[2]:6.1f} {t[3]:5.1f} | {t[4]:6.1f} {t[5]:5.1f}')
        out[W] = rows
    log('\ne2cm vs e0cmq5 per class (W 200): own-bound mean S, danger %; median L*')
    for c in ('light', 'moderate', 'strong'):
        k = cls == c
        a, b = res[('e2cm', 200)], res[('e0cmq5', 200)]
        log(f'  {c:8s}: e2cm S {a["acc"]["own"]["S"][k].mean():6.1f} ({100 * a["acc"]["own"]["g"][k].mean():.0f} %), '
            f'L* {np.median(a["L"][k]):5.0f} | e0cmq5 S {b["acc"]["own"]["S"][k].mean():6.1f} '
            f'({100 * b["acc"]["own"]["g"][k].mean():.0f} %), L* {np.median(b["L"][k]):5.0f}')
    q = x[x.flyer == 'e2cm'].set_index('seed').reindex(seeds)
    log(f'\ne2cm law q per segment (m/s/sqrt(s); PX4 0.05, base 0.01): median {q.law_q.median():.3f}, '
        f'range {q.law_q.min():.3f}-{q.law_q.max():.3f}; by class: '
        + ', '.join(f'{c} {q.law_q[cls == c].median():.3f}' for c in ('light', 'moderate', 'strong')))
    log('INTERIM: 15 segments; descriptive; no RN rule applied, nothing changed.')
    return out


if __name__ == '__main__':
    main(*sys.argv[1:])
