"""The repaired 3D oracle bound (analysis/staged/env/C0_criteria.md Section 9), run c0e: e2cm5 and the O-init family e2oxoff5, e2oxw25, e2oxw35 on the 139 dev segments.
Dev range and mechanics only: never a paper number.

  python3 -I c0e_eval.py --flights c0e_flights.csv --features c0e_features.csv --ref-features c0d_features.csv --segments ../../analysis/staged/env/V5_dev_segments.csv [--tests-green] [--out r.txt]

The competitors and e2oi5 (the family member x1) come from the run c0d, allowed only if e2cm5 flew the same flights in both runs (check X). Per width the bound is the family member with
the largest median L*, and for S the member with the largest mean S: the largest is generous to the bound, so it can only make our share look smaller.
Exit code: 0 mechanics PASS, 1 FAIL (no ratio printed), 2 INCOMPLETE.
"""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c0_eval as C  # noqa: E402
import dg2_eval as E2  # noqa: E402
import dg_eval as D  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402
import v5_eval as V5  # noqa: E402

NEW = ('e2oxoff5', 'e2oxw25', 'e2oxw35')
FLYERS = (C.OURS,) + NEW                            # the order of checks/s5_check.m, tag c0e
FAMILY = (C.OI,) + NEW
REF = (C.IAE, C.VB, C.PX4, C.OI)                    # taken from the run c0d
X_REL = 1e-6                                        # CHECK: relative difference of e2cm5's L20, L50 between the two runs (round-off between runner machines after a whole outage)


def check_x(rep, ft, ref):
    a, b = (d[d.flyer == C.OURS].set_index('seed')[['L20', 'L50']].sort_index().astype(float) for d in (ft, ref))
    ok = a.index.equals(b.index) and bool(((a - b).abs() <= X_REL * np.maximum(a.abs(), b.abs())).all().all()) and set(REF) <= set(ref.flyer)
    rep.add('X', S5.PASS if ok else S5.FAIL, f'{C.OURS} has the same L20 and L50 in c0e and c0d (relative {X_REL:g}), so the c0d competitors may be paired')


def report(ft, ref, seg, reps=C.REPS):
    al = pd.concat([ft, ref[ref.flyer.isin(REF)]], ignore_index=True)
    names, codes, out, T = FLYERS + REF, S78.day_codes(seg), [], {}
    fds = {f: S78.FlyerData(al, seg, f) for f in names}
    folds = V5.fold_ids(seg)
    rows = [np.flatnonzero(folds == k) for k in range(V5.K_FOLDS)]
    for w in (20, 50):
        L = {f: al[al.flyer == f].set_index('seed').reindex(seg.seed.to_numpy())[f'L{w}'].to_numpy(float) for f in names}
        med = {f: float(np.nanmedian(L[f])) for f in names}
        B = max(FAMILY, key=lambda f: med[f])
        T[(w, 'bound')] = B
        out.append(f'L* W {w}: median m ' + ', '.join(f'{f} {med[f]:.0f}' for f in names) + f'; bound = {B}')
        for nm, a, b in [('R2 bound / ours', B, C.OURS), ('RI bound / IAE', B, C.IAE), ('RE ours / IAE', C.OURS, C.IAE)] + [(f'{f} / ours', f, C.OURS) for f in FAMILY if f != B]:
            r = C.ratio_l(L[a], L[b], codes, reps)
            tag = ('NOT A BOUND' if r[0] <= 1 else 'NEAR' if r[2] < C.NEAR else 'not NEAR') if nm[:2] == 'R2' else ''
            T[(w, nm.split()[0])] = r + (tag,)
            out.append(f'  {nm}: {r[0]:.3f} [{r[1]:.3f}, {r[2]:.3f}] n {r[3]} {tag}')
        cf = V5.cross(fds, rows, w)
        mS = {f: E2.pooled(cf, f) / len(seg) for f in names}
        BS = max(FAMILY, key=lambda f: mS[f])
        pairs = [(C.OURS, C.IAE), (BS, C.IAE), (BS, C.OURS)]
        bt = V5.bootstrap(fds, codes, folds, pairs, w, reps)
        out.append(f'S W {w} (own bound x one c, cross-fitted; 90 % interval): mean m / lost ' + ', '.join(f'{f} {mS[f]:.0f} / {int(cf[f]["L"].sum())}' for f in names) + f'; bound = {BS}')
        for p in pairs:
            lo, hi, _ = D.interval(bt[p])
            T[(w, 'S', 'bound' if p[0] == BS else 'ours', p[1])] = (E2.ratio(cf, *p), lo, hi)
            out.append(f'  {p[0]} / {p[1]}: {E2.ratio(cf, *p):.3f} [{lo:.3f}, {hi:.3f}]')
        for nm, g, h in (('L*', T[(w, 'RE')][0], T[(w, 'RI')][0]), ('S', E2.ratio(cf, C.OURS, C.IAE), E2.ratio(cf, BS, C.IAE))):
            T[(w, 'share', nm)] = float(np.log(g) / np.log(h)) if h > 1 else np.nan
            out.append(f'  share of the possible gain over IAE that ours already has, on {nm} (log scale): {T[(w, "share", nm)]:.2f}')
    return out, T


def main(argv=None):
    ap = argparse.ArgumentParser()
    for a in ('--flights', '--features', '--ref-features', '--segments'):
        ap.add_argument(a, required=True)
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    seg = V5.load_segments(a.segments)
    fl, ft, ref = pd.read_csv(a.flights), S78.load_features([a.features]), S78.load_features([a.ref_features])
    rep = C.mechanics(fl, ft, a.tests_green, 'c0e', (C.OURS,), NEW, ())
    check_x(rep, ft, ref)
    v = rep.verdict()
    out = [f'{r[0]} {r[1]}: {r[2]}' for r in rep.rows] + [f'C0e dev mechanics: {v}']
    out += report(ft, ref, seg)[0] if v == 'PASS' else ['no ratio is printed unless the mechanics pass']
    txt = '\n'.join(out)
    print(txt)
    if a.out:
        open(a.out, 'w').write(txt + '\n')
    return dict(PASS=0, FAIL=1, INCOMPLETE=2)[v]


if __name__ == '__main__':
    sys.exit(main())
