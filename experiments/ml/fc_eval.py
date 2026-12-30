"""The fair comparison (analysis/staged/env/FC_criteria.md), run fc: e2cm5 against rivals with a tuned constant wind law, our calibration path or a clean magnetometer, on the 139 dev segments.
Dev numbers: they decide what goes to S7 / S8 and which claim is tested there. Never a paper result.

  python3 -I fc_eval.py --flights fc_flights.csv --features fc_features.csv --ref-features c0d_features.csv v5_features.csv
                        --segments ../../analysis/staged/env/V5_dev_segments.csv [--tests-green] [--out r.txt]

The unchanged rivals (iaer1005, vb5, e0p_def from the run c0d; e0cm5 from the run v5) are paired only if e2cm5 flew the same flights in every run (check X).
Every flyer has ONE scale c, cross-fitted over two halves of whole days (v5_eval.cross) and re-chosen in every bootstrap replicate. The strongest member of a family is the one with the
largest mean S on these same segments: chosen after the fact in favour of the rival, so it can only make our lead look smaller.
Exit code: 0 mechanics PASS, 1 FAIL (no ratio printed), 2 INCOMPLETE.
"""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c0_eval as C  # noqa: E402
import c0e_eval as CE  # noqa: E402
import cond_eval as K  # noqa: E402
import dg2_eval as E2  # noqa: E402
import dg_eval as D  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402
import v5_eval as V5  # noqa: E402

OURS = 'e2cm5'
FLYERS = (OURS, 'e0cm5_q05', 'e0cm5_q10', 'e0cm5_med', 'e0cm5_pool', 'iaer1005_q05', 'iaer1005_q10', 'iaer1005_med', 'iaer1005_pool', 'iaer1005_our',
          'vb5_q05', 'vb5_pool', 'e0p_def_cm')        # the order of checks/s5_check.m, tag fc
REF = {'e0cm5': 'v5', 'iaer1005': 'c0d', 'vb5': 'c0d', 'e0p_def': 'c0d'}                     # unchanged flyer: the run it comes from
FAMILY = dict(LAW=('e0cm5',) + FLYERS[1:5], IAE=('iaer1005',) + FLYERS[5:10], VB=('vb5',) + FLYERS[10:12], PX4=('e0p_def', FLYERS[12]))
WLAW = dict(q05=(None, None, 0.05), q10=(None, None, 0.1), med=(0.6458, 7.206, 0.03418), pool=(0.7495, 7.4598, 0.05831))      # config/p3n_wlaw.m
LAW_REL = 1e-4                                       # CHECK: the flights table is written with about 6 digits
REPS = C.REPS


def mechanics(fl, ft, refs, green):
    rep = K.mechanics(fl, ft, 'fc', green, FLYERS, 0)
    need = ['em_sig_h', 'em_tau_h', 'em_q_wbar', 'em0_sig_h', 'em0_tau_h', 'n_law_app']
    if [c for c in need if c not in fl.columns]:
        rep.add('L', S5.NOT_EVAL, f'flights table lacks one of {need}')
        return rep
    d = C.numeric(fl)
    d = d[d.entered == 1]
    bad = []
    for f, g in d.groupby('flyer'):
        if f == OURS:
            ok = g.n_law_app >= 1
        elif f == 'e0p_def_cm':
            ok = g.n_law_app == 0
        else:
            w = WLAW.get(f.rsplit('_', 1)[1], (None, None, 0.01))         # _our keeps the E0 values
            want = (g.em0_sig_h if w[0] is None else w[0], g.em0_tau_h if w[1] is None else w[1], w[2])
            ok = g.n_law_app == 0
            for c, v in zip(('em_sig_h', 'em_tau_h', 'em_q_wbar'), want):
                ok &= (g[c] - v).abs() <= LAW_REL * np.abs(v)
        bad += [f'{f}:{int(s)}' for s in g.seed[~ok]]
        if (g.strap_flag != (0 if f == 'e0p_def_cm' else 1)).any():
            bad.append(f'{f}: base')
    rep.add('L', S5.FAIL if bad else S5.PASS, 'at the entry every rival holds exactly its constant wind law, only e2cm5 applied an identified one' + (f' -> {bad[:6]}' if bad else ''))
    a = ft[ft.flyer == OURS].set_index('seed')[['L20', 'L50']].sort_index().astype(float)
    xb = []
    for f, run in REF.items():
        r = refs.get(run)
        if r is None or f not in set(r.flyer) or OURS not in set(r.flyer):
            xb.append(f'{run} lacks {f} or {OURS}')
            continue
        b = r[r.flyer == OURS].set_index('seed')[['L20', 'L50']].sort_index().astype(float)
        if not a.index.equals(b.index) or not ((a - b).abs() <= CE.X_REL * np.maximum(a.abs(), b.abs())).all().all():
            xb.append(f'{OURS} differs from the run {run}')
    rep.add('X', S5.FAIL if xb else S5.PASS, f'{OURS} has the same L20 and L50 as in the runs of the unchanged rivals (relative {CE.X_REL:g})' + (f' -> {sorted(set(xb))}' if xb else ''))
    return rep


def label(lo, hi):
    return 'AHEAD' if lo > 1 else 'BEHIND' if hi < 1 else 'LEVEL'


def report(ft, refs, seg, reps=REPS):
    al = pd.concat([ft] + [refs[run][refs[run].flyer == f] for f, run in REF.items()], ignore_index=True)
    names = FLYERS + tuple(REF)
    codes, cls, src = S78.day_codes(seg), seg['class'].astype(str).to_numpy(), seg['source'].astype(str).to_numpy()
    fds = {f: S78.FlyerData(al, seg, f) for f in names}
    folds, n = V5.fold_ids(seg), len(seg)
    rows = [np.flatnonzero(folds == k) for k in range(V5.K_FOLDS)]
    out, T = [], {}
    for w in (20, 50):
        cf = V5.cross(fds, rows, w)
        per = {f: E2.per_segment(cf, f, n) for f in names}
        L = {f: float(np.nanmedian(al[al.flyer == f][f'L{w}'].astype(float))) for f in names}
        bt = V5.bootstrap(fds, codes, folds, [(OURS, f) for f in names if f != OURS], w, reps)
        out.append(f'W {w} (+-{w // 2} m), one scale per flyer cross-fitted by day, {n} segments. {OURS}: mean S {per[OURS][0].mean():.1f} m, lost {int(per[OURS][1].sum())}, median L* {L[OURS]:.0f} m')
        for fam, mem in FAMILY.items():
            best = max(mem, key=lambda f: per[f][0].mean())
            T[(w, fam, 'best')] = best
            for f in mem:
                lo, hi, _ = D.interval(bt[(OURS, f)])
                R = E2.ratio(cf, OURS, f)
                T[(w, f)] = (R, lo, hi, int(per[f][1].sum()))
                def part(key, v):
                    return ' / '.join(f'{per[OURS][0][key == k].sum() / max(per[f][0][key == k].sum(), 1e-9):.2f}' for k in v)
                out.append(f'  {fam:4s}{"*" if f == best else " "}{f:14s} mean S {per[f][0].mean():6.1f} m, lost {int(per[f][1].sum()):2d}, median L* {L[f]:4.0f} m; {OURS} / it {R:.3f} [{lo:.3f}, {hi:.3f}]'
                           f' | light / moderate / strong {part(cls, ("light", "moderate", "strong"))}')
            T[(w, fam)] = label(*T[(w, best)][1:3])
            out.append(f'  {fam} at W {w}: {T[(w, fam)]} of its strongest member {best}')
    T['reading'] = reading(T)
    return out + T['reading'], T


def reading(T):
    """The reading fixed in FC_criteria.md Section 4."""
    a, b = T[(20, 'LAW')], T[(50, 'LAW')]
    r = ['READING (FC_criteria.md Section 4):']
    if a == 'AHEAD':
        r.append('  LAW-20: learning in the flight beats the best constant law at +-10 m; it becomes a gated hypothesis of S8')
    elif b == 'AHEAD':
        r.append('  LAW-50: learning in the flight beats the best constant law at +-25 m only; no claim for the law at +-10 m')
    elif 'BEHIND' in (a, b):
        r.append('  LAW-BEHIND: a constant law tuned beforehand is better at a width; no claim that learning flies farther')
    else:
        r.append('  LAW-LEVEL: learning is not distinguished from the best constant law; the claim can only be "without tuning beforehand"')
    lost = [f'{f} at W {w}' for w in (20, 50) for f in ('IAE', 'VB', 'PX4') if T[(w, f)] != 'AHEAD']
    r.append('  RIVALS: ahead of the strongest IAE, VB and PX4 at both widths' if not lost else '  RIVALS: not ahead of the strongest ' + ', '.join(lost))
    return r


def main(argv=None):
    ap = argparse.ArgumentParser()
    for a in ('--flights', '--features', '--segments'):
        ap.add_argument(a, required=True)
    ap.add_argument('--ref-features', nargs=2, required=True, metavar=('C0D', 'V5'))
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    seg = V5.load_segments(a.segments)
    fl, ft = pd.read_csv(a.flights), S78.load_features([a.features])
    refs = dict(zip(('c0d', 'v5'), (S78.load_features([x]) for x in a.ref_features)))
    rep = mechanics(fl, ft, refs, a.tests_green)
    v = rep.verdict()
    out = [f'{r[0]} {r[1]}: {r[2]}' for r in rep.rows] + [f'fc mechanics: {v}']
    out += report(ft, refs, seg)[0] if v == 'PASS' else ['no ratio is printed unless the mechanics pass']
    txt = '\n'.join(out)
    print(txt)
    if a.out:
        open(a.out, 'w').write(txt + '\n')
    return dict(PASS=0, FAIL=1, INCOMPLETE=2)[v]


if __name__ == '__main__':
    sys.exit(main())
