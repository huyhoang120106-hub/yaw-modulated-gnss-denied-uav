"""The quadrotor vehicle-model rival of Crocoll (analysis/staged/env/CRC_criteria.md), run crc: e2cm5 against four builds of it on the 139 dev segments.
Dev numbers: they decide whether the rival goes to S7 and to the S8 segments. Never a paper result.

  python3 -I crc_eval.py --flights crc_flights.csv --features crc_features.csv --ref-features fc_features.csv --segments ../../analysis/staged/env/V5_dev_segments.csv [--tests-green] [--out r.txt]

Score, scale and interval are those of fc_eval.py (one scale c per flyer, cross-fitted over two halves of whole days and re-chosen in every day-cluster bootstrap replicate). The unchanged
flyers of the run fc are shown beside, paired only if e2cm5 flew the same flights in both runs (check X). The strongest build is the one with the largest mean S on these same segments:
chosen after the fact in favour of the rival.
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
import fc_eval as FC  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402
import v5_eval as V5  # noqa: E402

OURS = 'e2cm5'
CRC = ('crc5', 'crc5n', 'crc5n_pool', 'crc5x_pool')
FLYERS = (OURS,) + CRC                               # the order of checks/s5_check.m, tag crc
REF = ('e0cm5_pool', 'iaer1005_q10', 'vb5_q05', 'e0p_def_cm')          # unchanged flyers of the run fc: the opponents of S8
REPS = C.REPS
MAX_NONENTRY = 7                                     # CHECK: CRC_criteria.md Section 4: a build that does not reach the final pass on more than 7 of 139 flights (5 %) is not quoted as beaten
IDX1 = 9                                             # [-] NUMERIC: column c = 1.0 of the stop table (the filter's own bound, nothing tuned)


def mechanics(fl, ft, ref, green):
    rep = K.mechanics(fl, ft, 'crc', green, FLYERS, 0)
    d, f = C.numeric(fl), ft.copy()
    d = d[d.entered == 1]
    bad = []
    for n, g in d.groupby('flyer'):
        if n == OURS:
            ok = g.n_law_app >= 1
        else:
            w = FC.WLAW['pool'] if n.endswith('_pool') else (None, None, 0.01)
            want = (g.em0_sig_h if w[0] is None else w[0], g.em0_tau_h if w[1] is None else w[1], w[2])
            ok = (g.n_law_app == 0) & (g.cal_present == (1 if n.startswith('crc5x') else 0))
            for c, v in zip(('em_sig_h', 'em_tau_h', 'em_q_wbar'), want):
                ok &= (g[c] - v).abs() <= FC.LAW_REL * np.abs(v)
        bad += [f'{n}:{int(s)}' for s in g.seed[~ok]]
        if (g.strap_flag != 1).any():
            bad.append(f'{n}: base')
    rep.add('L', S5.FAIL if bad else S5.PASS, 'every Crocoll build holds exactly its constant wind law on the common base, only crc5x has a batch fit, only e2cm5 applied an identified law'
            + (f' -> {bad[:6]}' if bad else ''))
    f[['kd1', 'kd2', 'ram1']] = f[['kd1', 'kd2', 'ram1']].astype(float)
    bad = []
    for n, g in f.groupby('flyer'):
        one = (g.kd1 == 1) & (g.kd2 == 1)
        if (n == OURS and not one.all()) or (n in CRC and ((g.kd1 == 1) | (g.kd2 == 1)).any()):
            bad.append(f'{n}: drag scale')
        if n in CRC and (g.ram1.max() - g.ram1.min() <= 1e-9 * g.ram1.max()) != (n == 'crc5'):
            bad.append(f'{n}: noise awareness')
    rep.add('E', S5.FAIL if bad else S5.PASS, 'the drag scale at the entry is an estimate in every Crocoll build and 1 in e2cm5; only crc5 keeps the fixed accelerometer noise' + (f' -> {bad}' if bad else ''))
    a, b = (t[t.flyer == OURS].set_index('seed')[['L20', 'L50']].sort_index().astype(float) for t in (ft, ref))
    same = a.index.equals(b.index) and len(a) > 0 and ((a - b).abs() <= CE.X_REL * np.maximum(a.abs(), b.abs())).all().all()
    miss = [x for x in REF if x not in set(ref.flyer)]
    rep.add('X', S5.PASS if same and not miss else S5.FAIL, f'{OURS} has the same L20 and L50 as in the run fc (relative {CE.X_REL:g})' + (f', which lacks {miss}' if miss else ''))
    return rep


def report(ft, ref, seg, reps=REPS):
    al = pd.concat([ft, ref[ref.flyer.isin(REF)]], ignore_index=True)
    names = FLYERS + REF
    codes, cls, src = S78.day_codes(seg), seg['class'].astype(str).to_numpy(), seg['source'].astype(str).to_numpy()
    fds = {f: S78.FlyerData(al, seg, f) for f in names}
    folds, n = V5.fold_ids(seg), len(seg)
    rows = [np.flatnonzero(folds == k) for k in range(V5.K_FOLDS)]
    non = {f: int((~fds[f].entered).sum()) for f in CRC}
    out, T = [], {'non': non}
    for w in (20, 50):
        cf = V5.cross(fds, rows, w)
        per = {f: E2.per_segment(cf, f, n) for f in names}
        L = {f: float(np.nanmedian(al[al.flyer == f][f'L{w}'].astype(float))) for f in names}
        bt = V5.bootstrap(fds, codes, folds, [(OURS, f) for f in names if f != OURS] + [('crc5x_pool', 'e0cm5_pool')], w, reps)
        own = {f: (float(fds[f].S[w][:, IDX1].mean()), int(fds[f].lost[w][:, IDX1].sum())) for f in names}
        best = max(CRC, key=lambda f: per[f][0].mean())
        out.append(f'W {w} (+-{w // 2} m), one scale per flyer cross-fitted by day, {n} segments. {OURS}: mean S {per[OURS][0].mean():.1f} m, lost {int(per[OURS][1].sum())}, median L* {L[OURS]:.0f} m;'
                   f' own bound untuned: {own[OURS][0]:.1f} m, lost {own[OURS][1]}')
        for f in names[1:]:
            lo, hi, _ = D.interval(bt[(OURS, f)])
            R = E2.ratio(cf, OURS, f)
            T[(w, f)] = (R, lo, hi, int(per[f][1].sum()))

            def part(key, v):
                return ' / '.join(f'{per[OURS][0][key == k].sum() / max(per[f][0][key == k].sum(), 1e-9):.2f}' for k in v)
            out.append(f'  {"*" if f == best else " "}{f:13s} mean S {per[f][0].mean():6.1f} m, lost {int(per[f][1].sum()):3d}, median L* {L[f]:4.0f} m; {OURS} / it {R:.3f} [{lo:.3f}, {hi:.3f}]'
                       f' | light / moderate / strong {part(cls, ("light", "moderate", "strong"))} | own bound untuned {own[f][0]:.1f} m, lost {own[f][1]}' + ('' if f in CRC else '   (run fc)'))
        lo, hi, _ = D.interval(bt[('crc5x_pool', 'e0cm5_pool')])
        T[(w, 'learn')] = (E2.ratio(cf, 'crc5x_pool', 'e0cm5_pool'), lo, hi)
        out.append(f'  drag estimated throughout / drag fitted once and held (crc5x_pool / e0cm5_pool): {T[(w, "learn")][0]:.3f} [{lo:.3f}, {hi:.3f}]')
        T[(w, 'best')], T[(w, 'label')] = best, FC.label(*T[(w, best)][1:3])
        out.append(f'  CROCOLL at W {w}: {T[(w, "label")]} of its strongest build {best}')
    T['reading'] = reading(T)
    return out + T['reading'], T


def reading(T):
    """The reading fixed in CRC_criteria.md Section 4."""
    a, b = T[(20, 'label')], T[(50, 'label')]
    r = ['READING (CRC_criteria.md Section 4):']
    weak = [f for f in CRC if T['non'][f] > MAX_NONENTRY]
    if weak:
        r.append(f'  WEAK BUILD: {", ".join(f"{f} ({T["non"][f]})" for f in weak)} did not reach the final pass on more than {MAX_NONENTRY} flights; not quoted as beaten, the cause is looked for first')
    if set(CRC) == set(weak):
        r.append('  VOID: no build flies; nothing is concluded')
    elif a == 'BEHIND' or b == 'BEHIND':
        r.append('  BEHIND: Crocoll flies farther at a width; stop, tell the user, the paper must report it')
    elif a == 'LEVEL':
        r.append('  LEVEL: no claim "farther than Crocoll" at +-10 m' + ('; ahead at +-25 m only' if b == 'AHEAD' else ''))
    else:
        r.append('  AHEAD: ' + ('at both widths' if b == 'AHEAD' else 'at +-10 m only') + '; proposed next: scale on S7, then the S8 segments, reported as a rival added after S8')
    return r


def main(argv=None):
    ap = argparse.ArgumentParser()
    for a in ('--flights', '--features', '--ref-features', '--segments'):
        ap.add_argument(a, required=True)
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    seg = V5.load_segments(a.segments)
    fl, ft, ref = pd.read_csv(a.flights), S78.load_features([a.features]), S78.load_features([a.ref_features])
    rep = mechanics(fl, ft, ref, a.tests_green)
    v = rep.verdict()
    out = [f'{r[0]} {r[1]}: {r[2]}' for r in rep.rows] + [f'crc mechanics: {v}']
    out += report(ft, ref, seg)[0] if v == 'PASS' else ['no ratio is printed unless the mechanics pass']
    txt = '\n'.join(out)
    print(txt)
    if a.out:
        open(a.out, 'w').write(txt + '\n')
    return dict(PASS=0, FAIL=1, INCOMPLETE=2)[v]


if __name__ == '__main__':
    sys.exit(main())
