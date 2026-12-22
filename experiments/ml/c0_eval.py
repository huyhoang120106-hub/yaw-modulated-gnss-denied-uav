"""C0 dev evaluator on the v5 base (analysis/staged/env/C0_criteria.md Section 7): how much farther would the CURRENT estimator go with a perfect state at the loss
(e2oi5, O-init) and with the future wind as well (e2of5, O-full)? Dev range and mechanics only: never a paper number, it decides no flyer.

  python3 -I c0_eval.py --flights c0d_flights.csv --features c0d_features.csv --segments ../../analysis/staged/env/V5_dev_segments.csv [--tests-green] [--out r.txt]

Two measures, both paired per segment, day-cluster bootstrap:
  L*  the true distance from the entry until the error first exceeds W/2 (export L20 / L50; a censored value is a lower bound): Hodges-Lehmann of the log ratio;
  S   the distance flown at equal safety when the flyer stops by its OWN bound times one scale c (chosen on the other day fold, as V5): the measure of the paper's ratios.
Exit code: 0 mechanics PASS, 1 FAIL (no ratio printed), 2 INCOMPLETE. Reuses v5_eval (segments, folds, cross-fit, bootstrap), dg2_eval, s78_eval, s5_eval unchanged.
"""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dg2_eval as E2  # noqa: E402
import dg_eval as D  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402
import v5_eval as V5  # noqa: E402

OURS, OI, OF = 'e2cm5', 'e2oi5', 'e2of5'
IAE, VB, PX4 = 'iaer1005', 'vb5', 'e0p_def'
REAL = (OURS, IAE, VB, PX4)
ORACLES = (OI, OF)
FLYERS = REAL + ORACLES                             # the order of checks/s5_check.m, tag c0d
N_SEG = V5.N_SEG
N_EXPECTED = N_SEG * len(FLYERS)                    # 834
T_READ_MAX = 0.2                                    # CHECK: [s] one GNSS period (5 Hz): the read is at the first fix epoch without a fix after the entry
E_READ_MAX = 1e-6                                   # CHECK: [m, m/s, rad, m/s] errors at the read and of the written wind (C0_criteria.md M2, M3)
M5_REL = 1e-9                                       # CHECK: relative round-off between runner machines, GH_criteria.md rule GH-ID (C0_criteria.md Section 8, user 2026-12-22)
ENTRY_MIN = 0.95                                    # CHECK: share of segments entered by the oracles (as V5 M9)
CEN_LABEL = 0.20                                    # CHECK: more censored oracle flights than this: the ratio is labelled a lower bound
TIGHT, ROOM_B, ROOM_B_LO, ROOM_C, NEAR, FW4, FW2 = 2.0, 2.0, 1.5, 3.0, 1.15, 4.0, 2.0   # CHECK: C0_criteria.md Section 4, unchanged
REPS, SEED = 2000, 20261222                         # CHECK: bootstrap of L*
STR_COLS = tuple(V5.STR_COLS)
REQ = ('t_entry', 't_loss', 't_regain', 'law_sig', 'law_T', 'law_q', 'e_first', 'strap_flag', 'tilt_max', 'oracle_present', 'oracle_n_read', 'oracle_t_read',
       'oracle_n_future', 'oracle_n_out', 'oracle_e_p', 'oracle_e_v', 'oracle_e_att', 'oracle_dw', 'oracle_ew_post')


def numeric(fl):
    fl = fl.copy()
    for c in fl.columns:
        if c not in STR_COLS:
            fl[c] = S5._num(fl[c])
    for c in ('nonentry_class', 'mode'):
        fl[c] = fl[c].fillna('').astype(str)
    return fl


def mechanics(fl, ft, tests_green, tag='c0d', REAL=REAL, INIT=(OI,), FULL=(OF,)):
    """tag, real flyers, O-init flyers, O-full flyers: the defaults are the run c0d; c0e_eval.py passes the repaired family (Section 9)."""
    ORACLES = tuple(INIT) + tuple(FULL)
    FLYERS = tuple(REAL) + ORACLES
    N_EXPECTED = N_SEG * len(FLYERS)
    rep = S5.Report()

    def add(name, ok, msg):
        rep.add(name, S5.PASS if ok else S5.FAIL, msg)
    miss = [c for c in REQ if c not in fl.columns]
    if miss:
        rep.add('M0c', S5.NOT_EVAL, f'flights table lacks {miss}')
        return rep
    fl = numeric(fl)
    want = {(s, f) for s in V5.V5_SEEDS for f in FLYERS}
    got = list(zip(fl.seed.astype(int), fl.flyer.astype(str)))
    add('M0', len(got) == N_EXPECTED and set(got) == want and (fl.tag.astype(str) == tag).all(), f'{len(got)} rows for {N_EXPECTED} expected flights')
    ok1 = (fl.exists == 1) & (fl.readable == 1) & (fl.log_finite == 1) & (fl.cfg_sim_n == 0) & (fl.nonentry_class != 'unknown')
    add('M1', ok1.all(), f'complete, readable, finite log, no setup override: {int(ok1.sum())} of {len(fl)}; non-entries ' + str({f: int(((fl.flyer == f) & (fl.entered != 1)).sum()) for f in FLYERS}))
    o, r = fl[fl.flyer.isin(ORACLES)], fl[fl.flyer.isin(REAL)]
    oe = o[o.entered == 1]
    dt = oe.oracle_t_read - oe.t_entry
    err = oe[['oracle_e_p', 'oracle_e_v', 'oracle_e_att', 'oracle_dw']]
    m2 = (oe.oracle_n_read == 1) & (dt > 0) & (dt <= T_READ_MAX + 1e-9) & err.notna().all(axis=1) & (err <= E_READ_MAX).all(axis=1)
    add('M2', len(oe) > 0 and m2.all(), f'one read within one GNSS period of the entry, state and wind errors at it <= {E_READ_MAX:g}: {int(m2.sum())} of {len(oe)} entered oracle flights')
    i, f = oe[oe.flyer.isin(INIT)], oe[oe.flyer.isin(FULL)]
    m3i, m3f = i.oracle_n_future == 0, (f.oracle_n_future == f.oracle_n_out) & (f.oracle_n_out > 0) & (f.oracle_ew_post <= E_READ_MAX)
    add('M3', set(i.flyer) == set(INIT) and set(f.flyer) == set(FULL) and m3i.all() and m3f.all(), f'O-init read no future wind on {int(m3i.sum())} of {len(i)}; O-full wrote it on every outage step on {int(m3f.sum())} of {len(f)}')
    m4 = (r.oracle_present == 0) & (r['mode'] == 'flyer')
    m4o = (o.oracle_present == 1) & (o['mode'] == 'oracle')
    add('M4', m4.all() and m4o.all(), f'real flights without the oracle block {int(m4.sum())} of {len(r)}; oracle flights labelled {int(m4o.sum())} of {len(o)}')
    # M5 the oracles ARE e2cm5 until the read: same entry and same times exactly; first-loss error and identified law within M5_REL (other runner machine)
    exact = ['entered', 't_loss', 't_regain', 't_entry', 'strap_flag']
    rel = ['e_first', 'law_sig', 'law_T', 'law_q']
    cols = exact + rel
    a = fl[fl.flyer == OURS].set_index('seed')[cols].sort_index()
    bad = []
    for g in ORACLES:
        b = fl[fl.flyer == g].set_index('seed')[cols].sort_index()
        if not a.index.equals(b.index):
            bad.append(f'{g}: other seeds')
            continue
        eq = (a == b) | (a.isna() & b.isna())
        eq[rel] |= (a[rel] - b[rel]).abs() <= M5_REL * np.maximum(a[rel].abs(), b[rel].abs())
        same = eq.all(axis=1)
        bad += [f'{g}:{int(s)}' for s in a.index[~same]]
    add('M5', not bad and (a.strap_flag == 1).all(), f'the oracles equal {OURS} until the entry (entry and times exactly; first-loss error and law within relative {M5_REL:g}; strapdown base)' + (f' -> {bad[:6]}' if bad else ''))
    ent = {g: float((fl[fl.flyer == g].entered == 1).mean()) for g in ORACLES}
    add('M6', all(v >= ENTRY_MIN for v in ent.values()) and (fl.wall <= S5.WALL_MAX).all() and (fl.tilt_max <= V5.TILT_MAX).all(),
        f'entered share {ent} (>= {ENTRY_MIN}); wall <= {S5.WALL_MAX:g} s, tilt below the horizontal; median wall per oracle flight {o.wall.median():.0f} s')
    en = set(zip(fl.seed[fl.entered == 1].astype(int), fl.flyer[fl.entered == 1]))
    k = list(zip(ft.seed.astype(int), ft.flyer.astype(str)))
    add('M7', set(k) == en and len(k) == len(en) and ft[['L20', 'L50', 'cen20', 'cen50']].notna().all().all(), f'export rows {len(k)} for {len(en)} entered flights, L* finite')
    if tests_green:
        add('M8', True, 'workflow tests green on the run commit (--tests-green)')
    else:
        rep.add('M8', S5.NOT_EVAL, 'pass --tests-green once the workflow tests is seen green on the run commit')
    return rep


# ---------------------------------------------------------------- L*
def hl(d):
    """Hodges-Lehmann: the median of the Walsh averages (i <= j)."""
    i, j = np.triu_indices(len(d))
    return float(np.median((d[i] + d[j]) / 2))


def lstar(ft, seg, w):
    """-> ({flyer: L per segment, NaN = no export row}, {flyer: censored share of its entered flights})"""
    L, C = {}, {}
    for f in FLYERS:
        d = ft[ft.flyer == f].set_index('seed').reindex(seg.seed.to_numpy())
        L[f], C[f] = d[f'L{w}'].to_numpy(float), float(np.nanmean(d[f'cen{w}'].to_numpy(float)))
    return L, C


def ratio_l(a, b, codes, reps=REPS):
    """exp(HL of log(a / b)) on the pairs with both finite and positive, 95 % day-cluster bootstrap interval, number of pairs."""
    k = np.flatnonzero(np.isfinite(a) & np.isfinite(b) & (a > 0) & (b > 0))
    d, g = np.log(a[k] / b[k]), codes[k]
    days = [np.flatnonzero(g == u) for u in np.unique(g)]
    rng = np.random.default_rng(SEED)
    x = [hl(d[np.concatenate([days[i] for i in rng.integers(0, len(days), len(days))])]) for _ in range(reps)]
    lo, hi = np.percentile(x, [2.5, 97.5])
    return float(np.exp(hl(d))), float(np.exp(lo)), float(np.exp(hi)), len(k)


def label_room(r):
    if r[0] >= ROOM_C:
        return 'ROOM-C'
    if r[0] >= ROOM_B and r[1] > ROOM_B_LO:
        return 'ROOM-B'
    return 'TIGHT' if r[2] < TIGHT else 'UNRESOLVED'


def label_fw(r):
    return 'FW-4' if r[1] >= FW4 else 'FW-2' if r[1] >= FW2 else 'FW-0'


def report(ft, seg, reps=REPS):
    out, T = [], {}
    codes, cls = S78.day_codes(seg), seg['class'].astype(str).to_numpy()
    for w in (20, 50):
        L, C = lstar(ft, seg, w)
        med = {f: float(np.nanmedian(L[f])) for f in FLYERS}
        best = max(REAL, key=lambda f: med[f])
        out.append(f'L* W {w}: median m ' + ', '.join(f'{f} {med[f]:.0f} (cens {100 * C[f]:.0f} %)' for f in FLYERS) + f'; best real flyer {best}')
        for nm, a, b in (('R1 O-init / best real', OI, best), ('R2 O-init / ours', OI, OURS), ('RI O-init / IAE', OI, IAE), ('RE ours / IAE', OURS, IAE), ('RF O-full / O-init', OF, OI)):
            r = ratio_l(L[a], L[b], codes, reps)
            tag = {'R1': label_room(r), 'RF': label_fw(r), 'R2': 'NEAR' if r[2] < NEAR else 'not NEAR'}.get(nm[:2], '')
            tag += ' (lower bound: censored)' if a in ORACLES and C[a] > CEN_LABEL else ''
            T[(w, nm[:2])] = r + (tag,)
            by = '; '.join(f'{k} {np.exp(hl(np.log((L[a] / L[b])[m]))):.2f}' for k in ('light', 'moderate', 'strong') if (m := (cls == k) & np.isfinite(L[a] / L[b])).any())
            out.append(f'  {nm}: {r[0]:.3f} [{r[1]:.3f}, {r[2]:.3f}] n {r[3]} {tag} | {by}')
    fds = {f: S78.FlyerData(ft, seg, f) for f in FLYERS}
    folds = V5.fold_ids(seg)
    rows = [np.flatnonzero(folds == k) for k in range(V5.K_FOLDS)]
    pairs = [(OURS, IAE), (OI, IAE), (OI, OURS), (OF, OI)]
    for w in (20, 50):
        cf = V5.cross(fds, rows, w)
        bt = V5.bootstrap(fds, codes, folds, pairs, w, reps)
        out.append(f'S W {w} (own bound x one c, cross-fitted; 90 % interval): mean m / lost ' + ', '.join(
            f'{f} {E2.pooled(cf, f) / len(seg):.0f} / {int(cf[f]["L"].sum())}' + (' INFEASIBLE' if any(cf[f]['inf']) else '') for f in FLYERS))
        for p in pairs:
            lo, hi, _ = D.interval(bt[p])
            T[(w, 'S', p)] = (E2.ratio(cf, *p), lo, hi)
            out.append(f'  {p[0]} / {p[1]}: {E2.ratio(cf, *p):.3f} [{lo:.3f}, {hi:.3f}]')
        g, h = np.log(E2.ratio(cf, OURS, IAE)), np.log(E2.ratio(cf, OI, IAE))
        T[(w, 'share')] = float(g / h) if h > 0 else np.nan
        out.append(f'  share of the possible gain over IAE that ours already has (log scale): {T[(w, "share")]:.2f}')
    return out, T


def main(argv=None):
    ap = argparse.ArgumentParser()
    for a in ('--flights', '--features', '--segments'):
        ap.add_argument(a, required=True)
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    seg = V5.load_segments(a.segments)
    fl, ft = pd.read_csv(a.flights), S78.load_features([a.features])
    rep = mechanics(fl, ft, a.tests_green)
    v = rep.verdict()
    out = [f'{r[0]} {r[1]}: {r[2]}' for r in rep.rows] + [f'C0 dev mechanics: {v}']
    out += report(ft, seg)[0] if v == 'PASS' else ['no ratio is printed unless the mechanics pass']
    txt = '\n'.join(out)
    print(txt)
    if a.out:
        open(a.out, 'w').write(txt + '\n')
    return dict(PASS=0, FAIL=1, INCOMPLETE=2)[v]


if __name__ == '__main__':
    sys.exit(main())
