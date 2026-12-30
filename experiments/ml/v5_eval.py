"""Run V5 evaluator: analysis/staged/env/V5_criteria.md, exactly as written there. Development check only (never a paper result): does E2 v5 (e2cm5, strapdown
base + the in-flight wind law) fly a longer safe distance than PX4 with drag fusion off (e0p_def) at equal safety, without losing the far-corridor lead of E2 v3
(e2cm3), on the 139 dev segments (QC- and rule-H-clean) that all earlier 3D runs already flew with older flyers?

  python3 -I v5_eval.py --flights v5_flights.csv --features v5_features.csv --segments ../../analysis/staged/env/V5_dev_segments.csv [--tests-green] [--out report.txt]

--flights   one row per EXPECTED (seed, flyer), written by checks/s5_check.m for tag 'v5' (the dg2 columns plus strap_flag)
--features  P3N_EXPORT table (dref 'entry'; ds20_1 .. ds20_40, dg20_1 .. dg20_40, the same for W 50, cls, L20, nees60, nees3_60, alt_err, law_sig, law_T, law_q)
--segments  seed, source, day, class, fold (+ prior3d, smoke) of the 139 segments (committed with the criteria; the evaluator re-derives fold from the rule)
--tests-green  C4a / C4b (the truth-isolation unit tests) are green on the run commit; without it the verdict is INCOMPLETE, never PASS.

Reuses dg_eval (the one-c selection, the interval, the day lists), dg2_eval (the K-fold one-c cross-fit, the exchangeable-null reference), s5_eval and s78_eval
(FlyerData, the 40-scale grid) by import; nothing of them is changed. Every constant marked CHECK was fixed in the criteria before any V5 flight.
Exit code: 0 PASS, 1 FAIL, 2 INCOMPLETE, 3 VOID. python3 -I; numpy / pandas / scipy.
"""
import argparse
import hashlib
import math
import os
import sys

import numpy as np
import pandas as pd
from scipy.stats import binom

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dg2_eval as E2  # noqa: E402
import dg_eval as D  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402

# ---- flyers (V5_criteria.md Section 2); the order is the order of the run request and of the flights table ----
OURS, ABL, BASE3, REF, REF2 = 'e2cm5', 'e0cm5', 'e2cm3', 'e0p_def', 'e0p'
FLYERS = (OURS, ABL, BASE3, REF, REF2)                                  # 5
PX4 = (REF, REF2)
V3FLY = (OURS, ABL, BASE3)                                              # flyers built on E2 v3's branch (fc.post.e2_v3): v3_flag = 1, v3_Tw > 0 at the entry
LAW_APPLIED = (OURS, BASE3)                                             # the E2 law is applied in the filter
STRAP = (OURS, ABL)                                                     # the strapdown base (fc.strap)
V2BASE = tuple(f for f in FLYERS if f not in PX4)                       # GNSS velocity fused (vel_fused = 1)
FORBIDDEN_SEEDS = D.FORBIDDEN_SEEDS                                     # CHECK: S8 test 93201-93800 and S7 calibration 94001-94600: refused outright
V5_SEEDS = (92651, 92652, 92653, 92654, 92655, 92656, 92657, 92658, 92659, 92660, 92661, 92662, 92663, 92664, 92665, 92666, 92667, 92668, 92669, 92670,
            92671, 92672, 92673, 92674, 92675, 92676, 92677, 92678, 92679, 92680, 92681, 92682, 92683, 92684, 92685, 92686, 92687, 92688, 92689, 92690,
            92691, 92692, 92693, 92694, 92695, 92697, 92698, 92700, 92701, 92702, 92703, 92704, 92705, 92706, 92707, 92708, 92709, 92710, 92711, 92712,
            92713, 92714, 92715, 92716, 92717, 92718, 92719, 92720, 92721, 92722, 92723, 92724, 92725, 92726, 92727, 92728, 92729, 92730, 92731, 92732,
            92733, 92734, 92735, 92736, 92737, 92738, 92739, 92740, 92741, 92742, 92743, 92744, 92745, 92746, 92747, 92748, 92749, 92750, 92751, 92752,
            92754, 92755, 92756, 92757, 92758, 92760, 92761, 92762, 92763, 92764, 92766, 92767, 92768, 92769, 92770, 92771, 92773, 92776, 92777, 92778,
            92779, 92780, 92781, 92783, 92784, 92785, 92786, 92788, 92789, 92790, 92791, 92793, 92794, 92795, 92796, 92797, 92798, 92799, 92800)   # SOURCE: experiments/p2/v5_seeds.m
N_SEG = len(V5_SEEDS)                                                   # 139
N_EXPECTED = N_SEG * len(FLYERS)                                        # 695
K_FOLDS = 2                                                             # CHECK: day-grouped cross-fit folds: two halves (choose on one, judge on the other, and the reverse)
FOLD_SALT = 'v5-fold'                                                   # CHECK: first salt of the fixed sequence that met the fold-size rule (v5_segments.py)

# ---- the rule (CHECK, fixed before any V5 flight) ----
W_MAIN, W_FAR = 20, 50                                                  # CHECK: corridor widths [m]: G1 / G3 at 20 (+-10 m), G2 at 50 (+-25 m)
CF = D.CF
LOST_MAX = D.LOST_MAX                                                   # 0.05
RATIO_MIN = D.RATIO_MIN                                                 # 1.00: the lower 90 % bound must exceed it
BOOT_REPS, BOOT_SEED, BOOT_INVALID_MAX = D.BOOT_REPS, D.BOOT_SEED, D.BOOT_INVALID_MAX
UNEQUAL_PP = D.UNEQUAL_PP
FAR_MIN = 0.95                                                          # CHECK: G2b: S(e2cm5) / S(e2cm3) at W 50, point estimate, must be >= this
FAR_TOL = 1e-12                                                         # NUMERIC: rounding allowance of the point comparison (0.95 exactly is a pass)
G3_RULE = 'binom'   # CHECK: D1 (V5_criteria.md section 11) chosen by the director before the commit and before any V5 flight: do not reject a true 5 % loss at the 5 % level (as the GG rule of DG2)
G3_ALPHA = 0.05                                                         # CHECK: the 'binom' rule's level
TILT_MAX = math.pi / 2                                                  # CHECK M10: [rad] the true tilt (acos R33) of a flight must stay below the horizontal: beyond it the vehicle has flipped
ENTRY_NONENTRY_MAX = LOST_MAX                                           # CHECK M9: non-entries of e2cm5 and e0cm5 <= floor(0.05 n) each (a new base that cannot fly the mission is a defect, not a result)
LAW_TOL = E2.FEAT_FL_TOL                                                # CHECK M11: the export prints %.6g
EXPORT_COLS = ('law_sig', 'law_T', 'law_q', 'nees60', 'L20', 'alt_err')  # required in the export
REQ_FLIGHT_COLS = D.REQ_FLIGHT_COLS + ('v3_flag', 'v3_Tw', 'strap_flag', 'tilt_max')
STR_COLS = D.STR_COLS


# ---------------------------------------------------------------- folds and segments
def fold_of(source, day):
    """Fold 0 .. K-1 of a measurement day: SHA-256 of '<source>|<day>|<FOLD_SALT>' read as an integer, mod K (whole days; V5_criteria.md Section 4)."""
    return int(hashlib.sha256(f'{source}|{day}|{FOLD_SALT}'.encode()).hexdigest(), 16) % K_FOLDS


def fold_ids(seg):
    return np.array([fold_of(s, d) for s, d in zip(seg.source.astype(str), seg.day.astype(str))])


def check_segments(seg):
    seeds = tuple(int(s) for s in seg.seed)
    for lo, hi in FORBIDDEN_SEEDS:
        if any(lo <= s <= hi for s in seeds):
            raise ValueError(f'seeds in the forbidden block {lo}-{hi}: V5 uses the dev bank only')
    if sorted(seeds) != sorted(V5_SEEDS):
        raise ValueError('the segments file is not exactly the 139 V5 seeds (experiments/p2/v5_seeds.m)')
    if 'fold' in seg.columns and (seg.fold.astype(int).to_numpy() != fold_ids(seg)).any():
        raise ValueError('the fold column differs from the SHA-256 rule')
    return seg


def load_segments(path):
    return check_segments(S78.load_segments(path))


def g3_limit(n, rule=None):
    """The most lost segments G3 allows. 'floor': floor(0.05 n) (6 of 139). 'binom': the largest t with P(X >= t + 1 | n, 0.05) >= alpha (11 of 139)."""
    rule = rule or G3_RULE
    if rule == 'floor':
        return int(np.floor(LOST_MAX * n + 1e-9))
    if rule == 'binom':
        t = 0
        while binom.sf(t, n, LOST_MAX) >= G3_ALPHA:
            t += 1
        return t
    raise ValueError(f'unknown G3 rule {rule}')


# ---------------------------------------------------------------- statistics
def cross(fds, rows, w):
    """Every flyer with ONE c, chosen on the other fold(s) and judged on the held-out one (K_FOLDS folds of whole days). -> {flyer: pack + c, inf}"""
    return E2.onec_crossfit(fds, rows, w)


def bootstrap(fds, codes, folds, pairs, w, reps=BOOT_REPS, seed=BOOT_SEED):
    """Day-cluster bootstrap that re-chooses EVERY scale: the days of each fold are resampled separately (with replacement, same number of days); in each replicate
    c is re-chosen on the other resampled fold(s) and judged on the held-out resampled fold; the pooled ratio of each pair is recorded. -> {pair: array}"""
    dl = [D.day_lists(codes, folds == k) for k in range(K_FOLDS)]
    rng = np.random.default_rng(seed)
    res = {p: np.full(reps, np.nan) for p in pairs}
    for r in range(reps):
        rows = [np.concatenate([d[j] for j in rng.integers(0, len(d), len(d))]) for d in dl]
        cf = cross(fds, rows, w)
        for p in pairs:
            res[p][r] = E2.ratio(cf, p[0], p[1])
    return res


def pair_list():
    gate = [(OURS, REF)]
    logged = [(OURS, ABL), (OURS, REF2), (OURS, BASE3), (ABL, REF), (BASE3, REF)]
    return gate + logged


def make_fds(ft, seg):
    S78.check_columns(ft)
    return {f: S78.FlyerData(ft, seg, f) for f in FLYERS}


def verdict_ratio(c, reps):
    """The 'WIN' reading of one interval: point > 1, lower 5th percentile > 1, not too many invalid replicates."""
    return bool(np.isfinite(c['R']) and np.isfinite(c['lo']) and c['R'] > RATIO_MIN and c['lo'] > RATIO_MIN and c['invalid'] <= BOOT_INVALID_MAX * reps)


def gate(fds, seg, reps=BOOT_REPS):
    n = len(seg)
    codes = S78.day_codes(seg)
    folds = fold_ids(seg)
    rows = [np.flatnonzero(folds == k) for k in range(K_FOLDS)]
    pairs = pair_list()
    out = dict(n=n, folds=folds, rows=rows, days=[len(np.unique(codes[r])) for r in rows], codes=codes, cf={}, cmp={})
    for w in (W_MAIN, W_FAR):
        cf = cross(fds, rows, w)
        out['cf'][w] = cf
        boot = bootstrap(fds, codes, folds, pairs, w, reps)
        for p in pairs:
            lo, hi, inv = D.interval(boot[p])
            pt = E2.ratio(cf, *p)
            out['cmp'][(w, p)] = dict(R=pt, lo=lo, hi=hi, invalid=inv, label=('WIN' if lo > RATIO_MIN else ('LOSE' if hi < 1.0 else 'PAR')) if np.isfinite(lo) else 'n/a')
    out['G1'] = verdict_ratio(out['cmp'][(W_MAIN, (OURS, REF))], reps)
    g2a = verdict_ratio(out['cmp'][(W_FAR, (OURS, REF))], reps)
    r_far = out['cmp'][(W_FAR, (OURS, BASE3))]['R']
    g2b = bool(np.isfinite(r_far) and r_far >= FAR_MIN - FAR_TOL)
    out['G2a'], out['G2b'], out['G2'] = g2a, g2b, g2a and g2b
    nl = int(out['cf'][W_MAIN][OURS]['L'].sum())
    out['lost_pooled'] = (nl, n)
    out['G3_limit'] = g3_limit(n)
    out['G3'] = bool(nl <= out['G3_limit'])
    out['PASS'] = out['G1'] and out['G2'] and out['G3']
    return out


# ---------------------------------------------------------------- mechanism checks (a FAIL voids the gate)
def mechanics(fl, ft, seg, tests_green):
    n_seg, n_exp = len(V5_SEEDS), N_EXPECTED
    rep = S5.Report()
    miss = [c for c in REQ_FLIGHT_COLS if c not in fl.columns]
    miss_ft = [c for c in EXPORT_COLS if c not in ft.columns]
    if miss or miss_ft:
        rep.add('M0c', S5.NOT_EVAL, f'flights table lacks {miss}, export lacks {miss_ft} (V5_criteria.md Section 7): INCOMPLETE')
        return rep
    fl = fl.copy()
    for c in fl.columns:
        if c not in STR_COLS:
            fl[c] = S5._num(fl[c])
    fl['nonentry_class'] = fl['nonentry_class'].fillna('').astype(str)
    fl['mode'] = fl['mode'].fillna('').astype(str)
    ok_set = (len(fl) == n_exp and set(fl.flyer) == set(FLYERS) and fl.groupby('flyer').size().eq(n_seg).all() and not fl.duplicated(['seed', 'flyer']).any()
              and set(fl.seed.astype(int)) == set(V5_SEEDS) and (fl.tag.astype(str) == 'v5').all())
    rep.add('M0', S5.PASS if ok_set else S5.FAIL, f'{len(fl)} rows for {n_exp} expected flights ({n_seg} V5 segments x {len(FLYERS)} flyers, tag v5)')
    have = (fl.exists == 1) & (fl.readable == 1)
    R = fl[have]
    bad = fl[~have | (fl.log_finite != 1)]
    unknown = fl[have & (fl.entered != 1) & (fl.nonentry_class == 'unknown')]
    non = R[R.entered != 1]
    per = {f: int((non.flyer == f).sum()) for f in FLYERS}
    rep.add('M1', S5.PASS if len(bad) == 0 and len(unknown) == 0 else S5.FAIL,
            f'failed flights {len(bad)} + non-entries of unknown class {len(unknown)}; clean non-entries (counted LOST at every c) per flyer {per}'
            + ('' if len(bad) + len(unknown) == 0 else ' -> ' + S5._list(pd.concat([bad, unknown]).drop_duplicates())))
    E = R[R.entered == 1]
    ftn = ft.copy()
    cols = [f'ds{w}_{i + 1}' for w in S78.WV for i in range(len(CF))] + [f'dg{w}_{i + 1}' for w in S78.WV for i in range(len(CF))]
    if all(c in ftn.columns for c in cols):
        for c in cols:
            ftn[c] = S5._num(ftn[c])
        full = ftn[cols].notna().all(axis=1)
        k_ft = set(zip(ftn.seed.astype(int), ftn.flyer.astype(str)))
        k_en = set(zip(E.seed.astype(int), E.flyer.astype(str)))
        okx = (k_ft == k_en) and bool(full.all()) and not ftn.duplicated(['seed', 'flyer']).any()
        rep.add('M2', S5.PASS if okx else S5.FAIL, f'export rows {len(ftn)} for {len(E)} entered flights, every ds / dg column of W 20 and W 50 finite on {int(full.sum())} rows'
                + ('' if okx else f'; missing {sorted(k_en - k_ft)[:6]}, extra {sorted(k_ft - k_en)[:6]}'))
    else:
        rep.add('M2', S5.FAIL, 'the export lacks ds / dg columns of the 40-scale grid (CF = 0.1:0.1:4)')
    m3 = have & (fl['mode'] == 'flyer') & (fl.cfg_sim_n == 0)
    if not tests_green:
        rep.add('M3', S5.NOT_EVAL, f'C4a / C4b (truth isolation) are decided by workflow `tests` on the run commit; pass --tests-green once seen; '
                f'C4c part: mode flyer and cfg.sim empty on {int(m3[have].sum())} of {int(have.sum())} flights')
    else:
        rep.add('M3', S5.PASS if m3[have].all() and have.any() else S5.FAIL,
                f'C4a / C4b green on the run commit (--tests-green); mode flyer and cfg.sim empty on {int(m3[have].sum())} of {int(have.sum())} flights'
                + ('' if m3[have].all() else ' -> ' + S5._list(fl[have & ~m3])))
    # M4a the law is applied on EVERY entered e2cm5 and e2cm3 flight (a clean non-entry has no law fields: it is lost at every c already)
    e2 = fl[fl.flyer.isin(LAW_APPLIED)]
    m4a = (e2.readable == 1) & (e2.law_present == 1) & e2.law_sig.gt(0) & e2.law_T.gt(0) & e2.law_q.ge(0) & e2.n_law_app.ge(1) \
        & S5._rel_ok(e2.c3a_err) & e2.c3_move.gt(S5.MOVE_TOL)
    m4a = m4a | ((e2.readable == 1) & (e2.entered == 0))
    rep.add('M4a', S5.PASS if m4a.all() and len(e2) == n_seg * len(LAW_APPLIED) else S5.FAIL,
            f'{LAW_APPLIED}: law finite and positive, >= 1 update applied, em = law (rel <= {S5.REL_TOL:g}), moved from build > {S5.MOVE_TOL:g} on {int(m4a.sum())} of {len(e2)} '
            f'flights (every entered flight; clean non-entries exempt)' + ('' if m4a.all() else ' -> ' + S5._list(e2[~m4a])))
    # M4b e0cm5 identifies the law and never applies it (the identified sigma may sit on the 0 bound: S78_criteria.md Section 12), the PX4 ports carry no law
    a0 = fl[fl.flyer == ABL]
    m4b = (a0.readable == 1) & (a0.law_present == 1) & a0.law_sig.ge(0) & a0.law_T.notna() & a0.law_q.notna() & S5._rel_ok(a0.c3_move)
    m4b = m4b | ((a0.readable == 1) & (a0.entered == 0))
    oth = fl[fl.flyer.isin(PX4)]
    m4c = (oth.readable == 1) & (oth.law_present == 0)
    rep.add('M4b', S5.PASS if m4b.all() and m4c.all() and len(a0) and len(oth) else S5.FAIL,
            f'{ABL}: law identified, never applied on {int(m4b.sum())} of {len(a0)}; the two PX4 ports carry no law on {int(m4c.sum())} of {len(oth)}'
            + ('' if m4b.all() and m4c.all() else ' -> ' + S5._list(pd.concat([a0[~m4b], oth[~m4c]]))))
    v2 = fl[fl.flyer.isin(V2BASE)]
    px = fl[fl.flyer.isin(PX4)]
    m5 = (v2.readable == 1) & (v2.vel_fused == 1)
    m5b = (px.readable == 1) & (px.vel_fused == 0)
    rep.add('M5', S5.PASS if m5.all() and m5b.all() and len(v2) and len(px) else S5.FAIL,
            f'GNSS velocity fused on {int(m5.sum())} of {len(v2)} E2-base flights; vel_fused = 0 on {int(m5b.sum())} of {len(px)} PX4 flights'
            + ('' if m5.all() and m5b.all() else ' -> ' + S5._list(pd.concat([v2[~m5], px[~m5b]]))))
    chain = ['t_loss', 't_det', 't_regain', 't_f8', 't_runup', 't_entry']
    inc = pd.Series(True, index=E.index)
    for u, v in zip(chain[:-1], chain[1:]):
        inc &= E[u].notna() & E[v].notna() & ((E[u] <= E[v]) if (u, v) == ('t_loss', 't_det') else (E[u] < E[v]))
    ev_ok = inc & (E.n_loops == S5.N_LOOPS)
    med = float(R.e_first.dropna().median()) if R.e_first.notna().any() else float('nan')
    alt = S5._num(ftn['alt_err'])
    alt_ok = alt.notna().all() and (alt <= S5.ALT_ERR_MAX).all() and len(alt) > 0
    wall_ok = R.wall.notna().all() and (R.wall <= S5.WALL_MAX).all() and len(R) > 0
    m6 = bool(ev_ok.all() and len(E) and med <= S5.E_FIRST_MEDIAN_MAX and alt_ok and wall_ok)
    rep.add('M6', S5.PASS if m6 else S5.FAIL,
            f'events ordered and {S5.N_LOOPS} loops on {int(ev_ok.sum())} of {len(E)} entered flights; median error at the first loss {med:.3g} m (<= {S5.E_FIRST_MEDIAN_MAX:g}); '
            f'alt_err <= {S5.ALT_ERR_MAX:g} m on {int((alt <= S5.ALT_ERR_MAX).sum())} of {len(alt)} rows (max {alt.max():.3g}); wall <= {S5.WALL_MAX:g} s on '
            f'{int((R.wall <= S5.WALL_MAX).sum())} of {len(R)}' + ('' if m6 else ' -> ' + S5._list(E[~ev_ok])))
    # M7 the v3 branch is built on e2cm5, e0cm5, e2cm3 and RAN (the known-noise window T_w finite and positive at the entry); nobody else has it
    v3 = fl[fl.flyer.isin(V3FLY)]
    n3 = fl[~fl.flyer.isin(V3FLY)]
    m7a = (v3.readable == 1) & (v3.v3_flag == 1) & (((v3.entered == 1) & v3.v3_Tw.gt(0)) | (v3.entered == 0))
    m7b = (n3.readable == 1) & (n3.v3_flag == 0) & n3.v3_Tw.isna()
    rep.add('M7', S5.PASS if m7a.all() and m7b.all() and len(v3) and len(n3) else S5.FAIL,
            f'v3 branch built and run (v3_flag = 1, v3_Tw > 0 at the entry) on {int(m7a.sum())} of {len(v3)} {V3FLY} flights; absent (0, NaN) on {int(m7b.sum())} of {len(n3)} PX4 flights'
            + ('' if m7a.all() and m7b.all() else ' -> ' + S5._list(pd.concat([v3[~m7a], n3[~m7b]]))))
    # M8 the strapdown base: built on exactly e2cm5 / e0cm5 (strap_flag, from the flyer's configuration), and it TOOK EFFECT: no entered seed where e2cm5's whole stop-distance
    # curve (ds20 and ds50, 80 numbers) is identical to e2cm3's (the same seed, the same sensors: identical curves mean the old code path ran)
    st = fl[fl.flyer.isin(STRAP)]
    ns = fl[~fl.flyer.isin(STRAP)]
    m8a = (st.readable == 1) & (st.strap_flag == 1)
    m8b = (ns.readable == 1) & (ns.strap_flag == 0)
    dcols = [f'ds{w}_{i + 1}' for w in (20, 50) for i in range(len(CF))]
    same = []
    if all(c in ftn.columns for c in dcols):
        a = ftn[ftn.flyer == OURS].set_index('seed')[dcols]
        b = ftn[ftn.flyer == BASE3].set_index('seed')[dcols]
        both = a.index.intersection(b.index)
        for sd in both:
            if np.array_equal(a.loc[sd].to_numpy(float), b.loc[sd].to_numpy(float)):
                same.append(int(sd))
        n_both = len(both)
    else:
        n_both = 0
    ok8 = bool(m8a.all() and m8b.all() and len(st) and len(ns) and not same and n_both > 0)
    why = '' if ok8 else f' -> flag wrong on {S5._list(pd.concat([st[~m8a], ns[~m8b]]))}; ' + (f'identical to {BASE3} on seeds {same[:6]}' if same else f'{n_both} seeds entered by both')
    rep.add('M8', S5.PASS if ok8 else S5.FAIL,
            f'strapdown base (strap_flag = 1) built on {int(m8a.sum())} of {len(st)} {STRAP} flights, absent on {int(m8b.sum())} of {len(ns)} others; {OURS} differs from {BASE3} '
            f'(stop-distance curves W 20 and 50) on {n_both - len(same)} of {n_both} seeds entered by both' + why)
    # M9 the new base flies the mission: non-entries of e2cm5 and e0cm5 each <= floor(0.05 n)
    lim = int(np.floor(ENTRY_NONENTRY_MAX * n_seg + 1e-9))
    ne = {f: int(((fl.flyer == f) & (fl.entered != 1)).sum()) for f in STRAP}
    rep.add('M9', S5.PASS if all(v <= lim for v in ne.values()) else S5.FAIL,
            f'non-entries of the strapdown flyers {ne} (rule: each <= floor({ENTRY_NONENTRY_MAX:g} x {n_seg}) = {lim}); entered share ' + ', '.join(f'{f} {1 - ne[f] / n_seg:.3f}' for f in STRAP))
    # M10 no flip: the largest true tilt of every readable e2cm5 / e0cm5 flight stays below the horizontal (pi / 2 rad); a missing value fails
    ts = fl[fl.flyer.isin(STRAP) & (fl.readable == 1)]
    tl = ts.tilt_max
    m10 = tl.notna() & (tl <= TILT_MAX)
    rep.add('M10', S5.PASS if m10.all() and len(ts) else S5.FAIL,
            f'largest true tilt of every readable {STRAP} flight <= {TILT_MAX:.4f} rad (90 deg): {int(m10.sum())} of {len(ts)} flights (max {tl.max():.3g} rad)'
            + ('' if m10.all() else ' -> ' + S5._list(ts[~m10])))
    # M11 the export's law equals the flights table's on the entered E2 flights (the export prints %.6g)
    bad11 = []
    for f in V3FLY:
        d = ftn[ftn.flyer == f].copy()
        for c in ('law_sig', 'law_T', 'law_q'):
            d[c] = S5._num(d[c])
        e_ent = set(E[E.flyer == f].seed.astype(int))
        okf = d.law_sig.notna() & d.law_T.notna() & d.law_q.notna()
        bad11 += [f'{f}:{int(s)}' for s in d[~okf].seed]
        if set(d.seed.astype(int)) != e_ent:
            bad11.append(f'{f}: export rows differ from entered flights')
        j = d.merge(fl[fl.flyer == f][['seed', 'law_sig', 'law_T', 'law_q']], on='seed', suffixes=('', '_fl'))
        for c in ('law_sig', 'law_T', 'law_q'):
            dif = (j[c] - j[c + '_fl']).abs() / np.maximum(j[c + '_fl'].abs(), 1e-12)
            bad11 += [f'{f}:{int(s)}:{c}' for s in j.seed[~(dif <= LAW_TOL)]]
    rep.add('M11', S5.PASS if not bad11 else S5.FAIL, f'the law columns of the export equal the flights table (rel <= {LAW_TOL:g}) on every entered {V3FLY} flight' + ('' if not bad11 else f' -> bad {bad11[:6]}'))
    return rep


# ---------------------------------------------------------------- the report
def lost_per_segment(cf, f, n):
    s, l = E2.per_segment(cf, f, n)
    return s, l


def report_lines(fds, seg, ft, fl, g):
    L = []
    n = g['n']
    cls = seg['class'].astype(str).to_numpy()
    thr = g['G3_limit']
    L.append(f'Run V5 at W {W_MAIN} (G1, G3) and W {W_FAR} (G2): {n} dev segments in {K_FOLDS} day-grouped folds (segments {[len(r) for r in g["rows"]]}, days {g["days"]}); every scale is chosen '
             f'on the other fold and judged on the held-out one; bootstrap {BOOT_REPS} replicates (days of each fold resampled, every scale re-chosen); ALL {n} segments were flown in 3D before with older flyers')
    for w in (W_MAIN, W_FAR):
        cf = g['cf'][w]
        L.append(f'One c per flyer at W {w}, cross-fitted (c per fold; ! = INFEASIBLE: no c had lost <= 5 % on the selection fold); judged mean S; lost:')
        for f in FLYERS:
            L.append(f'  {f}: c ' + ' '.join(f'{CF[c]:.1f}{"!" if i else ""}' for c, i in zip(cf[f]['c'], cf[f]['inf'])) + f'; judged mean S {E2.pooled(cf, f) / n:.2f} m, lost {int(cf[f]["L"].sum())} of {n}')
    c1 = g['cmp'][(W_MAIN, (OURS, REF))]
    L.append(f'G1 W {W_MAIN} {OURS} / {REF}: R = {c1["R"]:.3f}, 90 % interval [{c1["lo"]:.3f}, {c1["hi"]:.3f}] (rule: R > {RATIO_MIN:.2f} and lower > {RATIO_MIN:.2f}; invalid {c1["invalid"]}): {"PASS" if g["G1"] else "FAIL"}')
    c2 = g['cmp'][(W_FAR, (OURS, REF))]
    c2b = g['cmp'][(W_FAR, (OURS, BASE3))]
    L.append(f'G2a W {W_FAR} {OURS} / {REF}: R = {c2["R"]:.3f}, 90 % interval [{c2["lo"]:.3f}, {c2["hi"]:.3f}] (rule: R > {RATIO_MIN:.2f} and lower > {RATIO_MIN:.2f}; invalid {c2["invalid"]}): {"PASS" if g["G2a"] else "FAIL"}')
    L.append(f'G2b W {W_FAR} {OURS} / {BASE3}: R = {c2b["R"]:.3f}, 90 % interval [{c2b["lo"]:.3f}, {c2b["hi"]:.3f}] (rule on the point: R >= {FAR_MIN:.2f}): {"PASS" if g["G2b"] else "FAIL"}')
    L.append(f'G2 = G2a and G2b: {"PASS" if g["G2"] else "FAIL"}')
    nl = g['lost_pooled'][0]
    L.append(f'G3 W {W_MAIN} {OURS} lost on the judged segments, pooled (non-entries lost): {nl} of {n} (rule {G3_RULE}: <= {thr}; for the other rule: floor {g3_limit(n, "floor")}, binom {g3_limit(n, "binom")}): {"PASS" if g["G3"] else "FAIL"}')
    L.append('  reference (logged): a perfectly exchangeable one-c rule with these fold sizes ' + E2.cdf_line(E2.null_lost_onec(g['cf'][W_MAIN], OURS), thr))
    L.append(f'W {W_FAR} lost (logged, not a gate): ' + '; '.join(f'{f} {int(g["cf"][W_FAR][f]["L"].sum())}' for f in FLYERS))
    L.append(f'Logged comparisons (never gates), R = pooled S of the first / pooled S of the second, same cross-fit, 90 % interval (WIN / PAR / LOSE by that interval):')
    for w in (W_MAIN, W_FAR):
        cf = g['cf'][w]
        for p in pair_list():
            if w == W_MAIN and p == (OURS, REF):
                continue
            if w == W_FAR and p in ((OURS, REF), (OURS, BASE3)):
                continue
            c = g['cmp'][(w, p)]
            sn, ln = lost_per_segment(cf, p[0], n)
            sf, lf = lost_per_segment(cf, p[1], n)
            flag = ' unequal safety' if abs(float(lf.mean()) - float(ln.mean())) > UNEQUAL_PP else ''
            L.append(f'  W {w} {p[0]} / {p[1]}: R = {c["R"]:.3f} [{c["lo"]:.3f}, {c["hi"]:.3f}] {c["label"]}; lost {p[1]} {lf.mean():.4f} vs {p[0]} {ln.mean():.4f}{flag}')
    cf20 = g['cf'][W_MAIN]
    sa, la_ = lost_per_segment(cf20, OURS, n)
    for r in (REF, REF2):
        sr, lr_ = lost_per_segment(cf20, r, n)
        vals = [sa[g['codes'] != d].sum() / sr[g['codes'] != d].sum() for d in np.unique(g['codes']) if sr[g['codes'] != d].sum() > 0]
        L.append(f'  leave-one-day-out W {W_MAIN} {OURS} / {r} (scales fixed at the cross-fit): min {min(vals):.3f} max {max(vals):.3f} over {len(vals)} days; segments with S {OURS} > S {r}: '
                 f'{int((sa > sr).sum())} of {n}; lost {r} {int(lr_.sum())} vs {OURS} {int(la_.sum())}')
        L.append(f'  by wind class (labels for reporting only) W {W_MAIN} {OURS} / {r}: ' + '; '.join(
            f'{k} R {sa[cls == k].sum() / sr[cls == k].sum() if sr[cls == k].sum() > 0 else float("nan"):.3f} (n {int((cls == k).sum())}, lost {OURS} {int(la_[cls == k].sum())} {r} {int(lr_[cls == k].sum())})'
            for k in sorted(set(cls))))
    fx = ft.copy()
    for c in fx.columns:
        if c not in ('flyer', 'cls', 'vib'):
            fx[c] = S5._num(fx[c])
    fx = fx.copy()
    cmap = dict(zip(seg.seed.astype(int), cls))
    fx['wcls'] = fx.seed.astype(int).map(cmap)
    L.append('Logged per flyer (entered flights; non-entries have no export row): entered / L20 median / L20 2.5 % quantile / sd(log L20) / nees60 median / nees3_60 median / velocity error at the first loss median [m/s]:')
    for f in FLYERS:
        x = fx[fx.flyer == f]
        l20 = x.L20[np.isfinite(x.L20) & (x.L20 > 0)].to_numpy(float)
        q = f'{np.percentile(l20, 2.5):.1f}' if len(l20) else 'chưa có số'
        sd = f'{np.std(np.log(l20), ddof=1):.3f}' if len(l20) > 1 else 'chưa có số'
        vv = float(S5._num(fl[fl.flyer == f]['v_first']).median()) if 'v_first' in fl.columns else float('nan')
        L.append(f'  {f}: entered {len(x)} / L20 median {x.L20.median():.1f} / q2.5 {q} / sd(log L20) {sd} (n {len(l20)}) / nees60 {x.nees60.median():.3g} / nees3_60 {x.nees3_60.median() if "nees3_60" in x else float("nan"):.3g} / v at first loss '
                 + (f'{vv:.3f}' if np.isfinite(vv) else 'chưa có số (no v_first column)'))
    L.append('  velocity error 10 / 20 s after the entry is NOT in the export: chưa có số (the smoke of E2v5_design.md Section 10 read it from a recording shadow; no such column here)')
    a = fx[fx.flyer == OURS].L20
    b = fx[fx.flyer == REF].L20
    a, b = a[np.isfinite(a) & (a > 0)].to_numpy(float), b[np.isfinite(b) & (b > 0)].to_numpy(float)
    if len(a) > 1 and len(b) > 1:
        L.append(f'  L20 tail {OURS} vs {REF}: q2.5 {np.percentile(a, 2.5):.1f} vs {np.percentile(b, 2.5):.1f} m; sd(log L20) {np.std(np.log(a), ddof=1):.3f} vs {np.std(np.log(b), ddof=1):.3f}')
    for k in sorted(set(cls)):
        L.append(f'  class {k}: ' + '; '.join(f'{f} nees60 {fx[(fx.flyer == f) & (fx.wcls == k)].nees60.median():.2g} (n {int(((fx.flyer == f) & (fx.wcls == k)).sum())})' for f in FLYERS))
    tl = {f: float(S5._num(fl[fl.flyer == f]['tilt_max']).max()) for f in FLYERS}
    L.append('largest true tilt over the flights [rad] (mechanism context): ' + ', '.join(f'{f} {v:.3g}' for f, v in tl.items()))
    return L


def evaluate(fl, ft, seg, tests_green=False, reps=BOOT_REPS, log=print):
    """-> (verdict, info). Verdict PASS | FAIL | INCOMPLETE | VOID."""
    seg = check_segments(seg.copy())
    mech = mechanics(fl, ft, seg, tests_green)
    for cid, st, text, req in mech.rows:
        log(f'{st:>14}  {cid:<4} {text}')
    if any(r[1] == S5.FAIL for r in mech.rows):
        log('VERDICT VOID: a mechanism check failed, the gate says nothing; no ratio is read (V5_criteria.md Section 8)')
        return 'VOID', dict(mech=mech)
    if any(r[0] == 'M0c' for r in mech.rows):
        log('VERDICT INCOMPLETE: a table lacks columns the gate needs')
        return 'INCOMPLETE', dict(mech=mech)
    try:
        fds = make_fds(ft, seg)
    except S78.MonotoneError as e:
        log(f'VERDICT VOID: {e}')
        return 'VOID', dict(mech=mech)
    g = gate(fds, seg, reps)
    for line in report_lines(fds, seg, ft, fl, g):
        log(line)
    if any(r[1] == S5.NOT_EVAL for r in mech.rows):
        v = 'INCOMPLETE'
    else:
        v = 'PASS' if g['PASS'] else 'FAIL'
    log(f'VERDICT {v}' + (': E2 v5 may go on to the next development decision (user); this is a development check, not a result' if v == 'PASS' else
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
