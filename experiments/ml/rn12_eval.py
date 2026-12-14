"""Stage RN revision 12 (RN_criteria.md, 2026-12-13): the gates at the small tolerance, W 20 (±10 m) judged, W 50
logged. Same tables as rn_eval.py (lh_features_rn.csv + the extra sets next to it).
Usage: python3 rn12_eval.py <results/env/lh_features_rn.csv> [reps]

- Segments: RN's 150 minus the 15 interim segments of rn_pre_seeds.m (their W 20 medians were seen on 2026-12-09);
  those are reported apart, never in a gate.
- SAFE: e2cm's own-bound stop (its 95 % bound unscaled) has danger <= 10 % at W 20.
- C1 at equal danger: each competitor flight's bound is scaled by the c of the export grid (0.5-4) chosen on half of
  the wind days (danger <= 5 % there, largest safe distance) and scored on the other half; both ways, averaged over
  `reps` random day splits. Per competitor family (each keeps its best flight: mission, path, memory, q):
  e2cm own / competitor, day bootstrap: WIN if CI lower > 1, PAR if the CI holds 1, LOSE if CI upper < 1.
  C1 holds if e2cm is SAFE and no family is LOSE; C1-WIN if every family is WIN.
- LAW = LAW-SAFE (own-bound safe distance e2cm / b, CI lower > 1, and e2cm danger <= 10 %) and LAW-ACC (L* paired HL
  e2cm / b, CI upper > 1), for b in e0cm and e0cmq5 (revisions 9, 10).
- Logged: honesty rho(60) per class, L* paired HL e2cm / each family's best (C3), and the same at W 50."""
import os
import sys

import numpy as np
import pandas as pd
from sklearn.model_selection import StratifiedGroupKFold

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ap_predict import boot_ratio  # noqa: E402
from br_eval import pair  # noqa: E402
from lh_eval import CF, I_C1  # noqa: E402
import rn_eval  # noqa: E402

W_JUDGED, W_LOGGED = 20, 50          # CHECK: revision 12
DANGER_OWN = 0.10                    # CHECK: as revision 9 (SD's R1)
ALPHA_CAL = 0.05                     # CHECK: revision 12, competitors' danger at equal safety
INTERIM = (92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702,
           92751, 92763, 92775, 92788, 92800)   # SOURCE: experiments/p2/rn_pre_seeds.m
OURS = 'e2cm'
FAMILIES = {b: [f for f in rn_eval.COMP_ALL if f == b or f.startswith(b + '60') or f == b + 'q5']
            for b in ('e0p', 'iaer', 'iaert', 'vb', 'vbt')}


def own(d, f, W, seeds):
    x = d[d.flyer == f].set_index('seed').reindex(seeds)
    ds, dg = x[f'ds{W}_{I_C1 + 1}'].to_numpy(float), x[f'dg{W}_{I_C1 + 1}'].to_numpy(float)
    return ds * (1 - dg), dg


def cal(d, f, W, seeds, cls, groups, reps):
    x = d[d.flyer == f].set_index('seed').reindex(seeds)
    DS = x[[f'ds{W}_{i + 1}' for i in range(len(CF))]].to_numpy(float)
    DG = x[[f'dg{W}_{i + 1}' for i in range(len(CF))]].to_numpy(float)
    S, g = np.zeros(len(seeds)), np.zeros(len(seeds))
    gl = [groups[s] for s in seeds]
    for r in range(reps):
        for tr, te in StratifiedGroupKFold(2, shuffle=True, random_state=r).split(seeds, cls, gl):
            Str = np.nanmean(DS[tr] * (1 - DG[tr]), axis=0)
            gtr = np.nanmean(DG[tr], axis=0)
            ok = np.where(gtr <= ALPHA_CAL)[0]
            jc = ok[np.argmax(Str[ok])] if len(ok) else int(np.argmin(gtr))
            S[te] += DS[te, jc] * (1 - DG[te, jc]) / reps
            g[te] += DG[te, jc] / reps
    return S, g


def label(r):
    return 'WIN' if r[1] > 1 else ('LOSE' if r[2] < 1 else 'PAR')


def evaluate(d, groups, reps=10, W=W_JUDGED, log=print):
    fl = [OURS] + [f for v in FAMILIES.values() for f in v] + rn_eval.E0CM
    seeds = None
    for f in fl:
        s = set(d.loc[(d.flyer == f) & d[f'L{W}'].notna(), 'seed'].astype(int))
        seeds = s if seeds is None else seeds & s
    seeds = np.array(sorted(seeds - set(INTERIM)))
    cls = d.drop_duplicates('seed').set_index('seed').loc[seeds, 'cls'].values
    gl = np.array([groups[s] for s in seeds])
    So, go = own(d, OURS, W, seeds)
    safe = np.nanmean(go) <= DANGER_OWN
    log(f'W {W}: {len(seeds)} segments, {len(set(gl))} wind days (interim 15 left out); '
        f'{OURS} own bound: mean safe distance {np.nanmean(So):.1f} m, danger {100 * np.nanmean(go):.1f} % -> SAFE {safe}')
    fam = {}
    for b, flights in FAMILIES.items():
        best = None
        for f in flights:
            S, g = cal(d, f, W, seeds, cls, groups, reps)
            if best is None or np.nanmean(S) > np.nanmean(best[1]):
                best = (f, S, g)
        r = boot_ratio(np.maximum(np.nan_to_num(So), 1e-9), np.maximum(np.nan_to_num(best[1]), 1e-9), groups=gl)
        fam[b] = (best[0], r, label(r), np.nanmean(best[1]), np.nanmean(best[2]))
        log(f'  C1 vs {b:5s} (best flight {best[0]}, calibrated: S {fam[b][3]:.1f} m, danger {100 * fam[b][4]:.1f} %): '
            f'{OURS} / it {r[0]:.2f} [{r[1]:.2f}, {r[2]:.2f}] {fam[b][2]}')
    c1 = safe and all(v[2] != 'LOSE' for v in fam.values())
    c1win = safe and all(v[2] == 'WIN' for v in fam.values())
    law = {}
    for b in rn_eval.E0CM:
        Sb, gb = own(d, b, W, seeds)
        rs = boot_ratio(np.maximum(np.nan_to_num(So), 1e-9), np.maximum(np.nan_to_num(Sb), 1e-9), groups=gl)
        sub = d[d.seed.isin(seeds)]
        acc = pair(sub, OURS, b, W, None, fail_missing=True, groups=groups)[0]
        law[b] = (rs[1] > 1 and safe) and acc[2] > 1
        log(f'  LAW vs {b}: own-bound safe {OURS} / {b} {rs[0]:.2f} [{rs[1]:.2f}, {rs[2]:.2f}] (danger {b} '
            f'{100 * np.nanmean(gb):.1f} %); L* HL {acc[0]:.2f} [{acc[1]:.2f}, {acc[2]:.2f}] -> {law[b]}')
    for b, v in fam.items():
        acc = pair(d[d.seed.isin(seeds)], OURS, v[0], W, None, fail_missing=True, groups=groups)[0]
        log(f'  C3 (logged) L* {OURS} / {v[0]}: {acc[0]:.2f} [{acc[1]:.2f}, {acc[2]:.2f}]')
    return dict(safe=safe, c1=c1, c1win=c1win, law=all(law.values()), fam=fam, n=len(seeds))


def main(csv='results/env/lh_features_rn.csv', reps=10, log=print):
    reps = int(reps)
    d = rn_eval.load(csv)
    G = rn_eval.day_groups()
    log('rho(60) light / moderate / strong (logged):')
    for f in [OURS] + rn_eval.E0CM + [v for x in FAMILIES.values() for v in x]:
        r = rn_eval.rho(d, f)
        log(f'  {f:10s} {r[0]:.2f} / {r[1]:.2f} / {r[2]:.2f}')
    out = evaluate(d, G, reps, W_JUDGED, log)
    log('\n(logged only)')
    evaluate(d, G, reps, W_LOGGED, log)
    log(f'\nRN revision 12 (W {W_JUDGED}): SAFE {out["safe"]}; C1 {out["c1"]} (C1-WIN {out["c1win"]}); LAW {out["law"]}')
    return out


if __name__ == '__main__':
    main(*sys.argv[1:])
