"""Stage DG (dev gate) evaluator: analysis/staged/env/DG_dev_criteria.md, exactly as written there. Go / no-go for development only:
does E2 itself (e2cm2, the E2 v2 base with GNSS velocity) fly farther than PX4 at equal safety on the 60 S6 dev segments?
Never a paper result: these segments were seen in S6 and shaped the v2 base.

  python3 -I dg_eval.py --flights dg_flights.csv --features dg_features.csv --segments ../../analysis/staged/env/DG_dev_segments.csv \
        [--tests-green] [--out report.txt]

--flights   one row per EXPECTED (seed, flyer), written by checks/s5_check.m for tag 'dg' (same layout as the S5 / S6 flights table plus the
            columns vel_fused and, optionally, v_first: see DG_dev_criteria.md Section 9)
--features  P3N_EXPORT table (dref 'entry'; ds20_1 .. ds20_40, dg20_1 .. dg20_40, same for W 50, cls, L20, nees60, nees3_60, alt_err)
--segments  seed, source, day, class, half of the 60 S6 segments (committed with the criteria; the evaluator re-derives half from the rule)
--tests-green  C4a / C4b (the truth-isolation unit tests) are green on the run commit; without it the verdict is INCOMPLETE, never PASS.

The estimator never reads truth is a MECHANISM check here (M3). Every constant marked CHECK was fixed in the criteria before any flight; none is
changed after a number is seen. Exit code: 0 PASS, 1 FAIL, 2 INCOMPLETE, 3 VOID (a mechanism check failed: the gate says nothing).
Reuses s5_eval (thresholds, Report, table helpers) and s78_eval (FlyerData, the 40-column stop-scale grid, loaders) by import.
Python 3, numpy / pandas / scipy; run with python3 -I.
"""
import argparse
import hashlib
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402

# ---- flyers (DG_dev_criteria.md Section 2) ----
OURS, ABL = 'e2cm2', 'e0cm2'
V2 = ('e2cm2', 'e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2')   # SOURCE: config/p3n_flyers.m (E2 v2 base: GNSS velocity fused)
PX4 = ('e0p', 'e0p_def')                                                             # PX4 EKF2 port, drag on / shipped default (drag off)
FLYERS = V2 + PX4
GATE_REF = ('e0p_def', 'e0p')                                                        # the gates: E2 against PX4 drag-off and PX4 drag-on
SECONDARY = ('e0cm2', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p_def', 'e0p')   # logged comparisons with OURS, never gates
S6_SEEDS = (92652, 92654, 92656, 92659, 92661, 92664, 92666, 92668, 92671, 92673, 92676, 92678, 92681, 92683, 92685, 92687, 92690, 92693, 92695, 92698,
            92703, 92705, 92708, 92710, 92712, 92716, 92718, 92720, 92724, 92726, 92728, 92730, 92733, 92736, 92737, 92742, 92743, 92745, 92748, 92704,
            92752, 92755, 92757, 92760, 92762, 92766, 92767, 92769, 92771, 92777, 92781, 92783, 92784, 92785, 92790, 92791, 92794, 92796, 92798, 92799)  # SOURCE: experiments/p2/s6_seeds.m
FORBIDDEN_SEEDS = ((93201, 93800), (94001, 94600))   # CHECK: the S8 test and S7 calibration blocks: refused outright
N_EXPECTED = len(S6_SEEDS) * len(FLYERS)             # 600

# ---- the rule (CHECK, fixed before any DG flight) ----
W = S78.W_MAIN                  # 20: corridor width [m] (+-10 m)
CF, I_C1 = S78.CF, S78.I_C1     # the 40 stop scales 0.1:0.1:4 and the index of c = 1
LOST_MAX = 0.05                 # CHECK: lost rate allowed on the selection half (<= floor(0.05 n)) and pooled over the judged segments (<= floor(0.05 n))
RATIO_MIN = 1.00                # CHECK: the paired ratio and its 90 % lower bound must exceed this
BOOT_LOWER_PCT = 5.0            # CHECK: lower end of the two-sided 90 % percentile interval (= a one-sided 95 % bound; the stricter reading of '90 % lower bound')
BOOT_UPPER_PCT = 95.0           # CHECK: logged upper end of that 90 % interval
BOOT_REPS = S78.BOOT_REPS       # CHECK: 2000
BOOT_SEED = S78.BOOT_SEED       # NUMERIC: bootstrap RNG, not a flight seed
BOOT_INVALID_MAX = 0.01         # CHECK: more than this share of bootstrap replicates with a zero denominator: the interval is not evaluable (fails)
HALF_TAG = 'dg-half'            # CHECK: salt of the half split (DG_dev_criteria.md Section 4)
TIE_TOL = 1e-9                  # NUMERIC: [m] mean safe distances closer than this are equal; the smaller c wins
UNEQUAL_PP = S78.UNEQUAL_PP     # CHECK: logged flag when the lost rates of OURS and a reference differ by more than this on the judged halves


# ---------------------------------------------------------------- the split and the selection
def in_half_a(source, day):
    """True = half A: SHA-256 of '<source>|<day>|dg-half' read as an integer is even (whole measurement days)."""
    return int(hashlib.sha256(f'{source}|{day}|{HALF_TAG}'.encode()).hexdigest(), 16) % 2 == 0


def half_mask(seg):
    return np.array([in_half_a(s, d) for s, d in zip(seg.source.astype(str), seg.day.astype(str))])


def select_idx(fd, rows, w=W):
    """c chosen on the segments `rows` (index array, repeats allowed): the grid index with the LARGEST mean safe distance among the c with
    lost <= floor(LOST_MAX n). Ties go to the smaller c. If no c reaches that, the target is INFEASIBLE (flagged): the c with the fewest lost
    (ties: the largest mean safe distance, then the smaller c). -> (index, infeasible)"""
    rows = np.asarray(rows, int)
    n = len(rows)
    a = int(np.floor(LOST_MAX * n + 1e-9))
    cnt = fd.lost[w][rows].sum(axis=0)
    ms = fd.S[w][rows].mean(axis=0)
    ok = np.where(cnt <= a)[0]
    infeasible = len(ok) == 0
    if infeasible:
        ok = np.where(cnt == cnt.min())[0]
    m = ms[ok]
    return int(ok[np.flatnonzero(m >= m.max() - TIE_TOL)[0]]), bool(infeasible)


def crossfit(fds, ia, ib, w=W):
    """Choose each flyer's c on A and judge it on B, and the reverse. -> {flyer: dict(cA, cB, infA, infB, SA, LA, SB, LB)}; SB = safe distances
    on the B rows at the c chosen on A, SA = on the A rows at the c chosen on B (arrays aligned with ib / ia)."""
    out = {}
    for f, fd in fds.items():
        ca, inf_a = select_idx(fd, ia, w)
        cb, inf_b = select_idx(fd, ib, w)
        out[f] = dict(cA=ca, cB=cb, infA=inf_a, infB=inf_b, SB=fd.S[w][ib, ca], LB=fd.lost[w][ib, ca], SA=fd.S[w][ia, cb], LA=fd.lost[w][ia, cb])
    return out


def pooled(cf, f):
    return float(cf[f]['SA'].sum() + cf[f]['SB'].sum())


def ratio(cf, num, den):
    d = pooled(cf, den)
    return pooled(cf, num) / d if d > 0 else np.nan


def per_segment(cf, f, n, ia, ib):
    """Safe distance and lost flag of flyer f for each of the n segments at its cross-fitted c (each segment is judged once)."""
    s, l = np.empty(n), np.empty(n, bool)
    s[ib], l[ib] = cf[f]['SB'], cf[f]['LB']
    s[ia], l[ia] = cf[f]['SA'], cf[f]['LA']
    return s, l


def day_lists(codes, mask):
    """Segment index arrays of the days inside `mask` (one array per day)."""
    idx = np.flatnonzero(mask)
    return [idx[codes[idx] == c] for c in np.unique(codes[idx])]


def bootstrap(fds, codes, mask_a, pairs, w=W, reps=BOOT_REPS, seed=BOOT_SEED):
    """Day-cluster bootstrap INCLUDING the choice of c: the days of A and of B are resampled separately (with replacement, same number of days),
    c is re-chosen on each resampled half and judged on the other, the pooled ratio is formed. pairs: [(num, den)]. -> {pair: array of ratios}, invalid count."""
    da, db = day_lists(codes, mask_a), day_lists(codes, ~mask_a)
    rng = np.random.default_rng(seed)
    res = {p: np.full(reps, np.nan) for p in pairs}
    for r in range(reps):
        ia = np.concatenate([da[j] for j in rng.integers(0, len(da), len(da))])
        ib = np.concatenate([db[j] for j in rng.integers(0, len(db), len(db))])
        cf = crossfit(fds, ia, ib, w)
        for p in pairs:
            res[p][r] = ratio(cf, p[0], p[1])
    return res


def interval(x):
    """-> (lower 5th pct, upper 95th pct, number of invalid replicates)."""
    ok = np.isfinite(x)
    if not ok.any():
        return np.nan, np.nan, int((~ok).sum())
    return float(np.percentile(x[ok], BOOT_LOWER_PCT)), float(np.percentile(x[ok], BOOT_UPPER_PCT)), int((~ok).sum())


# ---------------------------------------------------------------- inputs
def load_segments(path):
    """The committed segments file; refuses anything but the 60 S6 seeds and a `half` column that differs from the rule."""
    seg = S78.load_segments(path)
    return check_segments(seg)


def check_segments(seg):
    seeds = tuple(int(s) for s in seg.seed)
    for lo, hi in FORBIDDEN_SEEDS:
        if any(lo <= s <= hi for s in seeds):
            raise ValueError(f'seeds in the forbidden block {lo}-{hi}: the DG gate uses the S6 dev segments only')
    if sorted(seeds) != sorted(S6_SEEDS):
        raise ValueError('the segments file is not exactly the 60 S6 dev seeds (experiments/p2/s6_seeds.m)')
    if 'half' in seg.columns:
        mine = np.where(half_mask(seg), 'A', 'B')
        if (seg.half.astype(str).to_numpy() != mine).any():
            raise ValueError('the half column differs from the SHA-256 rule')
    return seg


# ---------------------------------------------------------------- mechanism checks (a FAIL voids the gate)
REQ_FLIGHT_COLS = ('tag', 'seed', 'flyer', 'exists', 'readable', 'log_finite', 'entered', 'nonentry_class', 'mode', 'cfg_sim_n', 'wall', 't_loss',
                   't_det', 't_regain', 't_f8', 't_runup', 't_entry', 'n_loops', 'e_first', 'law_present', 'law_sig', 'law_T', 'law_q', 'n_law_app',
                   'c3a_err', 'c3_move', 'vel_fused')
STR_COLS = ('tag', 'flyer', 'nonentry_class', 'last_event', 'mode', 'commit')


def mechanics(fl, ft, tests_green):
    rep = S5.Report()
    miss = [c for c in REQ_FLIGHT_COLS if c not in fl.columns]
    if miss:
        rep.add('M0c', S5.NOT_EVAL, f'flights table lacks required columns {miss} (DG_dev_criteria.md Section 9): INCOMPLETE')
        return rep
    fl = fl.copy()
    for c in fl.columns:
        if c not in STR_COLS:
            fl[c] = S5._num(fl[c])
    fl['nonentry_class'] = fl['nonentry_class'].fillna('').astype(str)
    fl['mode'] = fl['mode'].fillna('').astype(str)
    ok_set = (len(fl) == N_EXPECTED and set(fl.flyer) == set(FLYERS) and fl.groupby('flyer').size().eq(len(S6_SEEDS)).all()
              and not fl.duplicated(['seed', 'flyer']).any() and set(fl.seed.astype(int)) == set(S6_SEEDS) and (fl.tag.astype(str) == 'dg').all())
    rep.add('M0', S5.PASS if ok_set else S5.FAIL, f'{len(fl)} rows for {N_EXPECTED} expected flights (60 S6 segments x {len(FLYERS)} flyers, tag dg)')
    have = (fl.exists == 1) & (fl.readable == 1)
    R = fl[have]
    # M1 completion: every flight finishes with a file and a finite log; a non-entry has a known class (it then counts as LOST for the flyer)
    bad = fl[~have | (fl.log_finite != 1)]
    unknown = fl[have & (fl.entered != 1) & (fl.nonentry_class == 'unknown')]
    non = R[R.entered != 1]
    per = {f: int((non.flyer == f).sum()) for f in FLYERS}
    rep.add('M1', S5.PASS if len(bad) == 0 and len(unknown) == 0 else S5.FAIL,
            f'failed flights {len(bad)} (no file / unreadable / non-finite log) + non-entries of unknown class {len(unknown)}; clean non-entries (counted LOST at every c) '
            f'per flyer {per}' + ('' if len(bad) + len(unknown) == 0 else ' -> ' + S5._list(pd.concat([bad, unknown]).drop_duplicates())))
    # M2 export rows: one finite row for every entered flight and no row without an entered flight
    E = R[R.entered == 1]
    ftn = ft.copy()
    cols = [f'ds{w}_{i + 1}' for w in S78.WV for i in range(len(CF))] + [f'dg{w}_{i + 1}' for w in S78.WV for i in range(len(CF))]
    have_cols = all(c in ftn.columns for c in cols)
    if have_cols:
        for c in cols:
            ftn[c] = S5._num(ftn[c])
        full = ftn[cols].notna().all(axis=1)
        k_ft = set(zip(ftn.seed.astype(int), ftn.flyer.astype(str)))
        k_en = set(zip(E.seed.astype(int), E.flyer.astype(str)))
        okx = (k_ft == k_en) and bool(full.all()) and not ftn.duplicated(['seed', 'flyer']).any()
        rep.add('M2', S5.PASS if okx else S5.FAIL, f'export rows {len(ftn)} for {len(E)} entered flights, every ds / dg column of W 20 and W 50 finite on {int(full.sum())} rows'
                + ('' if okx else f'; missing rows {sorted(k_en - k_ft)[:6]}, extra rows {sorted(k_ft - k_en)[:6]}'))
    else:
        rep.add('M2', S5.FAIL, f'the export lacks ds / dg columns of the 40-scale grid (CF = 0.1:0.1:4)')
    # M3 the estimator never reads truth: the isolation tests are green on the run commit, and every flight ran as a flyer with no simulated sensor override
    m3 = have & (fl['mode'] == 'flyer') & (fl.cfg_sim_n == 0)
    if not tests_green:
        rep.add('M3', S5.NOT_EVAL, f'C4a / C4b (truth isolation) are decided by workflow `tests` on the run commit; pass --tests-green once seen; '
                f'C4c part: mode flyer and cfg.sim empty on {int(m3[have].sum())} of {int(have.sum())} flights')
    else:
        rep.add('M3', S5.PASS if m3[have].all() and have.any() else S5.FAIL,
                f'C4a / C4b green on the run commit (--tests-green); mode flyer and cfg.sim empty on {int(m3[have].sum())} of {int(have.sum())} flights'
                + ('' if m3[have].all() else ' -> ' + S5._list(fl[have & ~m3])))
    # M4 the E2 law is updated in flight on EVERY e2cm2 flight; e0cm2 identifies the law but never applies it; nobody else has a law
    e2 = fl[fl.flyer == OURS]
    m4a = (e2.readable == 1) & (e2.law_present == 1) & e2.law_sig.gt(0) & e2.law_T.gt(0) & e2.law_q.ge(0) & e2.n_law_app.ge(1) \
        & S5._rel_ok(e2.c3a_err) & e2.c3_move.gt(S5.MOVE_TOL)
    # amended 2026-12-14 before any DG flight: P3N_LOG writes the law at the entry only (p3n_advance.m:104), so a clean non-entry has no
    # law fields; such a flight is lost at every c already (M1, G2), and M4a is judged on the entered flights
    m4a = m4a | ((e2.readable == 1) & (e2.entered == 0))
    rep.add('M4a', S5.PASS if m4a.all() and len(e2) == len(S6_SEEDS) else S5.FAIL,
            f'{OURS}: law finite and positive, >= 1 update applied, em = law (rel <= {S5.REL_TOL:g}), moved from build > {S5.MOVE_TOL:g} on {int(m4a.sum())} of {len(e2)} flights '
            f'(every entered flight; clean non-entries exempt, counted lost)' + ('' if m4a.all() else ' -> ' + S5._list(e2[~m4a])))
    a0 = fl[fl.flyer == ABL]
    m4b = (a0.readable == 1) & (a0.law_present == 1) & a0.law_sig.notna() & a0.law_T.notna() & a0.law_q.notna() & S5._rel_ok(a0.c3_move)
    m4b = m4b | ((a0.readable == 1) & (a0.entered == 0))   # as M4a: the law is logged at the entry only (amended before any DG flight)
    oth = fl[~fl.flyer.isin((OURS, ABL))]
    m4c = (oth.readable == 1) & (oth.law_present == 0)
    rep.add('M4b', S5.PASS if m4b.all() and m4c.all() and len(a0) and len(oth) else S5.FAIL,
            f'{ABL}: law identified, never applied (em equals the build values) on {int(m4b.sum())} of {len(a0)}; the other 8 flyers carry no law on {int(m4c.sum())} of {len(oth)}'
            + ('' if m4b.all() and m4c.all() else ' -> ' + S5._list(pd.concat([a0[~m4b], oth[~m4c]]))))
    # M5 the v2 base really fused the GNSS velocity on the 8 v2 flyers, and PX4 is the unchanged port
    v2 = fl[fl.flyer.isin(V2)]
    px = fl[fl.flyer.isin(PX4)]
    m5 = (v2.readable == 1) & (v2.vel_fused == 1)
    m5b = (px.readable == 1) & (px.vel_fused == 0)
    rep.add('M5', S5.PASS if m5.all() and m5b.all() and len(v2) and len(px) else S5.FAIL,
            f'GNSS velocity fused (vel_fused = 1) on {int(m5.sum())} of {len(v2)} v2-flyer flights; vel_fused = 0 on {int(m5b.sum())} of {len(px)} PX4 flights'
            + ('' if m5.all() and m5b.all() else ' -> ' + S5._list(pd.concat([v2[~m5], px[~m5b]]))))
    # M6 sanity, the S5 / S6 constants: event order, loops, first-loss error, vertical, wall
    chain = ['t_loss', 't_det', 't_regain', 't_f8', 't_runup', 't_entry']
    inc = pd.Series(True, index=E.index)
    for u, v in zip(chain[:-1], chain[1:]):
        inc &= E[u].notna() & E[v].notna() & ((E[u] <= E[v]) if (u, v) == ('t_loss', 't_det') else (E[u] < E[v]))
    ev_ok = inc & (E.n_loops == S5.N_LOOPS)
    med = float(R.e_first.dropna().median()) if R.e_first.notna().any() else float('nan')
    alt = S5._num(ftn['alt_err']) if 'alt_err' in ftn.columns else pd.Series([np.nan])
    alt_ok = alt.notna().all() and (alt <= S5.ALT_ERR_MAX).all() and len(alt) > 0
    wall_ok = R.wall.notna().all() and (R.wall <= S5.WALL_MAX).all() and len(R) > 0
    m6 = bool(ev_ok.all() and len(E) and med <= S5.E_FIRST_MEDIAN_MAX and alt_ok and wall_ok)
    rep.add('M6', S5.PASS if m6 else S5.FAIL,
            f'events ordered and {S5.N_LOOPS} loops on {int(ev_ok.sum())} of {len(E)} entered flights; median error at the first loss {med:.3g} m (<= {S5.E_FIRST_MEDIAN_MAX:g}); '
            f'alt_err <= {S5.ALT_ERR_MAX:g} m on {int((alt <= S5.ALT_ERR_MAX).sum())} of {len(alt)} rows (max {alt.max():.3g}); wall <= {S5.WALL_MAX:g} s on '
            f'{int((R.wall <= S5.WALL_MAX).sum())} of {len(R)}' + ('' if m6 else ' -> ' + S5._list(E[~ev_ok])))
    return rep


# ---------------------------------------------------------------- the gate
def gate(fds, seg, w=W, reps=BOOT_REPS):
    """The pre-registered rule. -> dict with the cross-fit, the two reference comparisons, the lost-rate gate and every logged number."""
    n = len(seg)
    codes = S78.day_codes(seg)
    ma = half_mask(seg)
    ia, ib = np.flatnonzero(ma), np.flatnonzero(~ma)
    cf = crossfit(fds, ia, ib, w)
    pairs = [(OURS, f) for f in SECONDARY]
    boot = bootstrap(fds, codes, ma, pairs, w, reps)
    out = dict(n=n, nA=len(ia), nB=len(ib), daysA=len(np.unique(codes[ia])), daysB=len(np.unique(codes[ib])), cf=cf, cmp={}, ia=ia, ib=ib, codes=codes)
    for p in pairs:
        lo, hi, inv = interval(boot[p])
        pt = ratio(cf, *p)
        out['cmp'][p[1]] = dict(R=pt, lo=lo, hi=hi, invalid=inv, label=('WIN' if lo > RATIO_MIN else ('LOSE' if hi < 1.0 else 'PAR')) if np.isfinite(lo) else 'n/a')
    lostA = float(cf[OURS]['LA'].mean())      # judged half A: c chosen on B
    lostB = float(cf[OURS]['LB'].mean())
    out['lost_halves'] = (lostA, lostB)
    rows = {}
    for r in GATE_REF:
        c = out['cmp'][r]
        rows[r] = bool(np.isfinite(c['R']) and np.isfinite(c['lo']) and c['R'] > RATIO_MIN and c['lo'] > RATIO_MIN and c['invalid'] <= BOOT_INVALID_MAX * reps)
    out['G1'], out['G3'] = rows['e0p_def'], rows['e0p']
    # G2 pooled over the 60 judged segments (director 2026-12-14, before any DG flight, Q1 of DG_dev_criteria.md): <= floor(0.05 n) lost
    nl = int(round(lostA * len(ia))) + int(round(lostB * len(ib)))
    out['lost_pooled'] = (nl, n)
    out['G2'] = bool(nl <= int(np.floor(LOST_MAX * n + 1e-9)))
    out['PASS'] = out['G1'] and out['G2'] and out['G3']
    return out


def make_fds(ft, seg):
    S78.check_columns(ft)
    fds = {}
    for f in FLYERS:       # a flyer with no entered flight reads as all non-entry = lost at every c
        fds[f] = S78.FlyerData(ft, seg, f)
    return fds


def report_lines(fds, seg, ft, fl, g):
    L = []
    n = g['n']
    cf = g['cf']
    L.append(f'Gate DG at W {W}: {n} S6 dev segments ({g["nA"]} in half A on {g["daysA"]} days, {g["nB"]} in half B on {g["daysB"]} days); bootstrap {BOOT_REPS} replicates, c re-chosen inside each replicate')
    L.append('Cross-fitted c (chosen on the other half; INFEASIBLE = no c on the grid had lost <= 5 % on the selection half): flyer: c(A) c(B)')
    for f in FLYERS:
        L.append(f'  {f}: {CF[cf[f]["cA"]]:.1f}{" INFEASIBLE" if cf[f]["infA"] else ""}  {CF[cf[f]["cB"]]:.1f}{" INFEASIBLE" if cf[f]["infB"] else ""}; '
                 f'judged mean S {pooled(cf, f) / n:.2f} m, lost {int(cf[f]["LA"].sum() + cf[f]["LB"].sum())} of {n}')
    la, lb = g['lost_halves']
    for r, gid in (('e0p_def', 'G1'), ('e0p', 'G3')):
        c = g['cmp'][r]
        L.append(f'{gid} {OURS} / {r}: R = {c["R"]:.3f}, 90 % interval [{c["lo"]:.3f}, {c["hi"]:.3f}] (rule: R > {RATIO_MIN:.2f} and lower > {RATIO_MIN:.2f}; invalid replicates {c["invalid"]}): '
                 f'{"PASS" if g[gid] else "FAIL"}')
    L.append(f'G2 {OURS} lost on the judged segments, pooled: {g["lost_pooled"][0]} of {g["lost_pooled"][1]} (A {la:.4f}, B {lb:.4f}) (rule: <= floor({LOST_MAX:.2f} n)): '
             f'{"PASS" if g["G2"] else "FAIL"}')
    L.append('Logged secondary comparisons (never gates), R = mean S ' + OURS + ' / mean S flyer, same cross-fit, 90 % interval:')
    sa, la_ = per_segment(cf, OURS, n, g['ia'], g['ib'])
    for f in SECONDARY:
        c = g['cmp'][f]
        sf, lf = per_segment(cf, f, n, g['ia'], g['ib'])
        flag = ' unequal safety' if abs(float(lf.mean()) - float(la_.mean())) > UNEQUAL_PP else ''
        L.append(f'  vs {f}: R = {c["R"]:.3f} [{c["lo"]:.3f}, {c["hi"]:.3f}] {c["label"]}; lost {f} {lf.mean():.4f} vs {OURS} {la_.mean():.4f}{flag}')
    # leave-one-day-out of the gate ratios, c fixed at the cross-fit
    for r in GATE_REF:
        sr, _ = per_segment(cf, r, n, g['ia'], g['ib'])
        vals = [sa[g['codes'] != d].sum() / sr[g['codes'] != d].sum() for d in np.unique(g['codes']) if sr[g['codes'] != d].sum() > 0]
        L.append(f'  leave-one-day-out {OURS} / {r} (c fixed): min {min(vals):.3f} max {max(vals):.3f} over {len(vals)} days; segments with S {OURS} > S {r}: '
                 f'{int((sa > sr).sum())} of {n}')
    # by wind class
    cls = seg['class'].astype(str).to_numpy() if 'class' in seg.columns else np.array([''] * n)
    for r in GATE_REF:
        sr, lr = per_segment(cf, r, n, g['ia'], g['ib'])
        parts = []
        for k in sorted(set(cls)):
            m = cls == k
            parts.append(f'{k or "all"} R {sa[m].sum() / sr[m].sum() if sr[m].sum() > 0 else float("nan"):.3f} (n {int(m.sum())}, lost {OURS} {int(la_[m].sum())} {r} {int(lr[m].sum())})')
        L.append(f'  by wind class {OURS} / {r}: ' + '; '.join(parts))
    # sensitivity: one c per flyer on all 60 segments with the same rule (in-sample, optimistic for every flyer alike)
    allr = np.arange(n)
    ins = {f: select_idx(fds[f], allr)[0] for f in FLYERS}
    mS = {f: float(fds[f].S[W][allr, ins[f]].mean()) for f in FLYERS}
    L.append('Sensitivity (in-sample, one c per flyer on all 60 segments, same rule, optimistic): ' + '; '.join(
        f'{f} c {CF[ins[f]]:.1f} S {mS[f]:.1f} lost {int(fds[f].lost[W][allr, ins[f]].sum())}' for f in FLYERS))
    L.append('  ' + '; '.join(f'{OURS} / {r} = {mS[OURS] / mS[r]:.3f}' for r in GATE_REF if mS[r] > 0))
    # W 50 logged
    cf50 = crossfit(fds, g['ia'], g['ib'], 50)
    L.append('W 50 (logged, cross-fit, point ratios): ' + '; '.join(f'{OURS} / {r} = {ratio(cf50, OURS, r):.3f}' for r in SECONDARY))
    # distribution columns, per flyer and per wind class
    fx = ft.copy()
    for c in fx.columns:
        if c not in ('flyer', 'cls', 'vib'):
            fx[c] = S5._num(fx[c])
    L.append('Logged per flyer (all classes; median unless stated): L20 [m] / own-bound (c = 1) lost rate W 20 over the 60 segments, non-entry = lost / nees60 / nees3_60 / velocity error at the loss [m/s]:')
    fl2 = fl.copy()
    vcol = 'v_first' if 'v_first' in fl2.columns else None
    for f in FLYERS:
        x = fx[fx.flyer == f]
        own = float(fds[f].lost[W][:, I_C1].mean())
        vv = float(S5._num(fl2[(fl2.flyer == f)][vcol]).median()) if vcol else float('nan')
        vtxt = f'{vv:.3f}' if vcol and np.isfinite(vv) else 'chưa có số (no v_first column)'
        L.append(f'  {f}: L20 {x.L20.median():.1f} / own-bound lost {own:.3f} / nees60 {x.nees60.median():.3g} / nees3_60 {x.nees3_60.median():.3g} / v at loss {vtxt}')
    for k in sorted(set(cls)):
        seeds_k = set(seg.seed[cls == k])
        parts = []
        for f in FLYERS:
            x = fx[(fx.flyer == f) & fx.seed.isin(seeds_k)]
            parts.append(f'{f} L20 {x.L20.median():.0f} nees60 {x.nees60.median():.2g}')
        L.append(f'  class {k or "all"}: ' + '; '.join(parts))
    return L


def evaluate(fl, ft, seg, tests_green=False, reps=BOOT_REPS, log=print):
    """-> (verdict, info). Verdict PASS | FAIL | INCOMPLETE | VOID."""
    seg = check_segments(seg.copy())
    mech = mechanics(fl, ft, tests_green)
    for cid, st, text, req in mech.rows:
        log(f'{st:>14}  {cid:<4} {text}')
    if any(r[1] == S5.FAIL for r in mech.rows):
        log('VERDICT VOID: a mechanism check failed, the gate says nothing; no ratio is read (DG_dev_criteria.md Section 7)')
        return 'VOID', dict(mech=mech)
    if any(r[0] == 'M0c' for r in mech.rows):
        log('VERDICT INCOMPLETE: the flights table lacks columns the gate needs')
        return 'INCOMPLETE', dict(mech=mech)
    try:
        fds = make_fds(ft, seg)
    except S78.MonotoneError as e:
        log(f'VERDICT VOID: {e}')
        return 'VOID', dict(mech=mech)
    g = gate(fds, seg, W, reps)
    for line in report_lines(fds, seg, ft, fl, g):
        log(line)
    if any(r[1] == S5.NOT_EVAL for r in mech.rows):
        v = 'INCOMPLETE'
    else:
        v = 'PASS' if g['PASS'] else 'FAIL'
    log(f'VERDICT {v}' + (': go on to S7 preparation is allowed; this is a development decision, not a result' if v == 'PASS' else
                          ': hypotheses only, no re-tuning on these segments, to the user' if v == 'FAIL' else ' (the truth-isolation tests are not yet confirmed)'))
    return v, dict(mech=mech, gate=g)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--flights', required=True)
    ap.add_argument('--features', required=True)
    ap.add_argument('--segments', required=True)
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    fl = pd.read_csv(a.flights, dtype={c: str for c in STR_COLS})
    ft = pd.read_csv(a.features)
    seg = load_segments(a.segments)
    lines = []
    v, _ = evaluate(fl, ft, seg, a.tests_green, log=lambda s: (print(s), lines.append(s)))
    if a.out:
        with open(a.out, 'w') as f:
            f.write('\n'.join(lines) + '\n')
    return {'PASS': 0, 'FAIL': 1, 'INCOMPLETE': 2, 'VOID': 3}[v]


if __name__ == '__main__':
    sys.exit(main())
