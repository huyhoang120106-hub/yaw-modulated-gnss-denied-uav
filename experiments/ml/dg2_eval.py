"""Stage DG2 (second dev gate) evaluator: analysis/staged/env/DG2_criteria.md, exactly as written there. Go / no-go for development only:
does E2 v3 (e2cm3) with a REGIME-DEPENDENT stop scale, learned without truth labels from its own quantities, fly farther than PX4 at equal safety on
64 dev segments that no 3D run has flown? Never a paper result.

  python3 -I dg2_eval.py --flights dg2_flights.csv --features dg2_features.csv --segments ../../analysis/staged/env/DG2_dev_segments.csv \
        [--tests-green] [--out report.txt]

--flights   one row per EXPECTED (seed, flyer), written by checks/s5_check.m for tag 'dg2' (the DG flights table plus v3_flag, v3_Tw: DG2_criteria.md Ticket)
--features  P3N_EXPORT table (dref 'entry'; ds20_1 .. ds20_40, dg20_1 .. dg20_40, same for W 50, cls, L20, nees60, nees3_60, alt_err, r95_0, law_sig,
            law_T, law_q and the NEW columns wh_n, wh_e: the flyer's own wind estimate at the 10 s before the entry)
--segments  seed, source, day, class, fold of the 64 segments (committed with the criteria; the evaluator re-derives fold from the rule)
--tests-green  C4a / C4b (the truth-isolation unit tests) are green on the run commit; without it the verdict is INCOMPLETE, never PASS.

Reuses dg_eval (the one-c selection, the cross-fit, the pooled ratio, the interval), s5_eval and s78_eval (FlyerData, the 40-scale grid) by import.
The regime rule is the only new statistics: k-means (k = 3) on standardised log features of the flyer's own, per-group scale, nearest-centroid assignment.
Every constant marked CHECK was fixed in the criteria before any flight. Exit code: 0 PASS, 1 FAIL, 2 INCOMPLETE, 3 VOID. python3 -I; numpy / pandas / scipy.
"""
import argparse
import hashlib
import os
import sys

import numpy as np
import pandas as pd
from scipy.stats import binom

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dg_eval as D  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as S78  # noqa: E402

# ---- flyers (DG2_criteria.md Section 2) ----
OURS, ABL, STEP = 'e2cm3', 'e0cm3', 'e2cm2'
V3 = (OURS, ABL)                                                       # E2 v3 flyers: fc.post.e2_v3 (config/p3n_flyers.m)
COMP = ('iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2')
PX4 = ('e0p', 'e0p_def')
FLYERS = (OURS, ABL, STEP) + COMP + PX4                                # 11
V2BASE = FLYERS[:-2]                                                   # 9 flyers on the v2 base (GNSS velocity fused)
LAW_APPLIED = (OURS, STEP)                                             # the E2 law is applied in the filter
GATE_REF = ('e0p_def', 'e0p')
RN_PRE = (92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702, 92751, 92763, 92776, 92788, 92800, 92775)   # SOURCE: experiments/p2/rn_pre_seeds.m (+ 92775 flown, then replaced)
FORBIDDEN_SEEDS = ((93201, 93800), (94001, 94600))                     # CHECK: S8 test and S7 calibration blocks: refused outright
DG2_SEEDS = (92653, 92655, 92657, 92658, 92660, 92662, 92665, 92667, 92669, 92670, 92672, 92674, 92677, 92679, 92680, 92682, 92684, 92686, 92689, 92691,
             92692, 92694, 92697, 92706, 92707, 92709, 92711, 92714, 92715, 92717, 92719, 92721, 92722, 92723, 92727, 92729, 92731, 92732, 92734, 92735,
             92739, 92740, 92741, 92744, 92746, 92747, 92749, 92750, 92754, 92756, 92758, 92761, 92764, 92768, 92770, 92773, 92778, 92779, 92780, 92786,
             92789, 92793, 92795, 92797)                               # SOURCE: experiments/p2/dg2_seeds.m (= analysis/staged/env/DG2_dev_segments.csv)
N_SEG = len(DG2_SEEDS)                                                 # 64
N_EXPECTED = N_SEG * len(FLYERS)                                       # 704
K_FOLDS = 5                                                            # CHECK: day-grouped cross-fit folds (director 2026-12-14)
FOLD_SALT = 'dg2-fold-18'                                              # CHECK: first salt of the fixed sequence that gave folds of 9-17 segments (dg2_segments.py)

# ---- the rule (CHECK, fixed before any DG2 flight) ----
W = D.W
CF, I_C1 = D.CF, D.I_C1
LOST_MAX, RATIO_MIN = D.LOST_MAX, D.RATIO_MIN
BOOT_REPS, BOOT_SEED, BOOT_INVALID_MAX = D.BOOT_REPS, D.BOOT_SEED, D.BOOT_INVALID_MAX
UNEQUAL_PP = D.UNEQUAL_PP
K_GROUPS = 3                      # CHECK: number of learned regimes (fixed now; not chosen on data)
KM_SEED = 20261215                # NUMERIC: RNG of the k-means initialisations (not a flight seed)
KM_INIT = 10                      # CHECK: random initialisations per fit, the lowest inertia wins (ties: the first)
KM_ITERS = 100                    # NUMERIC: Lloyd iterations per initialisation
PLACEBO_SEED, PLACEBO_REPS = 20261216, 200   # NUMERIC / CHECK: random-grouping placebo (logged, not a gate)
GROUP_P0, GROUP_ALPHA, GROUP_MIN_N = 0.05, 0.05, 10   # CHECK: group gate: n >= 10 judged flights in a group rank and a one-sided exact binomial test of lost <= 5 % at 5 %
# features (DG2_criteria.md Section 5): the flyer's own quantities at the final entry; (column, transform floor)
FEATURES = (('law_sig', 0.05), ('law_T', 0.1), ('law_q', 1e-3), ('wh_h', 0.1))   # floors: SOURCE e1g_params sig_floor 0.05, e2_qfloor 1e-3; CHECK 0.1 s, 0.1 m/s
FEAT_COMMON = (('wh_h', 0.1), ('r95_0', 0.1))     # logged variant any flyer can compute (competitors included)
FEAT_LAW = FEATURES[:3]                           # logged variant without the wind estimate
RANK_BY = 'wh_h'                                  # groups are ranked low / mid / high by the centroid of this feature (reporting and pooling over the folds)
FORBIDDEN_FEATURES = ('cls', 'vib', 'class', 'L20', 'L50', 'cen20', 'cen50', 'nees60', 'nees3_60', 'alt_err', 'dref', 'frac_sat', 'frac_clamp', 'tilt')
LEAK_ETA2 = 0.99                  # CHECK: a feature that the class label explains (between-class share of variance) beyond this is a copy of the label
LEAK_DISTINCT = 0.5               # CHECK: a feature with fewer distinct values than this share of its flights is not a measurement
FEAT_COLS = ('law_sig', 'law_T', 'law_q', 'wh_n', 'wh_e', 'r95_0')       # required in the export
FEAT_FL_TOL = 1e-5                # CHECK: relative agreement of the law columns of the export and the flights table (the export prints %.6g)


# ---------------------------------------------------------------- the folds
def fold_of(source, day):
    """Fold 0..4 of a measurement day: SHA-256 of '<source>|<day>|<FOLD_SALT>' read as an integer, mod 5 (whole days; DG2_criteria.md Section 4)."""
    return int(hashlib.sha256(f'{source}|{day}|{FOLD_SALT}'.encode()).hexdigest(), 16) % K_FOLDS


def fold_ids(seg):
    return np.array([fold_of(s, d) for s, d in zip(seg.source.astype(str), seg.day.astype(str))])


def check_segments(seg):
    seeds = tuple(int(s) for s in seg.seed)
    for lo, hi in FORBIDDEN_SEEDS:
        if any(lo <= s <= hi for s in seeds):
            raise ValueError(f'seeds in the forbidden block {lo}-{hi}: DG2 uses the unseen dev segments only')
    if any(s in set(D.S6_SEEDS) | set(RN_PRE) for s in seeds):
        raise ValueError('a segment already flown in 3D (S6 / DG / S5 interim) is in the DG2 set')
    if sorted(seeds) != sorted(DG2_SEEDS):
        raise ValueError('the segments file is not exactly the 64 DG2 seeds (experiments/p2/dg2_seeds.m)')
    if 'fold' in seg.columns and (seg.fold.astype(int).to_numpy() != fold_ids(seg)).any():
        raise ValueError('the fold column differs from the SHA-256 rule')
    return seg


def load_segments(path):
    return check_segments(S78.load_segments(path))


# ---------------------------------------------------------------- features
def feature_matrix(ft, seg, flyer, feats):
    """n x d matrix of log(max(x, floor)) for the segments in order; NaN rows where the flyer has no export row or a non-finite feature.
    wh_h = hypot(wh_n, wh_e). Only whitelisted columns are read (never cls / vib / any label)."""
    for c, _ in feats:
        assert c not in FORBIDDEN_FEATURES, f'forbidden feature {c}'
    d = ft[ft.flyer == flyer].set_index('seed').reindex(seg.seed.to_numpy())
    cols = []
    for c, fl in feats:
        if c == 'wh_h':
            x = np.hypot(S5._num(d['wh_n']).to_numpy(float), S5._num(d['wh_e']).to_numpy(float)) if 'wh_n' in d else np.full(len(seg), np.nan)
        else:
            x = S5._num(d[c]).to_numpy(float) if c in d else np.full(len(seg), np.nan)
        cols.append(np.log(np.maximum(x, fl)))
    X = np.column_stack(cols)
    X[~np.isfinite(X).all(axis=1)] = np.nan
    return X


# ---------------------------------------------------------------- k-means and the regime rule
def kmeans(Z, k, seed=KM_SEED, n_init=KM_INIT, iters=KM_ITERS):
    """Lloyd k-means with n_init random initialisations (rows drawn without replacement from the DISTINCT rows by a default_rng(seed)); the lowest
    inertia wins, ties go to the first. Empty cluster: its centroid moves to the point farthest from its centroid. k is reduced to the number of
    distinct rows when there are fewer. -> centroids (k x d), labels, inertia, k used."""
    U = np.unique(Z, axis=0)
    k = min(k, len(U))
    rng = np.random.default_rng(seed)
    best = None
    for _ in range(n_init):
        cent = U[rng.choice(len(U), k, replace=False)].copy()
        lab = None
        for _it in range(iters):
            dist = ((Z[:, None, :] - cent[None, :, :]) ** 2).sum(axis=2)
            new = dist.argmin(axis=1)
            if lab is not None and (new == lab).all():
                break
            lab = new
            for g in range(k):
                m = lab == g
                if m.any():
                    cent[g] = Z[m].mean(axis=0)
                else:
                    cent[g] = Z[dist[np.arange(len(Z)), lab].argmax()]
        dist = ((Z[:, None, :] - cent[None, :, :]) ** 2).sum(axis=2)
        lab = dist.argmin(axis=1)
        inertia = float(dist[np.arange(len(Z)), lab].sum())
        if best is None or inertia < best[2] - 1e-12:
            best = (cent.copy(), lab.copy(), inertia, k)
    return best


def fit_regime(fd, X, rows, feats, w=W):
    """Learn the regime rule on the selection segments `rows` (index array, repeats allowed): standardise the finite feature rows with their own mean and
    sd, k-means (K_GROUPS), and for each group the scale c chosen by dg_eval.select_idx on the group's own flights (largest mean safe distance among
    the c with lost <= floor(0.05 n_g); no c: the fewest lost, flagged). Rows without features (a non-entry) take no part (they are lost at every c)."""
    rows = np.asarray(rows, int)
    ok = np.isfinite(X[rows]).all(axis=1)
    r_ok = rows[ok]
    m = dict(rows_ok=r_ok, lab=None, cent=None, mu=None, sd=None, cidx=np.zeros(0, int), inf=np.zeros(0, bool), n=np.zeros(0, int), rank=np.zeros(0, int),
             k=0, n_noentry=int((~ok).sum()), feats=feats)
    if len(r_ok) == 0:
        return m
    Z0 = X[r_ok]
    mu, sd = Z0.mean(axis=0), Z0.std(axis=0)
    sd = np.where(sd < 1e-12, 1.0, sd)
    cent, lab, _, k = kmeans((Z0 - mu) / sd, K_GROUPS)
    cidx, inf = np.zeros(k, int), np.zeros(k, bool)
    n = np.bincount(lab, minlength=k)
    for g in range(k):
        cidx[g], inf[g] = D.select_idx(fd, r_ok[lab == g], w)
    names = [c for c, _ in feats]
    j = names.index(RANK_BY) if RANK_BY in names else 0
    raw = cent[:, j] * sd[j] + mu[j]
    rank = np.empty(k, int)
    rank[np.argsort(raw, kind='stable')] = np.arange(k)
    m.update(lab=lab, cent=cent, mu=mu, sd=sd, cidx=cidx, inf=inf, n=n, rank=rank, k=k)
    return m


def assign(model, X, rows):
    """Group index of each judged row by the nearest selection centroid (-1: no features / no model)."""
    rows = np.asarray(rows, int)
    g = np.full(len(rows), -1, int)
    if model['k'] == 0:
        return g
    ok = np.isfinite(X[rows]).all(axis=1)
    if ok.any():
        Z = (X[rows[ok]] - model['mu']) / model['sd']
        g[ok] = ((Z[:, None, :] - model['cent'][None, :, :]) ** 2).sum(axis=2).argmin(axis=1)
    return g


def judge(model, fd, X, rows, w=W):
    """S, lost, group of the judged rows at their group's scale; a row without a group (non-entry) is lost with S = 0."""
    rows = np.asarray(rows, int)
    g = assign(model, X, rows)
    S, L = np.zeros(len(rows)), np.ones(len(rows), bool)
    has = g >= 0
    if has.any():
        c = model['cidx'][g[has]]
        S[has], L[has] = fd.S[w][rows[has], c], fd.lost[w][rows[has], c]
    # a row with features but entered=False cannot occur (no export row); rows without a group are lost at every c
    return S, L, g


def sel_rows(rows_by_fold, k):
    return np.concatenate([r for j, r in enumerate(rows_by_fold) if j != k])


def pack(rows_by_fold, S, L):
    return dict(S=np.concatenate(S), L=np.concatenate(L), rows=np.concatenate(rows_by_fold), SK=S, LK=L, jr=list(rows_by_fold))


def onec_crossfit(fds, rows_by_fold, w=W):
    """Every flyer with ONE c, chosen (dg_eval.select_idx) on the four other folds and judged on the held-out fold. -> {flyer: pack + c, inf per fold}"""
    out = {}
    for f, fd in fds.items():
        S, L, cs, inf = [], [], [], []
        for k, jr in enumerate(rows_by_fold):
            c, i = D.select_idx(fd, sel_rows(rows_by_fold, k), w)
            S.append(fd.S[w][jr, c])
            L.append(fd.lost[w][jr, c])
            cs.append(c)
            inf.append(i)
        out[f] = pack(rows_by_fold, S, L) | dict(c=cs, inf=inf)
    return out


def regime_crossfit(fd, X, rows_by_fold, feats, w=W):
    """The regime rule on the same folds: learn on the four other folds, judge the held-out one. -> pack + models, groups per fold."""
    S, L, G, M = [], [], [], []
    for k, jr in enumerate(rows_by_fold):
        m = fit_regime(fd, X, sel_rows(rows_by_fold, k), feats, w)
        s_, l_, g_ = judge(m, fd, X, jr, w)
        S.append(s_), L.append(l_), G.append(g_), M.append(m)
    return pack(rows_by_fold, S, L) | dict(GK=G, models=M)


def crossfit_all(fds, XS, rows_by_fold, w=W):
    """Every flyer with ONE c (key f), plus the regime rule of OURS and ABL with their own features (key f@R)."""
    cf = onec_crossfit(fds, rows_by_fold, w)
    for f in V3:
        cf[f + '@R'] = regime_crossfit(fds[f], XS[f], rows_by_fold, FEATURES, w)
    return cf


def pooled(cf, f):
    return float(cf[f]['S'].sum())


def ratio(cf, num, den):
    d = pooled(cf, den)
    return pooled(cf, num) / d if d > 0 else np.nan


def per_segment(cf, f, n):
    """Safe distance and lost flag of flyer f for each of the n segments (each is judged once, by the model of its own fold)."""
    s, l = np.empty(n), np.empty(n, bool)
    s[cf[f]['rows']], l[cf[f]['rows']] = cf[f]['S'], cf[f]['L']
    return s, l


def bootstrap(fds, XS, codes, folds, pairs, w=W, reps=BOOT_REPS, seed=BOOT_SEED):
    """Day-cluster bootstrap that re-learns EVERYTHING: the days of each fold are resampled separately (with replacement, same number of days); in each
    replicate every one-c scale AND the groups (k-means) and per-group scales are re-learned on the four other resampled folds and judged on the held-out
    resampled fold; the pooled ratio of each pair is recorded. -> {pair: array}"""
    dl = [D.day_lists(codes, folds == k) for k in range(K_FOLDS)]
    rng = np.random.default_rng(seed)
    res = {p: np.full(reps, np.nan) for p in pairs}
    for r in range(reps):
        rows = [np.concatenate([d[j] for j in rng.integers(0, len(d), len(d))]) for d in dl]
        cf = crossfit_all(fds, XS, rows, w)
        for p in pairs:
            res[p][r] = ratio(cf, p[0], p[1])
    return res


# ---------------------------------------------------------------- group gate and placebo
def group_fail(n, lost):
    """Group gate: a learned group with n >= GROUP_MIN_N judged flights fails when its lost count is improbably high for a true 5 % lost rate
    (one-sided exact binomial, P(X >= lost | n, 0.05) < 0.05). n = 10: fails from 3 lost; n = 20: from 4; n = 21..30: from 4 or 5 (table in the criteria)."""
    if n < GROUP_MIN_N or lost <= 0:
        return False
    return bool(binom.sf(lost - 1, n, GROUP_P0) < GROUP_ALPHA)


def group_table(cfR, n_seg):
    """Pool the five folds by group rank (low / mid / high centroid of the wind estimate). -> list of dict(rank, n, lost, folds) and the per-segment rank."""
    rank_of = np.full(n_seg, -1, int)
    out = {}
    for k, (model, G, Lk, jr) in enumerate(zip(cfR['models'], cfR['GK'], cfR['LK'], cfR['jr'])):
        for g in range(model['k']):
            m = G == g
            r = int(model['rank'][g])
            d = out.setdefault(r, dict(rank=r, n=0, lost=0, folds=[]))
            d['n'] += int(m.sum())
            d['lost'] += int(Lk[m].sum())
            d['folds'].append(dict(fold=k, n_sel=int(model['n'][g]), c=float(CF[model['cidx'][g]]), inf=bool(model['inf'][g]), n_judged=int(m.sum()), lost=int(Lk[m].sum())))
        for i, gi in zip(jr, G):
            rank_of[i] = -1 if gi < 0 else int(model['rank'][gi])
    tab = [out[r] for r in sorted(out)]
    for d in tab:
        d['fail'] = group_fail(d['n'], d['lost'])
    return tab, rank_of


def placebo(fd, cfR, w=W, reps=PLACEBO_REPS, seed=PLACEBO_SEED):
    """Random grouping with the learned group sizes: the labels of the selection rows and of the judged rows are permuted; the per-group scales are
    chosen by the same rule; the pooled safe distance of OURS is recomputed. -> array of pooled S (logged, not a gate)."""
    rng = np.random.default_rng(seed)
    out = np.zeros(reps)
    for r in range(reps):
        tot = 0.0
        for model, jr, G in zip(cfR['models'], cfR['jr'], cfR['GK']):
            if model['k'] == 0:
                continue
            lab = rng.permutation(model['lab'])
            cidx = np.array([D.select_idx(fd, model['rows_ok'][lab == g], w)[0] for g in range(model['k'])])
            Gp = rng.permutation(G)
            h = Gp >= 0
            tot += float(fd.S[w][np.asarray(jr)[h], cidx[Gp[h]]].sum())
        out[r] = tot
    return out


def null_lost(cfR):
    """Reference, logged and never a gate: the pooled lost-count distribution of a PERFECTLY exchangeable regime rule with the realised group sizes.
    A group scale chosen with a = floor(0.05 n_g) allowed lost on n_g selection flights is the (n_g - a)-th order statistic of the group's need, so a judged
    flight of the group is lost with probability (a + 1) / (n_g + 1) whatever the distribution (continuous need, exchangeable). Exact convolution of the
    binomials. -> pmf array."""
    pmf = np.array([1.0])
    for model, G in zip(cfR['models'], cfR['GK']):
        for g in range(model['k']):
            n_g, m_g = int(model['n'][g]), int((G == g).sum())
            if m_g == 0 or model['inf'][g]:
                continue
            a = int(np.floor(LOST_MAX * n_g + 1e-9))
            pmf = np.convolve(pmf, binom.pmf(np.arange(m_g + 1), m_g, (a + 1) / (n_g + 1)))
    return pmf


def null_lost_onec(cf, f):
    """The same reference for one c per flyer (a = floor(0.05 n_sel)): the benchmark the regime rule is compared with."""
    pmf = np.array([1.0])
    for k, jr in enumerate(cf[f]['jr']):
        n_sel = sum(len(r) for j, r in enumerate(cf[f]['jr']) if j != k)
        a = int(np.floor(LOST_MAX * n_sel + 1e-9))
        pmf = np.convolve(pmf, binom.pmf(np.arange(len(jr) + 1), len(jr), (a + 1) / (n_sel + 1)))
    return pmf


# ---------------------------------------------------------------- mechanism checks (a FAIL voids the gate)
REQ_FLIGHT_COLS = D.REQ_FLIGHT_COLS + ('v3_flag', 'v3_Tw')
STR_COLS = D.STR_COLS


def eta2(x, lab):
    """Between-class share of the variance of x (1.0 = x is a function of the class label)."""
    x = np.asarray(x, float)
    tot = ((x - x.mean()) ** 2).sum()
    if tot <= 0:
        return 0.0
    return float(sum(((lab == k).sum()) * (x[lab == k].mean() - x.mean()) ** 2 for k in np.unique(lab)) / tot)


def mechanics(fl, ft, seg, tests_green, flyers=FLYERS, seeds=DG2_SEEDS, tag='dg2', what='DG2', law_applied=LAW_APPLIED, v3=V3, abl=ABL, px4=PX4,
              leak_distinct_n=None, sig0_ok=(), sig0_applied=()):
    """M0-M8. The defaults are the DG2 set (11 flyers, 64 seeds, tag dg2); s78_eval.mechanics passes the S7 set (10 flyers, 600 seeds, tag s7) with the same rules and thresholds.
    leak_distinct_n: if given, M8's distinct-values arm asks for at least this many distinct values instead of LEAK_DISTINCT x flights (S78_criteria Section 12).
    sig0_ok: flyers whose identified law may sit on the sig = 0 bound (law identified but never applied; S78_criteria Section 12). Defaults keep DG2 unchanged.
    sig0_applied: law-applying flyers whose law may sit on the sig = 0 bound in M4a (S78_criteria Section 14); the rest of M4a (applied, em = law, moved) unchanged."""
    FLYERS, LAW_APPLIED, ABL, PX4, V3 = tuple(flyers), tuple(law_applied), abl, tuple(px4), tuple(v3)
    ABLS = (abl,) if isinstance(abl, str) else tuple(abl)      # S78_criteria Section 18: several flyers may identify a law without applying it
    ABL = ABLS[0] if len(ABLS) == 1 else ABLS
    V2BASE = tuple(f for f in FLYERS if f not in PX4)
    n_seg, n_exp = len(seeds), len(seeds) * len(FLYERS)
    rep = S5.Report()
    miss = [c for c in REQ_FLIGHT_COLS if c not in fl.columns]
    miss_ft = [c for c in FEAT_COLS if c not in ft.columns]
    if miss or miss_ft:
        rep.add('M0c', S5.NOT_EVAL, f'flights table lacks {miss}, export lacks {miss_ft} (DG2_criteria.md Ticket): INCOMPLETE')
        return rep
    fl = fl.copy()
    for c in fl.columns:
        if c not in STR_COLS:
            fl[c] = S5._num(fl[c])
    fl['nonentry_class'] = fl['nonentry_class'].fillna('').astype(str)
    fl['mode'] = fl['mode'].fillna('').astype(str)
    ok_set = (len(fl) == n_exp and set(fl.flyer) == set(FLYERS) and fl.groupby('flyer').size().eq(n_seg).all() and not fl.duplicated(['seed', 'flyer']).any()
              and set(fl.seed.astype(int)) == set(seeds) and (fl.tag.astype(str) == tag).all())
    rep.add('M0', S5.PASS if ok_set else S5.FAIL, f'{len(fl)} rows for {n_exp} expected flights ({n_seg} {what} segments x {len(FLYERS)} flyers, tag {tag})')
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
    # M4a the law is applied on EVERY entered e2cm3 and e2cm2 flight (a clean non-entry has no law fields: it is lost at every c already)
    e2 = fl[fl.flyer.isin(LAW_APPLIED)]
    sig_ok = e2.law_sig.ge(0).where(e2.flyer.isin(tuple(sig0_applied)), e2.law_sig.gt(0))
    m4a = (e2.readable == 1) & (e2.law_present == 1) & sig_ok & e2.law_T.gt(0) & e2.law_q.ge(0) & e2.n_law_app.ge(1) \
        & S5._rel_ok(e2.c3a_err) & e2.c3_move.gt(S5.MOVE_TOL)
    m4a = m4a | ((e2.readable == 1) & (e2.entered == 0))
    rep.add('M4a', S5.PASS if m4a.all() and len(e2) == n_seg * len(LAW_APPLIED) else S5.FAIL,
            f'{LAW_APPLIED}: law finite and positive' + (f' (sig = 0 bound allowed for {tuple(sig0_applied)})' if tuple(sig0_applied) else '') + f', >= 1 update applied, em = law (rel <= {S5.REL_TOL:g}), moved from build > {S5.MOVE_TOL:g} on {int(m4a.sum())} of {len(e2)} '
            f'flights (every entered flight; clean non-entries exempt)' + ('' if m4a.all() else ' -> ' + S5._list(e2[~m4a])))
    a0 = fl[fl.flyer.isin(ABLS)]
    m4b = (a0.readable == 1) & (a0.law_present == 1) & a0.law_sig.notna() & a0.law_T.notna() & a0.law_q.notna() & S5._rel_ok(a0.c3_move)
    m4b = m4b | ((a0.readable == 1) & (a0.entered == 0))
    oth = fl[~fl.flyer.isin(LAW_APPLIED + ABLS)]
    m4c = (oth.readable == 1) & (oth.law_present == 0)
    rep.add('M4b', S5.PASS if m4b.all() and m4c.all() and len(a0) and len(oth) else S5.FAIL,
            f'{ABL}: law identified, never applied on {int(m4b.sum())} of {len(a0)}; the other {len(FLYERS) - len(LAW_APPLIED) - len(ABLS)} flyers carry no law on {int(m4c.sum())} of {len(oth)}'
            + ('' if m4b.all() and m4c.all() else ' -> ' + S5._list(pd.concat([a0[~m4b], oth[~m4c]]))))
    v2 = fl[fl.flyer.isin(V2BASE)]
    px = fl[fl.flyer.isin(PX4)]
    m5 = (v2.readable == 1) & (v2.vel_fused == 1)
    m5b = (px.readable == 1) & (px.vel_fused == 0)
    rep.add('M5', S5.PASS if m5.all() and m5b.all() and len(v2) and len(px) else S5.FAIL,
            f'GNSS velocity fused on {int(m5.sum())} of {len(v2)} v2-base flights; vel_fused = 0 on {int(m5b.sum())} of {len(px)} PX4 flights'
            + ('' if m5.all() and m5b.all() else ' -> ' + S5._list(pd.concat([v2[~m5], px[~m5b]]))))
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
    # M7 the v3 flag: built on exactly e2cm3 / e0cm3 (every readable flight) and it RAN (the known-noise window T_w finite and positive on entered flights); nobody else
    v3 = fl[fl.flyer.isin(V3)]
    n3 = fl[~fl.flyer.isin(V3)]
    m7a = (v3.readable == 1) & (v3.v3_flag == 1) & (((v3.entered == 1) & v3.v3_Tw.gt(0)) | (v3.entered == 0))
    m7b = (n3.readable == 1) & (n3.v3_flag == 0) & n3.v3_Tw.isna()
    rep.add('M7', S5.PASS if m7a.all() and m7b.all() and len(v3) and len(n3) else S5.FAIL,
            f'v3 branch built and run (v3_flag = 1, v3_Tw > 0 at the entry) on {int(m7a.sum())} of {len(v3)} {V3} flights; absent (0, NaN) on {int(m7b.sum())} of {len(n3)} others'
            + ('' if m7a.all() and m7b.all() else ' -> ' + S5._list(pd.concat([v3[~m7a], n3[~m7b]]))))
    # M8 the regime features: finite and in range on every entered e2cm3 / e0cm3 flight, equal to the flights table, and not a copy of the label
    cls = seg.set_index('seed')['class'].astype(str)
    bad8, leak = [], []
    for f in V3:
        d = ftn[ftn.flyer == f].copy()
        for c in FEAT_COLS:
            d[c] = S5._num(d[c])
        e_ent = set(E[E.flyer == f].seed.astype(int))
        okf = (d.law_sig.ge(0) if f in tuple(sig0_ok) else d.law_sig.gt(0)) & d.law_T.gt(0) & d.law_q.ge(0) & np.isfinite(d.wh_n) & np.isfinite(d.wh_e)
        bad8 += [f'{f}:{int(s)}' for s in d[~okf].seed]
        if set(d.seed.astype(int)) != e_ent:
            bad8.append(f'{f}: export rows differ from entered flights')
        j = d.merge(fl[fl.flyer == f][['seed', 'law_sig', 'law_T', 'law_q']], on='seed', suffixes=('', '_fl'))
        for c in ('law_sig', 'law_T', 'law_q'):
            dif = (j[c] - j[c + '_fl']).abs() / np.maximum(j[c + '_fl'].abs(), 1e-12)
            bad8 += [f'{f}:{int(s)}:{c} differs between export and flights table' for s in j.seed[~(dif <= FEAT_FL_TOL)]]
        X = feature_matrix(ftn, seg, f, FEATURES)
        lab = cls.reindex(seg.seed.to_numpy()).to_numpy()
        for jj, (c, _) in enumerate(FEATURES):
            x = X[:, jj]
            m = np.isfinite(x)
            need = LEAK_DISTINCT * m.sum() if leak_distinct_n is None else leak_distinct_n
            if m.sum() >= 3 and (len(np.unique(np.round(x[m], 9))) < need or eta2(x[m], lab[m]) > LEAK_ETA2):
                leak.append(f'{f}:{c}')
    rep.add('M8', S5.PASS if not bad8 and not leak else S5.FAIL,
            f'regime features {[c for c, _ in FEATURES]} finite on every entered {V3} flight, export = flights table (rel <= {FEAT_FL_TOL:g}), none a copy of the class label '
            + (f'(distinct values >= {LEAK_DISTINCT:g} of flights' if leak_distinct_n is None else f'(distinct values >= {leak_distinct_n:g}') + f' and class eta^2 <= {LEAK_ETA2:g})'
            + ('' if not tuple(sig0_ok) else f', law_sig = 0 bound allowed for {tuple(sig0_ok)}') + ('' if not bad8 and not leak else f' -> bad {bad8[:6]}, label-like {leak}'))
    return rep


# ---------------------------------------------------------------- the gate
def pair_list():
    gate = [(OURS + '@R', r) for r in GATE_REF]
    sec = [(OURS + '@R', f) for f in (ABL, STEP) + COMP] + [(OURS + '@R', ABL + '@R'), (OURS + '@R', OURS)]
    onec = [(OURS, r) for r in GATE_REF] + [(OURS, ABL), (OURS, STEP)]
    return gate, sec, onec


def make_fds(ft, seg):
    S78.check_columns(ft)
    return {f: S78.FlyerData(ft, seg, f) for f in FLYERS}


def gate(fds, XS, seg, w=W, reps=BOOT_REPS):
    n = len(seg)
    codes = S78.day_codes(seg)
    folds = fold_ids(seg)
    rows = [np.flatnonzero(folds == k) for k in range(K_FOLDS)]
    cf = crossfit_all(fds, XS, rows, w)
    pg, ps, p1 = pair_list()
    pairs = pg + ps + p1
    boot = bootstrap(fds, XS, codes, folds, pairs, w, reps)
    out = dict(n=n, folds=folds, rows=rows, days=[len(np.unique(codes[r])) for r in rows], cf=cf, cmp={}, codes=codes)
    for p in pairs:
        lo, hi, inv = D.interval(boot[p])
        pt = ratio(cf, *p)
        out['cmp'][p] = dict(R=pt, lo=lo, hi=hi, invalid=inv, label=('WIN' if lo > RATIO_MIN else ('LOSE' if hi < 1.0 else 'PAR')) if np.isfinite(lo) else 'n/a')
    rws = {}
    for p in pg:
        c = out['cmp'][p]
        rws[p[1]] = bool(np.isfinite(c['R']) and np.isfinite(c['lo']) and c['R'] > RATIO_MIN and c['lo'] > RATIO_MIN and c['invalid'] <= BOOT_INVALID_MAX * reps)
    out['G1'], out['G3'] = rws['e0p_def'], rws['e0p']
    cfR = cf[OURS + '@R']
    nl = int(cfR['L'].sum())
    out['lost_pooled'] = (nl, n)
    out['G2'] = bool(nl <= int(np.floor(LOST_MAX * n + 1e-9)))
    tab, rank_of = group_table(cfR, n)
    out['groups'], out['rank_of'] = tab, rank_of
    out['GG'] = not any(d['fail'] for d in tab)
    out['PASS'] = out['G1'] and out['G2'] and out['G3'] and out['GG']
    return out


def cdf_line(pm, thr):
    cdf = np.cumsum(pm)
    return (f'loses on average {float((np.arange(len(pm)) * pm).sum()):.2f} of the judged flights, 95th percentile {int(np.searchsorted(cdf, 0.95))}, '
            f'and meets <= {thr} with probability {float(cdf[min(thr, len(pm) - 1)]):.3f}')


def report_lines(fds, XS, seg, ft, fl, g, placebo_reps=PLACEBO_REPS):
    L = []
    n, cf = g['n'], g['cf']
    cfR = cf[OURS + '@R']
    thr = int(np.floor(LOST_MAX * n + 1e-9))
    L.append(f'Gate DG2 at W {W}: {n} unseen dev segments in {K_FOLDS} day-grouped folds (segments {[len(r) for r in g["rows"]]}, days {g["days"]}); every scale is chosen on the four '
             f'other folds and judged on the held-out one; bootstrap {BOOT_REPS} replicates, groups (k-means k = {K_GROUPS}) and every scale re-learned inside each replicate')
    L.append('One c per flyer, cross-fitted (c per fold; ! = INFEASIBLE: no c had lost <= 5 % on the selection folds); judged mean S; lost:')
    for f in FLYERS:
        L.append(f'  {f}: c ' + ' '.join(f'{CF[c]:.1f}{"!" if i else ""}' for c, i in zip(cf[f]['c'], cf[f]['inf'])) + f'; judged mean S {pooled(cf, f) / n:.2f} m, lost {int(cf[f]["L"].sum())} of {n}')
    for k, (model, G, Lk, Sk) in enumerate(zip(cfR['models'], cfR['GK'], cfR['LK'], cfR['SK'])):
        L.append(f'Regime rule of {OURS}, held-out fold {k}: {model["k"]} groups, {model["n_noentry"]} selection flights without features (lost at every c, no part in the groups)')
        for gi in np.argsort(model['rank']):
            m = G == gi
            cen = np.exp(model['cent'][gi] * model['sd'] + model['mu'])
            L.append(f'  group {["low", "mid", "high"][int(model["rank"][gi])] if model["k"] == 3 else int(model["rank"][gi])} (centroid ' +
                     ', '.join(f'{c} {v:.3g}' for (c, _), v in zip(FEATURES, cen)) + f'): selection n {int(model["n"][gi])}, c {CF[model["cidx"][gi]]:.1f}'
                     f'{" INFEASIBLE" if model["inf"][gi] else ""}; judged n {int(m.sum())}, lost {int(Lk[m].sum())}, mean S {Sk[m].mean() if m.any() else float("nan"):.1f} m')
    for gid, r in (('G1', 'e0p_def'), ('G3', 'e0p')):
        c = g['cmp'][(OURS + '@R', r)]
        L.append(f'{gid} {OURS} regime / {r} one-c: R = {c["R"]:.3f}, 90 % interval [{c["lo"]:.3f}, {c["hi"]:.3f}] (rule: R > {RATIO_MIN:.2f} and lower > {RATIO_MIN:.2f}; '
                 f'invalid replicates {c["invalid"]}): {"PASS" if g[gid] else "FAIL"}')
    L.append(f'G2 {OURS} regime lost on the judged segments, pooled: {g["lost_pooled"][0]} of {n} (rule: <= floor({LOST_MAX:.2f} n) = {thr}): {"PASS" if g["G2"] else "FAIL"}')
    L.append('  reference (logged): a perfectly exchangeable regime rule with these group sizes ' + cdf_line(null_lost(cfR), thr))
    L.append('  reference (logged): a perfectly exchangeable one-c rule with these fold sizes ' + cdf_line(null_lost_onec(cf, OURS), thr))
    L.append(f'GG learned groups, judged pooled over the folds by rank (rule: a group with n >= {GROUP_MIN_N} fails when P(X >= lost | n, {GROUP_P0}) < {GROUP_ALPHA}): '
             f'{"PASS" if g["GG"] else "FAIL"}')
    for d in g['groups']:
        L.append(f'  rank {d["rank"]}: judged n {d["n"]}, lost {d["lost"]}' + (f' (P = {binom.sf(d["lost"] - 1, d["n"], GROUP_P0):.3f})' if d['lost'] and d['n'] >= GROUP_MIN_N else '')
                 + (' FAIL' if d['fail'] else '') + ('' if d['n'] >= GROUP_MIN_N else ' (n < 10: reported only)'))
    L.append('Logged comparisons (never gates), R = pooled S of the first / pooled S of the second, same cross-fit, 90 % interval (WIN / PAR / LOSE by that interval):')
    pg, ps, p1 = pair_list()
    sa, la_ = per_segment(cf, OURS + '@R', n)
    for p in ps + p1:
        c = g['cmp'][p]
        sn, ln = per_segment(cf, p[0], n)
        sf, lf = per_segment(cf, p[1], n)
        flag = ' unequal safety' if abs(float(lf.mean()) - float(ln.mean())) > UNEQUAL_PP else ''
        L.append(f'  {p[0]} / {p[1]}: R = {c["R"]:.3f} [{c["lo"]:.3f}, {c["hi"]:.3f}] {c["label"]}; lost {p[1]} {lf.mean():.4f} vs {p[0]} {ln.mean():.4f}{flag}')
    for r in GATE_REF:
        sr, lr_ = per_segment(cf, r, n)
        vals = [sa[g['codes'] != d].sum() / sr[g['codes'] != d].sum() for d in np.unique(g['codes']) if sr[g['codes'] != d].sum() > 0]
        L.append(f'  leave-one-day-out {OURS}@R / {r} (scales fixed at the cross-fit): min {min(vals):.3f} max {max(vals):.3f} over {len(vals)} days; segments with S {OURS}@R > S {r}: '
                 f'{int((sa > sr).sum())} of {n}; lost {r} {int(lr_.sum())} vs {OURS}@R {int(la_.sum())}')
    cls = seg['class'].astype(str).to_numpy()
    for r in GATE_REF:
        sr, lr = per_segment(cf, r, n)
        L.append(f'  by wind class {OURS}@R / {r}: ' + '; '.join(
            f'{k} R {sa[cls == k].sum() / sr[cls == k].sum() if sr[cls == k].sum() > 0 else float("nan"):.3f} (n {int((cls == k).sum())}, lost {OURS}@R {int(la_[cls == k].sum())} {r} {int(lr[cls == k].sum())})'
            for k in sorted(set(cls))))
    rk = g['rank_of']
    ct = pd.crosstab(pd.Series(np.where(rk < 0, 'none', np.array(['low', 'mid', 'high'])[np.clip(rk, 0, 2)]), name='group'), pd.Series(cls, name='class'))
    L.append('Groups x class label of the judged segments (descriptive; the label played no part in the groups):')
    L += ['  ' + s for s in ct.to_string().splitlines()]
    pur = float(np.mean([ct.loc[gr].max() / ct.loc[gr].sum() for gr in ct.index if ct.loc[gr].sum() > 0]))
    L.append(f'  mean share of the majority class inside a group {pur:.2f} (1/3 = no relation, 1.00 = groups are the label)')
    if placebo_reps > 0:
        pl = placebo(fds[OURS], cfR, W, placebo_reps)
        act = pooled(cf, OURS + '@R')
        L.append(f'Placebo (logged): the pooled safe distance of {OURS}@R is {act:.0f} m; {placebo_reps} random groupings of the same sizes give median {np.median(pl):.0f}, '
                 f'5-95 % [{np.percentile(pl, 5):.0f}, {np.percentile(pl, 95):.0f}]; share of placebos >= actual {(1 + int((pl >= act).sum())) / (placebo_reps + 1):.3f}')
    rows = g['rows']
    XC = {f: feature_matrix(ft, seg, f, FEAT_COMMON) for f in FLYERS}
    XL = feature_matrix(ft, seg, OURS, FEAT_LAW)
    cfl = {'x': regime_crossfit(fds[OURS], XL, rows, FEAT_LAW)}
    cfc = {f: regime_crossfit(fds[f], XC[f], rows, FEAT_COMMON) for f in FLYERS if np.isfinite(XC[f]).all(axis=1).any()}
    L.append(f'Variant, law features only {[c for c, _ in FEAT_LAW]} (point): pooled S {pooled(cfl, "x") / n:.2f} m, lost {int(cfl["x"]["L"].sum())} of {n}; '
             f'R vs e0p_def one-c {pooled(cfl, "x") / pooled(cf, "e0p_def"):.3f}')
    if OURS in cfc and pooled(cfc, OURS) > 0:
        L.append(f'Variant, common features {[c for c, _ in FEAT_COMMON]} for EVERY flyer (point; the competitors get a regime rule too): R = pooled S {OURS}@R / pooled S flyer@common: ' +
                 '; '.join(f'{f} {pooled(cf, OURS + "@R") / pooled(cfc, f):.3f} (lost {int(cfc[f]["L"].sum())})' for f in FLYERS if f in cfc and f != OURS))
    cf50 = onec_crossfit(fds, rows, 50)
    L.append('W 50 (logged, one c per flyer, point ratios): ' + '; '.join(f'{OURS} / {r} = {ratio(cf50, OURS, r):.3f}' for r in (ABL, STEP) + COMP + PX4))
    fx = ft.copy()
    for c in fx.columns:
        if c not in ('flyer', 'cls', 'vib'):
            fx[c] = S5._num(fx[c])
    L.append('Logged per flyer (all classes; median unless stated): L20 [m] / own-bound (c = 1) lost rate W 20, non-entry = lost / nees60 / nees3_60 / velocity error at the loss [m/s]:')
    for f in FLYERS:
        x = fx[fx.flyer == f]
        own = float(fds[f].lost[W][:, I_C1].mean())
        vv = float(S5._num(fl[fl.flyer == f]['v_first']).median()) if 'v_first' in fl.columns else float('nan')
        L.append(f'  {f}: L20 {x.L20.median():.1f} / own-bound lost {own:.3f} / nees60 {x.nees60.median():.3g} / nees3_60 {x.nees3_60.median():.3g} / v at loss '
                 + (f'{vv:.3f}' if np.isfinite(vv) else 'chưa có số (no v_first column)'))
    for k in sorted(set(cls)):
        seeds_k = set(seg.seed[cls == k])
        L.append(f'  class {k}: ' + '; '.join(f'{f} L20 {fx[(fx.flyer == f) & fx.seed.isin(seeds_k)].L20.median():.0f} nees60 {fx[(fx.flyer == f) & fx.seed.isin(seeds_k)].nees60.median():.2g}' for f in FLYERS))
    return L


def evaluate(fl, ft, seg, tests_green=False, reps=BOOT_REPS, placebo_reps=PLACEBO_REPS, log=print):
    """-> (verdict, info). Verdict PASS | FAIL | INCOMPLETE | VOID."""
    seg = check_segments(seg.copy())
    mech = mechanics(fl, ft, seg, tests_green)
    for cid, st, text, req in mech.rows:
        log(f'{st:>14}  {cid:<4} {text}')
    if any(r[1] == S5.FAIL for r in mech.rows):
        log('VERDICT VOID: a mechanism check failed, the gate says nothing; no ratio is read (DG2_criteria.md Section 8)')
        return 'VOID', dict(mech=mech)
    if any(r[0] == 'M0c' for r in mech.rows):
        log('VERDICT INCOMPLETE: a table lacks columns the gate needs')
        return 'INCOMPLETE', dict(mech=mech)
    try:
        fds = make_fds(ft, seg)
    except S78.MonotoneError as e:
        log(f'VERDICT VOID: {e}')
        return 'VOID', dict(mech=mech)
    XS = {f: feature_matrix(ft, seg, f, FEATURES) for f in V3}
    g = gate(fds, XS, seg, W, reps)
    for line in report_lines(fds, XS, seg, ft, fl, g, placebo_reps):
        log(line)
    if any(r[1] == S5.NOT_EVAL for r in mech.rows):
        v = 'INCOMPLETE'
    else:
        v = 'PASS' if g['PASS'] else 'FAIL'
    log(f'VERDICT {v}' + (': go on to the S7 preparation decision (user); this is a development decision, not a result' if v == 'PASS' else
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
