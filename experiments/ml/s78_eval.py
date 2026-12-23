"""S7 calibration and S8 judgement at EQUAL SAFETY (analysis/staged/env/S78_criteria.md, final; user decisions 2026-12-14).

  python3 -I s78_eval.py calibrate --features s7_a.csv [s7_b.csv ...] --segments data/s7/s7_segments.csv --out calib_s7.json
  python3 -I s78_eval.py judge     --features s8_a.csv [...]          --segments s8_segments.csv          --calib calib_s7.json --out report.txt

--features : P3N_EXPORT tables (one row per entered flight: seed, flyer, cls, r95_0, ..., L20, ds20_1, dg20_1, ..., law_*, wh_n, wh_e). The stop-scale
             grid is the 3D export's CF = 0.1:0.1:4 (config/p3n_export_params.m); the CSV does not store it, so the column count is checked.
--segments : CSV with columns seed, source, day (and class, for the per-class report only): ALL segments of the set (the paired set). A segment without
             an export row of a flyer is a non-entry or failed flight: LOST at every c with S = 0. No seed is embedded in the logic: the files carry
             them; the command line enforces the seed blocks (S7 94001-94600, S8 93201-93800).
The calibration file (JSON, format s78-calib-v1) is the ONLY thing S8 judging reads from S7: per flyer and W the frozen grid index of c, the chosen member
of each competitor family, the margin (DEFF, k), the frozen regime model of e2cm3 and e0cm3 (the DG2 implementation, dg2_eval, imported not copied).
Reads no truth: the only inputs are export columns; the wind class label is read for the per-class report only. numpy / pandas / scipy; python3 -I.
"""
import argparse
import hashlib
import json
import os
import sys

import numpy as np
import pandas as pd
from scipy.stats import betabinom

HERE = os.path.dirname(os.path.abspath(__file__))

# ---- settings (CHECK = decided in the criteria / by the director 2026-12-14; fixed before any S7 flight) ----
CF = np.round(np.arange(1, 41) * 0.1, 1)  # CHECK: stop scales of the export, config/p3n_export_params.m CF = 0.1:0.1:4
I_C1 = int(np.where(CF == 1.0)[0][0])     # index of c = 1 (0-based)
WV = (20, 50)                             # CHECK: W 20 judged, W 50 logged
W_MAIN = 20
ALPHA = 0.05                              # CHECK: target lost rate (user)
DELTA = 0.10                              # CHECK: probability that S8 shows more than alpha lost (user 2026-12-14)
M_S8 = 600                                # CHECK: number of S8 segments (PLAN_v5)
N_S7 = 600                                # CHECK: number of S7 segments
S7_RANGE = (94001, 94600)                 # CHECK: calibration seeds (PLAN_v5 Section 6, data/s7)
S7_TAG = 's7'                             # CHECK: tag column of the S7 flights table (ticket T-S7a)
S8_TAG = 's8'                             # CHECK: tag column of the S8 flights table
S8_RANGE = (93201, 93800)                 # CHECK: test seeds (PLAN_v5 Section 6); judged once
DEFF_MAX = 4.0                            # CHECK: clip of the common design effect (criteria 3.4, GIẢ THUYẾT)
XMAX_Q = 0.95                             # CHECK: P2 band quantile of the Beta-Binomial lost count
TIE_M = 0.1                               # CHECK: [m] two versions with scores this close are tied (criteria 4)
WIN_LOWER = 1.00                          # CHECK: lower bound of the 90 % interval that makes WIN (director 2026-12-14)
MEANINGFUL_LOWER = 1.10                   # CHECK: reported label of P1
BOOT_LO, BOOT_HI = 5.0, 95.0              # CHECK: percentiles of the reported 90 % interval (lower end = one-sided 95 % bound, as DG2)
BOOT_LO95, BOOT_HI95 = 2.5, 97.5          # CHECK: the 95 % interval, printed next to it
UNEQUAL_PP = 0.02                         # CHECK: lost rates of f and e2cm3 differing by more than this are flagged
BOOT_REPS = 2000                          # CHECK: day-block bootstrap
BOOT_SEED = 20261214                      # NUMERIC: bootstrap RNG (not a flight seed)
FORMAT = 's78-calib-v1'
OURS, ABL = 'e2cm3', 'e0cm3'
FAMILIES = {'IAE': ['iaer2', 'iaert2', 'iaer1002', 'iaert1002'], 'VB': ['vb2', 'vbt2'], 'PX4': ['e0p', 'e0p_def']}
# list order breaks ties (criteria 4): shorter window before longer (iaer2, iaert2 = N 20; iaer1002, iaert1002 = N 100), e0p before e0p_def
ALL_FLYERS = (OURS, ABL) + tuple(v for vs in FAMILIES.values() for v in vs)   # the 10 flyers of S7 / S8
V3 = (OURS, ABL)                          # flyers with the regime secondary (they identify the wind law)
# ---- version v5 (S78_criteria.md Section 13, user 2026-12-21): E2 v5 is the main flyer; the competitors are unchanged. The default version is v3 and behaves exactly as before.
OURS5, ABL5 = 'e2cm5', 'e0cm5'
BASE3 = OURS                              # the v3 main flyer, kept only as the reference of the M8-strap curve check (its S7 flights are not calibrated again)
COMPETITORS = tuple(v for vs in FAMILIES.values() for v in vs)
VERSIONS = {
    'v3': dict(ours=OURS, abl=ABL, flyers=ALL_FLYERS, calib='S7_calib.json'),
    'v5': dict(ours=OURS5, abl=ABL5, flyers=(OURS5, ABL5) + COMPETITORS, calib='S7_calib_v5.json'),
}
# ---- version v5b (S78_criteria.md Section 15, user 2026-12-22): v5 plus the six competitors on E2 v5's strapdown base (AKF5_design.md); each family keeps BOTH bases and the
# stronger member on S7 is the opponent. The same-base members are listed first (ties within TIE_M go to them).
SAME_BASE = {'IAE': ['iaer5', 'iaert5', 'iaer1005', 'iaert1005'], 'VB': ['vb5', 'vbt5']}
NEW5 = tuple(v for vs in SAME_BASE.values() for v in vs)
FAMILIES_V5B = {'IAE': SAME_BASE['IAE'] + FAMILIES['IAE'], 'VB': SAME_BASE['VB'] + FAMILIES['VB'], 'PX4': FAMILIES['PX4']}
DEFF_V5 = 1.627776222603119               # CHECK: the design effect frozen in S7_calib_v5.json (Section 15 item 3): margin a = 17 and x_max 21 do not move with the added flyers
VERSIONS['v5b'] = dict(ours=OURS5, abl=ABL5, flyers=(OURS5, ABL5) + tuple(v for vs in FAMILIES_V5B.values() for v in vs), calib='S7_calib_v5b.json',
                       families=FAMILIES_V5B, same_base=SAME_BASE, deff=DEFF_V5)
# ---- version v5c (S78_criteria.md Section 18, user 2026-12-22): v5b plus the six stronger rivals that the dev run fc found (FC.md): constant wind laws tuned beforehand, a clean magnetometer.
NEW5C = ('e0cm5_pool', 'iaer1005_pool', 'iaer1005_q10', 'vb5_pool', 'vb5_q05', 'e0p_def_cm')
SAME_BASE_V5C = {'IAE': SAME_BASE['IAE'] + ['iaer1005_pool', 'iaer1005_q10'], 'VB': SAME_BASE['VB'] + ['vb5_pool', 'vb5_q05']}
FAMILIES_V5C = {'IAE': SAME_BASE_V5C['IAE'] + FAMILIES['IAE'], 'VB': SAME_BASE_V5C['VB'] + FAMILIES['VB'], 'PX4': FAMILIES['PX4'] + ['e0p_def_cm']}
PUBLISHED = {'IAE': 'iaer1005', 'VB': 'vb5', 'PX4': 'e0p_def'}      # the choices of S7_calib_v5b.json, always flown at S8 (Section 18 item 5)
TWINS = {'LAW': [ABL5, 'e0cm5_pool']}     # E2 without learning in the flight: the E0 constant law and the strongest constant law of fc
CONST_LAW = {'pool': (0.7495, 7.4598, 0.05831), 'q10': (None, None, 0.1), 'q05': (None, None, 0.05)}      # CHECK: config/p3n_wlaw.m (equality asserted by test_s7d.py)
CONST_REL = 1e-4                          # CHECK: as fc_eval.LAW_REL (tables written with about 6 digits)
VERSIONS['v5c'] = dict(ours=OURS5, abl=ABL5, flyers=(OURS5, ABL5, 'e0cm5_pool') + tuple(v for vs in FAMILIES_V5C.values() for v in vs), calib='S7_calib_v5c.json',
                       families=FAMILIES_V5C, same_base=SAME_BASE_V5C, deff=DEFF_V5, twins=TWINS)
# ---- version v5d (S78_criteria.md Section 19, user 2026-12-23): v5c plus the PX4 port that gets the SAME heading sample as E2 (bug L35: e0p_def_cm sees a perfect three-axis field, more than E2 does).
NEW5D = ('e0p_def_hd',)
NEW_ALL = NEW5C + NEW5D
NO_LAW = ('e0p_def_cm', 'e0p_def_hd')     # the PX4 variants of NEW_ALL: no wind law to check in M4k
ALWAYS_S8 = {'PX4': ('e0p_def_cm', 'e0p_def_hd')}      # Section 19 item 4: both compass variants fly at S8 whatever S7 chooses
FAMILIES_V5D = dict(FAMILIES_V5C, PX4=FAMILIES_V5C['PX4'] + list(NEW5D))
VERSIONS['v5d'] = dict(VERSIONS['v5c'], flyers=VERSIONS['v5c']['flyers'] + NEW5D, calib='S7_calib_v5d.json', families=FAMILIES_V5D)
TILT_MAX = float(np.pi / 2)               # CHECK: M10 [rad] true tilt of an e2cm5 / e0cm5 flight stays <= the horizontal (= v5_eval.TILT_MAX, asserted by the test)
M8_DISTINCT_N = 32                        # CHECK: M8 distinct-values arm on S7 = DG2's absolute count (0.5 x 64 flights), not 0.5 x 600 (S78_criteria Section 12, user 2026-12-20)
REGIME_COLS = ('law_sig', 'law_T', 'law_q', 'wh_n', 'wh_e')   # export columns the regime features need (DG2_criteria.md Section 5)


def vcfg(version='v3'):
    """-> dict ours, abl, v3 (flyers with the regime secondary), flyers (the 10), calib (file name) of the version."""
    if version not in VERSIONS:
        raise ValueError(f'unknown version {version!r}, expected one of {sorted(VERSIONS)}')
    c = dict(VERSIONS[version])
    c['v3'] = (c['ours'], c['abl'])
    c.setdefault('families', FAMILIES)
    c.setdefault('same_base', {})
    c.setdefault('deff', None)
    c.setdefault('twins', {})
    c['noapply'] = tuple(v for vs in c['twins'].values() for v in vs) or (c['abl'],)      # flyers that identify the law and never apply it
    return c


class MonotoneError(Exception):
    """dg is not non-increasing in c on some row: the premise 'lost at c <=> c* > c' is false; STOP (draft Section 1)."""


# ---------------------------------------------------------------- margin rule (draft 3.3 / 3.4)
def k_rule(n_eff, m_eff, alpha=ALPHA, delta=DELTA):
    """Smallest rank k with P(X <= floor(alpha m_eff)) >= 1 - delta, X ~ BetaBinomial(m_eff; n_eff - k + 1, k)."""
    x = int(np.floor(alpha * m_eff + 1e-9))
    for k in range(1, int(n_eff) + 1):
        if betabinom.cdf(x, int(m_eff), int(n_eff) - k + 1, k) >= 1 - delta:
            return k
    return int(n_eff)


def margin(n, deff, m=M_S8, alpha=ALPHA, delta=DELTA):
    """-> dict n_eff, m_eff, k_eff, a (lost count allowed among the n calibration segments)."""
    n_eff = max(1, int(round(n / deff)))
    m_eff = max(1, int(round(m / deff)))
    k = k_rule(n_eff, m_eff, alpha, delta)
    a = int(np.floor(n * (1 - k / n_eff) + 1e-9))
    return dict(n=int(n), n_eff=n_eff, m_eff=m_eff, k_eff=k, a=a, deff=float(deff))


def x_max(mg, q=XMAX_Q):
    """95th percentile of the S8 lost count (in units of m_eff) at the frozen rank: P2 / M3 band."""
    return float(betabinom.ppf(q, mg['m_eff'], mg['n_eff'] - mg['k_eff'] + 1, mg['k_eff']))


# ---------------------------------------------------------------- tables
def check_columns(df, W=W_MAIN):
    n = sum(1 for c in df.columns if c.startswith(f'ds{W}_'))
    if n != len(CF):
        raise ValueError(f'{n} ds{W}_* columns, the export grid has {len(CF)} (CF = 0.1:0.1:4)')


def load_features(paths):
    df = pd.concat([pd.read_csv(p) for p in paths], ignore_index=True)
    check_columns(df)
    dup = df.duplicated(['seed', 'flyer'])
    if dup.any():
        raise ValueError(f'{int(dup.sum())} duplicated (seed, flyer) rows')
    return df


def load_segments(path):
    seg = pd.read_csv(path)
    for c in ('seed', 'source', 'day'):
        if c not in seg.columns:
            raise ValueError(f'segments file needs column {c}')
    if seg.seed.duplicated().any():
        raise ValueError('duplicated seeds in the segments file')
    return seg.reset_index(drop=True)


def day_keys(seg):
    return (seg.source.astype(str) + '|' + seg.day.astype(str)).to_numpy()


def day_codes(seg):
    return pd.factorize(day_keys(seg))[0]


class FlyerData:
    """One flyer-version on the paired segment list: DS, DG (n x 40) per W, entered mask, feature frame. Non-entry rows are NaN."""

    def __init__(self, df, seg, flyer):
        d = df[df.flyer == flyer].set_index('seed')
        self.name = flyer
        self.n = len(seg)
        rows = d.reindex(seg.seed.to_numpy())
        self.entered = rows['ds20_1'].notna().to_numpy() if 'ds20_1' in rows else np.zeros(self.n, bool)
        extra = set(d.index) - set(seg.seed)
        if extra:
            raise ValueError(f'{flyer}: {len(extra)} export rows with a seed outside the segments file')
        self.DS, self.DG, self.lost, self.S = {}, {}, {}, {}
        for W in WV:
            ds = rows[[f'ds{W}_{i + 1}' for i in range(len(CF))]].to_numpy(float)
            dg = rows[[f'dg{W}_{i + 1}' for i in range(len(CF))]].to_numpy(float)
            ok = self.entered
            d1 = np.diff(np.where(np.isnan(dg), 1.0, dg), axis=1)
            if (d1[ok] > 1e-12).any():
                raise MonotoneError(f'{flyer} W {W}: dg increases with c on {int((d1[ok] > 1e-12).any(axis=1).sum())} rows; STOP')
            lost = ~ok[:, None] | np.isnan(dg) | np.isnan(ds) | (dg != 0)      # non-entry / bad value = lost
            self.DS[W], self.DG[W], self.lost[W] = ds, dg, lost
            self.S[W] = np.where(lost, 0.0, ds)
        self.feat = rows
        self.cls = rows['cls'].to_numpy() if 'cls' in rows else np.array([''] * self.n)

    def cstar(self, W):
        """Smallest grid c with no loss; +inf if lost at every c (non-entry too)."""
        ok = ~self.lost[W]
        first = np.where(ok.any(axis=1), ok.argmax(axis=1), -1)
        return np.where(first >= 0, CF[np.maximum(first, 0)], np.inf)


def pick_global(L, a):
    """-> (index, floor flag, infeasible flag): smallest grid c with at most a lost among the rows of L (n x 40)."""
    cnt = L.sum(axis=0)
    ok = np.where(cnt <= a)[0]
    if len(ok) == 0:
        return len(CF) - 1, False, True
    return int(ok[0]), bool(ok[0] == 0), False


def S_at(fd, W, idx):
    """Safe distance per segment at the grid index idx (scalar or array)."""
    idx = np.broadcast_to(np.asarray(idx, int), (fd.n,))
    r = np.arange(fd.n)
    return fd.S[W][r, idx], fd.lost[W][r, idx]


# ---------------------------------------------------------------- DEFF (draft 3.4)
def rho_anova(y, codes):
    y = np.asarray(y, float)
    codes = np.asarray(codes)
    N = len(y)
    g = np.unique(codes)
    k = len(g)
    if k < 2 or N <= k:
        return 0.0
    m = np.array([(codes == j).sum() for j in g], float)
    yb = np.array([y[codes == j].mean() for j in g])
    ybar = y.mean()
    msb = (m * (yb - ybar) ** 2).sum() / (k - 1)
    msw = sum(((y[codes == j] - yb[i]) ** 2).sum() for i, j in enumerate(g)) / (N - k)
    m0 = (N - (m ** 2).sum() / N) / (k - 1)
    den = msb + (m0 - 1) * msw
    return float(max(0.0, (msb - msw) / den)) if den > 0 else 0.0


def estimate_deff(fds, codes, W=W_MAIN):
    """One common DEFF = max over the flyer-versions, clipped to [1, DEFF_MAX]; each at its c_ref = smallest grid c with lost <= alpha."""
    codes = np.asarray(codes)
    m = np.array([(codes == j).sum() for j in np.unique(codes)], float)
    mbar = (m ** 2).sum() / m.sum()
    out = {}
    for f, fd in fds.items():
        n = fd.n
        idx, _, _ = pick_global(fd.lost[W], int(np.floor(ALPHA * n + 1e-9)))
        out[f] = 1 + (mbar - 1) * rho_anova(fd.lost[W][:, idx].astype(float), codes)
    return float(min(max(max(out.values()), 1.0), DEFF_MAX)), out


# ---------------------------------------------------------------- global calibration, version choice
def calibrate_globals(fds, mg, W):
    res = {}
    for f, fd in fds.items():
        idx, floor, inf = pick_global(fd.lost[W], mg['a'])
        s, l = S_at(fd, W, idx)
        res[f] = dict(idx=idx, c=float(CF[idx]), floor=floor, infeasible=inf, lost_n=int(l.sum()), lost_rate=float(l.mean()),
                      mean_S=float(s.mean()))
    return res


def pick_versions(glob, families=None):
    """Stronger member per family by the mean safe distance at its calibrated c (criteria Section 4). Feasible members first; among the candidates
    those within TIE_M of the best score are tied and the FIRST in the family list wins. Families with no data are skipped."""
    out = {}
    for fam, vers in (FAMILIES if families is None else families).items():
        have = [v for v in vers if v in glob]
        if not have:
            continue
        feas = [v for v in have if not glob[v]['infeasible']]
        pool = feas if feas else have
        top = max(glob[v]['mean_S'] for v in pool)
        out[fam] = next(v for v in pool if glob[v]['mean_S'] >= top - TIE_M)
    return out


# ---------------------------------------------------------------- bootstrap
def day_boot(num, den, codes, reps=BOOT_REPS, seed=BOOT_SEED, pct=(BOOT_LO, BOOT_HI)):
    """Ratio of means sum(num) / sum(den) with a day-block bootstrap (resample the (source, day) groups; percentile interval, default the 90 % one
    [5, 95]: its lower end is the one-sided 95 % bound). -> point, lo, hi."""
    codes = np.asarray(codes)
    u, inv = np.unique(codes, return_inverse=True)
    gn = np.bincount(inv, weights=np.asarray(num, float), minlength=len(u))
    gd = np.bincount(inv, weights=np.asarray(den, float), minlength=len(u))
    pt = gn.sum() / gd.sum() if gd.sum() > 0 else np.nan
    rng = np.random.default_rng(seed)
    ix = rng.integers(0, len(u), (reps, len(u)))
    with np.errstate(divide='ignore', invalid='ignore'):
        r = gn[ix].sum(1) / gd[ix].sum(1)
    r = r[np.isfinite(r)]
    if len(r) == 0:
        return float(pt), np.nan, np.nan
    return float(pt), float(np.percentile(r, pct[0])), float(np.percentile(r, pct[1]))


def label(lo, hi, win=WIN_LOWER):
    if not np.isfinite(lo):
        return 'PAR'
    return 'WIN' if lo > win else ('LOSE' if hi < 1.0 else 'PAR')


def clopper_pearson(x, n, a=0.05):
    from scipy.stats import beta
    lo = 0.0 if x == 0 else beta.ppf(a / 2, x, n - x + 1)
    hi = 1.0 if x == n else beta.ppf(1 - a / 2, x + 1, n - x)
    return float(lo), float(hi)




# ---------------------------------------------------------------- guards
class CalibStop(Exception):
    """The S7 calibration of e2cm3 is not usable (INFEASIBLE or no feasible c): S8 must not be judged; to the user (criteria Section 4)."""


def check_seeds(seg, rng, what):
    """Production guard: the segment seeds are exactly the block of the set (S7 94001-94600 / S8 93201-93800)."""
    seeds = sorted(int(s) for s in seg.seed)
    if seeds != list(range(rng[0], rng[1] + 1)):
        raise ValueError(f'{what}: the segment seeds are not exactly {rng[0]}..{rng[1]} ({len(seeds)} rows, first {seeds[0] if seeds else None})')


def check_flyers(df, require):
    have = set(df.flyer.unique())
    miss, extra = sorted(set(require) - have), sorted(have - set(require))
    if miss or extra:
        raise ValueError(f'flyer set differs from the pre-registered {len(require)}: missing {miss}, unexpected {extra}')


def _dg2():
    """The DG2 regime implementation (dg2_eval.py), imported at call time (dg2_eval imports this module)."""
    if HERE not in sys.path:
        sys.path.insert(0, HERE)
    import dg2_eval
    return dg2_eval


def regime_consts():
    D2 = _dg2()
    return dict(K_GROUPS=D2.K_GROUPS, KM_SEED=D2.KM_SEED, KM_INIT=D2.KM_INIT, KM_ITERS=D2.KM_ITERS, LOST_MAX=D2.LOST_MAX,
                features=[[c, f] for c, f in D2.FEATURES], rank_by=D2.RANK_BY)


# ---------------------------------------------------------------- regime secondary (DG2 rule, learned on S7, frozen)
def regime_fit(df, seg, fd, flyer):
    """The DG2 regime rule on ALL S7 segments (rows = every segment; a non-entry takes no part in the groups): dg2_eval.fit_regime. -> frozen dict."""
    D2 = _dg2()
    X = D2.feature_matrix(df, seg, flyer, D2.FEATURES)
    m = D2.fit_regime(fd, X, np.arange(fd.n), D2.FEATURES, W_MAIN)
    s, l, g = D2.judge(m, fd, X, np.arange(fd.n), W_MAIN)
    out = dict(k=int(m['k']), n_noentry=int(m['n_noentry']), s7_in_sample=dict(mean_S=float(s.mean()), lost=int(l.sum())))
    if m['k'] > 0:
        out.update(mu=m['mu'].tolist(), sd=m['sd'].tolist(), cent=m['cent'].tolist(), cidx=[int(i) for i in m['cidx']], c=[float(CF[i]) for i in m['cidx']],
                   inf=[bool(i) for i in m['inf']], n=[int(i) for i in m['n']], rank=[int(i) for i in m['rank']])
    return out


def regime_thaw(fr):
    m = dict(k=int(fr['k']), cidx=np.asarray(fr.get('cidx', []), int))
    if fr['k'] > 0:
        m.update(mu=np.asarray(fr['mu'], float), sd=np.asarray(fr['sd'], float), cent=np.asarray(fr['cent'], float))
    return m


def regime_columns_ok(df, flyer):
    d = df[df.flyer == flyer]
    return [c for c in REGIME_COLS if c not in d.columns or not np.isfinite(pd.to_numeric(d[c], errors='coerce')).any()]


# ---------------------------------------------------------------- S7 mechanism checks (M0-M8 of DG2, same code, same thresholds)
def mechanics(fl, ft, seg, tests_green=False, version='v3', ref=None):
    """M0-M8 of DG2_criteria.md Section 8 for the S7 set (S78_criteria.md Section 11): dg2_eval.mechanics with the S7 flyers, seeds 94001-94600 and tag s7. -> s5_eval.Report.
    version v5 (Section 13): OURS / ABL = e2cm5 / e0cm5 (M8's sig = 0 allowance goes to e0cm5, and by Section 14 also to e2cm5 in M4a and M8), plus M10 (no flip) and M8s (strapdown base took effect) on the two strapdown flyers.
    ref: export table of the OLD e2cm3 S7 flights (columns seed, flyer, ds20_*, ds50_*), used only by M8s; without it M8s is NOT_EVAL = INCOMPLETE."""
    D2 = _dg2()
    c = vcfg(version)
    check_seeds(seg, S7_RANGE, 'S7 mechanics')
    rep = D2.mechanics(fl, ft, seg, tests_green, flyers=c['flyers'], seeds=tuple(range(S7_RANGE[0], S7_RANGE[1] + 1)), tag=S7_TAG, what='S7',
                       law_applied=(c['ours'],), v3=(c['ours'],) + c['noapply'], abl=c['noapply'], px4=tuple(c['families']['PX4']), leak_distinct_n=M8_DISTINCT_N,
                       sig0_ok=c['noapply'] + ((c['ours'],) if version != 'v3' else ()), sig0_applied=(c['ours'],) if version != 'v3' else ())
    if version != 'v3':
        _strap_checks(rep, D2, fl, ft, ref, c)
    if version in ('v5c', 'v5d'):
        _const_checks(rep, D2.S5, fl, ft, tuple(f for f in c['flyers'] if f in NEW_ALL))
    return rep


def _m10(rep, S5, fl, strap):
    if 'tilt_max' not in fl.columns:
        rep.add('M10', S5.NOT_EVAL, 'the flights table has no tilt_max column: INCOMPLETE')
    else:
        ts = fl[fl.flyer.isin(strap) & (S5._num(fl.readable) == 1)]
        tl = S5._num(ts.tilt_max)
        m10 = tl.notna() & (tl <= TILT_MAX)
        rep.add('M10', S5.PASS if m10.all() and len(ts) else S5.FAIL,
                f'largest true tilt of every readable {strap} flight <= {TILT_MAX:.4f} rad (90 deg): {int(m10.sum())} of {len(ts)} flights (max {tl.max():.3g} rad)'
                + ('' if m10.all() else ' -> ' + S5._list(ts[~m10])))


def _strap_checks(rep, D2, fl, ft, ref, c):
    """M10 and M8s of V5_criteria.md for the two strapdown flyers of S7b. The S7 flights table has no strap_flag column (checks/s5_check.m, tag s7), so 'built' is NOT
    read from a flag: M8s asks for the evidence that the strapdown path took effect, a stop-distance curve (ds20 and ds50, 80 numbers) of e2cm5 that differs from the e2cm3 curve
    of the same seed (old S7 flights, run 50616642830) on EVERY seed entered by both (identical curves = the old code path ran), and at least one such seed."""
    S5 = D2.S5
    strap = (c['ours'],) + c['noapply'] + tuple(v for vs in c['same_base'].values() for v in vs)
    _m10(rep, S5, fl, strap)
    dcols = [f'ds{w}_{i + 1}' for w in WV for i in range(len(CF))]
    if ref is None or not all(k in ref.columns for k in dcols + ['seed', 'flyer']) or not all(k in ft.columns for k in dcols):
        rep.add('M8s', S5.NOT_EVAL, f'no reference table of {BASE3} stop-distance curves (--ref-e2cm3) or the ds columns are missing: INCOMPLETE')
        return
    ra = ref[ref.flyer.astype(str) == BASE3].copy()
    a = ft[ft.flyer.astype(str) == c['ours']].copy()
    for t in (ra, a):
        t['seed'] = t['seed'].astype(int)
        for k in dcols:
            t[k] = S5._num(t[k])
    a, ra = a.set_index('seed')[dcols], ra.set_index('seed')[dcols]
    both = a.index.intersection(ra.index)
    same = [int(sd) for sd in both if np.array_equal(a.loc[sd].to_numpy(float), ra.loc[sd].to_numpy(float))]
    ok = len(both) > 0 and not same
    rep.add('M8s', S5.PASS if ok else S5.FAIL,
            f'strapdown base took effect (no strap_flag in the S7 table; evidence instead): {c["ours"]} stop-distance curves (W 20 and 50) differ from {BASE3} on {len(both) - len(same)} of '
            f'{len(both)} seeds entered by both' + ('' if ok else (f' -> identical on seeds {same[:6]}' if same else ' -> no seed entered by both')))
    # v5b, Section 15 item 4: each competitor on the new base differs from its v2-base twin on every seed entered by both
    for v in (v for v in strap if v in NEW5):
        tw = v[:-1] + '2'
        x, y = (ft[ft.flyer.astype(str) == f].assign(seed=lambda t: t.seed.astype(int)).set_index('seed')[dcols].apply(S5._num) for f in (v, tw))
        both = x.index.intersection(y.index)
        eq = (x.loc[both].to_numpy(float) == y.loc[both].to_numpy(float)).all(axis=1)
        ok = len(both) > 0 and not eq.any()
        rep.add('M8c-' + v, S5.PASS if ok else S5.FAIL, f'strapdown base took effect: {v} curves (W 20 and 50) differ from {tw} on {int((~eq).sum())} of {len(both)} seeds entered by both'
                + ('' if ok else f' -> identical on {[int(i) for i in both[eq]][:6]}'))


def _const_checks(rep, S5, fl, ft, new=NEW5C):
    """Section 18 item 4, the six rivals of fc. M4k: at the entry the filter holds exactly the constant law of its name (a field without a constant equals the build value), nothing applied in the
    flight. M8k: its stop-distance curve differs from its unchanged base flyer's on every seed entered by both (identical = the change did not reach the filter)."""
    e = fl[(S5._num(fl.entered) == 1) & fl.flyer.isin(new)]
    bad = []
    for f, g in e.groupby('flyer'):
        ok = S5._num(g.n_law_app) == 0
        if f not in NO_LAW:
            for col, v in zip(('sig_h', 'tau_h', 'q_wbar'), CONST_LAW[f.rsplit('_', 1)[1]]):
                want = S5._num(g['em0_' + col]) if v is None else v
                ok &= (S5._num(g['em_' + col]) - want).abs() <= CONST_REL * np.abs(want)
        bad += [f'{f}:{int(s)}' for s in g.seed[~ok]]
    rep.add('M4k', S5.PASS if len(e) and not bad else S5.FAIL, f'constant law held at the entry, none applied, on {len(e) - len(bad)} of {len(e)} flights of {tuple(new)}' + (f' -> {bad[:6]}' if bad else ''))
    dcols = [f'ds{w}_{i + 1}' for w in WV for i in range(len(CF))]
    for v in new:
        b = v.rsplit('_', 1)[0]
        x, y = (ft[ft.flyer.astype(str) == f].assign(seed=lambda t: t.seed.astype(int)).set_index('seed')[dcols].apply(S5._num) for f in (v, b))
        both = x.index.intersection(y.index)
        eq = (x.loc[both].to_numpy(float) == y.loc[both].to_numpy(float)).all(axis=1)
        rep.add('M8k-' + v, S5.PASS if len(both) and not eq.any() else S5.FAIL, f'the change took effect: {v} curves (W 20 and 50) differ from {b} on {int((~eq).sum())} of {len(both)} seeds entered by both'
                + (f' -> identical on {[int(i) for i in both[eq]][:6]}' if eq.any() else ''))


def s8_flyers(cal):
    """The flyers of S8, fixed by the calibration file: Section 18 item 5 for version v5c, plus Section 19 item 4 for v5d, all flyers of the version before."""
    if 'chosen_twin' not in cal:
        return vcfg(cal.get('version', 'v3'))['flyers']
    out = ['e2cm5', 'e0cm5', 'e0cm5_pool']
    for fam, pub in PUBLISHED.items():
        out += [cal['chosen'][fam], cal['chosen_w50'][fam], pub] + [f for f in ALWAYS_S8.get(fam, ()) if cal.get('version') == 'v5d']
    return tuple(dict.fromkeys(out))


def mechanics_s8(fl, ft, seg, cal, tests_green=False):
    """The completeness and mechanism gate of S8 (bug L33; Sections 11, 14, 18): every one of the 600 x n flights present, readable and exported, else no ratio is printed. -> s5_eval.Report"""
    D2 = _dg2()
    c = vcfg(cal['version'])
    F = s8_flyers(cal)
    check_seeds(seg, S8_RANGE, 'S8 mechanics')
    px = tuple(f for f in F if f in c['families']['PX4'])
    idl = tuple(f for f in F if f in c['noapply'])
    rep = D2.mechanics(fl, ft, seg, tests_green, flyers=F, seeds=tuple(range(S8_RANGE[0], S8_RANGE[1] + 1)), tag=S8_TAG, what='S8', law_applied=(c['ours'],), v3=(c['ours'],) + idl, abl=idl, px4=px,
                       leak_distinct_n=M8_DISTINCT_N, sig0_ok=idl + (c['ours'],), sig0_applied=(c['ours'],))
    if any(r[0] == 'M0c' for r in rep.rows):
        return rep
    S5 = D2.S5
    strap = tuple(f for f in F if f not in px)
    _m10(rep, S5, fl, strap)
    if 'strap_flag' not in fl.columns:
        rep.add('M5s', S5.NOT_EVAL, 'the S8 flights table has no strap_flag column: INCOMPLETE')
    else:
        ok = S5._num(fl.strap_flag) == fl.flyer.isin(strap).astype(int)
        rep.add('M5s', S5.PASS if ok.all() else S5.FAIL, f'strapdown base on exactly {strap}: {int(ok.sum())} of {len(fl)} flights' + ('' if ok.all() else ' -> ' + S5._list(fl[~ok])))
    _const_checks(rep, S5, fl, ft, tuple(f for f in F if f in NEW_ALL))
    return rep


# ---------------------------------------------------------------- S9: lost flights at equal flown distance (Section 18 item 7)
def equal_distance(fds, codes, ours, idx, rivals, W, reps=BOOT_REPS, seed=BOOT_SEED):
    """E2 at its frozen grid index idx commands the mean distance D (a non-entry flight counts 0 m and lost). Each rival is read at the same mean commanded distance on the same segments: a mixture of
    the two neighbouring grid scales whose mean is exactly D. The matching uses the commanded distance only, never the loss; it is repeated in every day-block replicate.
    -> dict D, ours, rivals {f: share, diff (lo, hi), ratio (lo, hi), reached}"""
    u, inv = np.unique(np.asarray(codes), return_inverse=True)
    n = np.bincount(inv, minlength=len(u)).astype(float)
    grp = lambda M: np.stack([np.bincount(inv, weights=M[:, j], minlength=len(u)) for j in range(M.shape[1])], axis=1)  # noqa: E731
    T = {f: (grp(np.nan_to_num(fds[f].DS[W], nan=0.0)), grp(fds[f].lost[W].astype(float))) for f in (ours, *rivals)}
    ix = np.random.default_rng(seed).integers(0, len(u), (reps, len(u)))
    K = np.vstack([np.ones(len(u))] + [np.bincount(r, minlength=len(u)) for r in ix])            # row 0 = the point estimate
    N = K @ n
    D = (K @ T[ours][0][:, idx]) / N
    e = (K @ T[ours][1][:, idx]) / N
    out = dict(D=float(D[0]), ours=float(e[0]), rivals={})
    for f in rivals:
        m, l = (K @ T[f][0]) / N[:, None], (K @ T[f][1]) / N[:, None]           # mean commanded distance falls with the scale
        if (np.diff(m[0]) > 1e-9).any():
            raise MonotoneError(f'{f} W {W}: the mean commanded distance grows with the scale; STOP')
        j = np.clip((m > D[:, None]).sum(1) - 1, 0, m.shape[1] - 2)
        r = np.arange(len(D))
        lam = np.clip((D - m[r, j + 1]) / np.maximum(m[r, j] - m[r, j + 1], 1e-12), 0, 1)
        s = lam * l[r, j] + (1 - lam) * l[r, j + 1]
        with np.errstate(divide='ignore', invalid='ignore'):
            q = s / e
        d = np.percentile(s[1:] - e[1:], [BOOT_LO, BOOT_HI])
        qq = np.sort(np.where(np.isnan(q[1:]), 1.0, q[1:]))
        out['rivals'][f] = dict(share=float(s[0]), diff=float(s[0] - e[0]), diff_ci=(float(d[0]), float(d[1])), ratio=float(q[0]),
                                ratio_ci=(float(qq[int(np.floor(BOOT_LO / 100 * (reps - 1)))]), float(qq[int(np.ceil(BOOT_HI / 100 * (reps - 1)))])), reached=bool(m[0, 0] >= D[0] - 1e-9), dmax=float(m[0, 0]))
    return out


def mech_verdict(rep):
    """PASS | FAIL | INCOMPLETE (a column missing, or M3 not confirmed by --tests-green: DG2's INCOMPLETE). Only PASS lets `calibrate` write the file."""
    S5 = _dg2().S5
    if any(r[1] == S5.FAIL for r in rep.rows):
        return 'FAIL'
    if any(r[0] == 'M0c' or r[1] == S5.NOT_EVAL for r in rep.rows):
        return 'INCOMPLETE'
    return 'PASS'


def mech_lines(rep, version='v3'):
    v = mech_verdict(rep)
    L = [f'{r[1]:>14}  {r[0]:<4} {r[2]}' for r in rep.rows]
    L.append(f'S7 MECHANICS {v}' + ('' if v == 'PASS' else f': {vcfg(version)["calib"]} is NOT written and no ratio is read (S78_criteria.md Section 11)'))
    return v, L


# ---------------------------------------------------------------- S7: calibrate
def calibrate(df, seg, deff=None, production=False, version='v3'):
    """S7 calibration. production = True enforces the seed block 94001-94600, the 10 flyers and the regime columns (the command line sets it).
    version v5 (S78_criteria.md Section 13): the 10 flyers are e2cm5, e0cm5 + the 8 competitors; the file carries key version = 'v5' (the v3 file has no such key)."""
    c = vcfg(version)
    ours, abl_, v3s = c['ours'], c['abl'], c['v3']
    if production:
        check_seeds(seg, S7_RANGE, 'S7')
        check_flyers(df, c['flyers'])
    codes = day_codes(seg)
    flyers = sorted(df.flyer.unique())
    fds = {f: FlyerData(df, seg, f) for f in flyers}
    n = len(seg)
    if deff is None:
        deff, deff_by = estimate_deff(fds, codes)
        if c['deff'] is not None:
            deff = c['deff']          # v5b: the frozen design effect; the new estimate per flyer is only logged (deff_by_flyer)
    else:
        deff_by = {}
    mg = margin(n, deff)
    out = dict(format=FORMAT, cf=CF.tolist(), alpha=ALPHA, delta=DELTA, m=M_S8, n=n, seed_min=int(seg.seed.min()), seed_max=int(seg.seed.max()),
               deff=deff, deff_by_flyer=deff_by, margin=mg, x_max=x_max(mg), flyers={}, chosen={}, regime={}, regime_consts=regime_consts(), stop=[])
    if version != 'v3':
        out['version'] = version
    glob = {}
    for W in WV:
        glob[W] = calibrate_globals(fds, mg, W)
        for f, r in glob[W].items():
            out['flyers'].setdefault(f, {})[f'W{W}'] = r
    out['chosen'] = pick_versions(glob[W_MAIN], c['families'])
    if c['same_base']:
        out['chosen_same_base'] = pick_versions(glob[W_MAIN], c['same_base'])
    if c['twins']:                    # Section 18: the law twin of P3 and, for the W 50 secondary, the strongest member of every family at W 50
        out['chosen_twin'] = {f'W{W}': pick_versions(glob[W], c['twins'])['LAW'] for W in WV}
        out['chosen_w50'] = pick_versions(glob[50], c['families'])
    if ours in glob[W_MAIN]:
        g = glob[W_MAIN][ours]
        if g['infeasible']:
            out['stop'].append(f'{ours} INFEASIBLE at W 20 (no c <= 4 reaches the lost target): S8 is not judged; to the user')
        if g['floor']:
            out['stop'].append(f'{ours} at the grid floor c = {CF[0]:g} (logged; not a stop by itself)')
    for fam, vers in c['families'].items():
        have = [v for v in vers if v in glob[W_MAIN]]
        if have and all(glob[W_MAIN][v]['infeasible'] for v in have):
            out['stop'].append(f'family {fam}: every member INFEASIBLE (labelled; the row is not equal safety)')
    for f in v3s:
        if f not in fds:
            continue
        miss = regime_columns_ok(df, f)
        if miss:
            if production:
                raise ValueError(f'{f}: export columns missing or all-NaN for the regime secondary: {miss} (ticket s5_check tag s7: wh_n, wh_e, law_*)')
            out['regime'][f] = dict(skipped=f'columns missing: {miss}')
        else:
            out['regime'][f] = regime_fit(df, seg, fds[f], f)
    return out


def stop_lines(cal):
    ours = vcfg(cal.get('version', 'v3'))['ours']
    return [s for s in cal['stop'] if 'INFEASIBLE' in s and ours in s]


def calib_report(cal):
    L = [f'S7 calibration ({cal["format"]}): n {cal["n"]} segments seeds {cal["seed_min"]}..{cal["seed_max"]}; DEFF {cal["deff"]:g} '
         f'(n_eff {cal["margin"]["n_eff"]}, k {cal["margin"]["k_eff"]}, lost allowed on S7 a = {cal["margin"]["a"]} of {cal["n"]}); '
         f'x_max (P2 band, S8) {cal["x_max"]:g} of m_eff {cal["margin"]["m_eff"]}']
    if cal['deff_by_flyer']:
        L.append('DEFF by flyer: ' + ', '.join(f'{f} {v:.2f}' for f, v in sorted(cal['deff_by_flyer'].items())))
    L.append('flyer: c20 (lost, mean S) | c50 (lost, mean S) [floor / INFEASIBLE]')
    for f in vcfg(cal.get('version', 'v3'))['flyers']:
        if f not in cal['flyers']:
            continue
        a, b = cal['flyers'][f]['W20'], cal['flyers'][f]['W50']
        fl = lambda r: (' floor' if r['floor'] else '') + (' INFEASIBLE' if r['infeasible'] else '')  # noqa: E731
        L.append(f'  {f}: c {a["c"]:g} ({a["lost_n"]}, {a["mean_S"]:.2f} m){fl(a)} | c {b["c"]:g} ({b["lost_n"]}, {b["mean_S"]:.2f} m){fl(b)}')
    L.append('chosen member per family (W 20, mean S at its own c): ' + ', '.join(f'{k}: {v}' for k, v in cal['chosen'].items()))
    if 'chosen_same_base' in cal:
        L.append('strongest member on the SAME base as E2 (secondary S1b): ' + ', '.join(f'{k}: {v}' for k, v in cal['chosen_same_base'].items()))
    if 'chosen_twin' in cal:
        L.append(f'strongest E2 without learning (P3): W 20 {cal["chosen_twin"]["W20"]}, W 50 {cal["chosen_twin"]["W50"]}; strongest member per family at W 50 (secondary): '
                 + ', '.join(f'{k}: {v}' for k, v in cal['chosen_w50'].items()))
    for f, r in cal['regime'].items():
        if 'skipped' in r:
            L.append(f'regime {f}: {r["skipped"]}')
        else:
            L.append(f'regime {f}: k {r["k"]}, n per group {r.get("n")}, c per group {r.get("c")}, INFEASIBLE {r.get("inf")}; in-sample mean S '
                     f'{r["s7_in_sample"]["mean_S"]:.2f} m, lost {r["s7_in_sample"]["lost"]}')
    L += ['STOP: ' + s for s in cal['stop']]
    return '\n'.join(L)


# ---------------------------------------------------------------- S8: judge
def verdict(p2, labels):
    """Criteria Section 6 table. labels: family -> WIN / PAR / LOSE."""
    v = list(labels.values())
    if not p2:
        return 'CAL-FAIL'
    if 'LOSE' in v:
        return 'C1-EQ LOSE'
    if v and all(x == 'WIN' for x in v):
        return 'C1-EQ WIN'
    if 'WIN' in v:
        return 'C1-EQ PARTIAL'
    return 'C1-EQ PAR'


PAPER = {
    'C1-EQ WIN': 'claim: at equal safety E2 flies R (CI) times farther than the stronger member of each published competitor family',
    'C1-EQ PARTIAL': 'claim only against the families with WIN; parity words for PAR',
    'C1-EQ PAR': 'no "farther" claim; C2 (honesty, NEES) and C4 carry the paper (PLAN_v5 Section 8: C1 at parity or worse, C2 holds); '
                 'if C2 also fails (not evaluated here) the paper is a measurement paper (C4 only)',
    'C1-EQ LOSE': 'a family flies farther at equal safety, reported by name; paper = honest-uncertainty filter + measurement study (C2 + C4)',
    'CAL-FAIL': 'frozen c did not transfer: numbers reported, "equal safety" claim not made, NO re-calibration on S8; hypotheses only, STOP, to the user',
}


def _fmt(pt, lo, hi, lo95=None, hi95=None):
    s = f'{pt:.3f} 90 % [{lo:.3f}, {hi:.3f}]'
    return s + (f' 95 % [{lo95:.3f}, {hi95:.3f}]' if lo95 is not None else '')


def _boot(num, den, codes):
    pt, lo, hi = day_boot(num, den, codes)
    _, lo95, hi95 = day_boot(num, den, codes, pct=(BOOT_LO95, BOOT_HI95))
    return pt, lo, hi, lo95, hi95


def judge(df, seg, cal, production=False):
    """S8 judgement from the frozen calibration only. production = True enforces the seed block 93201-93800, disjoint from S7, and the 10 flyers."""
    if cal.get('format') != FORMAT:
        raise ValueError(f'calibration file format {cal.get("format")!r}, expected {FORMAT!r}')
    c_ = vcfg(cal.get('version', 'v3'))          # the version is frozen in the file (the v3 file has no key: v3)
    OURS, ABL, V3, ALL_FLYERS = c_['ours'], c_['abl'], c_['v3'], s8_flyers(cal)   # local names shadow the v3 module constants
    if cal['regime_consts'] != regime_consts():
        raise ValueError('the DG2 regime implementation differs from the one frozen at S7 (dg2_eval constants changed)')
    if stop_lines(cal):
        raise CalibStop('; '.join(stop_lines(cal)))
    if int(seg.seed.min()) <= cal['seed_max'] and int(seg.seed.max()) >= cal['seed_min']:
        raise ValueError('the S8 segment seeds overlap the S7 seed range')
    if production:
        check_seeds(seg, S8_RANGE, 'S8')
        check_flyers(df, ALL_FLYERS)
    codes = day_codes(seg)
    m = len(seg)
    flyers = set(ALL_FLYERS) if 'chosen_twin' in cal else set(cal['flyers'])
    if production and set(df.flyer.unique()) != flyers:
        raise ValueError('the S8 flyers differ from the S7 calibration flyers')
    fds = {f: FlyerData(df, seg, f) for f in flyers}
    ch = cal['chosen']
    L = []
    mg8 = dict(margin(cal['margin']['n'], cal['deff'], m=m))
    mg8['k_eff'], mg8['n_eff'] = cal['margin']['k_eff'], cal['margin']['n_eff']
    mg8['m_eff'] = max(1, int(round(m / cal['deff'])))
    xm = x_max(mg8)
    xrate = xm / mg8['m_eff']

    def S_glob(f, W):
        return S_at(fds[f], W, cal['flyers'][f][f'W{W}']['idx'])
    s2, l2 = S_glob(OURS, W_MAIN)
    lr = l2.mean()
    cp = clopper_pearson(int(l2.sum()), m)
    p2 = bool(lr <= xrate + 1e-12)
    L.append(f'S8 judgement: {m} segments, {len(np.unique(codes))} days; frozen DEFF {cal["deff"]:g}, k {cal["margin"]["k_eff"]} of n_eff {cal["margin"]["n_eff"]}')
    L.append(f'P2 careful enough: {OURS} lost {int(l2.sum())}/{m} = {lr:.4f} (Clopper-Pearson {cp[0]:.4f}-{cp[1]:.4f}) vs x_max {xm:g} of m_eff {mg8["m_eff"]} = {xrate:.4f}: '
             f'{"PASS" if p2 else "FAIL"}')
    labels, rows, R = {}, [], {}
    for fam, v in ch.items():
        sf, lf = S_glob(v, W_MAIN)
        pt, lo, hi, lo95, hi95 = _boot(s2, sf, codes)
        labels[fam] = label(lo, hi)
        R[fam] = dict(R=pt, lo=lo, hi=hi, lo95=lo95, hi95=hi95, member=v)
        flag = ('unequal safety' if abs(lf.mean() - lr) > UNEQUAL_PP else '') + (' INFEASIBLE' if cal['flyers'][v][f'W{W_MAIN}']['infeasible'] else '')
        rows.append(f'  {fam} ({v}, chosen on S7): R = {_fmt(pt, lo, hi, lo95, hi95)} {labels[fam]}{" meaningful" if lo >= MEANINGFUL_LOWER else ""}; '
                    f'lost {v} {lf.mean():.4f} vs {OURS} {lr:.4f}{"; " + flag.strip() if flag.strip() else ""}')
    L.append(f'P1 farther (R_f = mean S {OURS} / mean S of the family member chosen on S7, both at their frozen c20; day bootstrap; WIN = lower end of the 90 % interval > {WIN_LOWER:.2f}):')
    L += rows
    vd = verdict(p2, labels)
    L.append(f'VERDICT: {vd}: {PAPER[vd]}')
    p3 = None
    if 'chosen_twin' in cal:              # Section 18 item 6: tested only after P1 and P2 (fixed sequence)
        tw = cal['chosen_twin'][f'W{W_MAIN}']
        st, lt = S_glob(tw, W_MAIN)
        pt, lo, hi, lo95, hi95 = _boot(s2, st, codes)
        gate = vd == 'C1-EQ WIN'
        p3 = dict(member=tw, R=pt, lo=lo, hi=hi, tested=gate, passed=bool(gate and lo > WIN_LOWER))
        L.append(f'P3 learning in the flight against the strongest constant law ({tw}, chosen on S7): R_law = {_fmt(pt, lo, hi, lo95, hi95)}; lost {tw} {lt.mean():.4f} vs {OURS} {lr:.4f}: '
                 + ('PASS' if p3['passed'] else 'NOT SHOWN' if gate else 'NOT TESTED (P1 and P2 did not both pass); the value is descriptive'))
    # ---- secondary (non-confirmatory)
    L.append('Secondary (non-confirmatory; no multiplicity claim):')
    L.append('  S1 other members of each family, POST HOC on S8 (the gate is the member chosen on S7):')
    for fam, vers in c_['families'].items():
        for v in vers:
            if v in fds and v in ALL_FLYERS and v != ch.get(fam):
                sf, lf = S_glob(v, W_MAIN)
                pt, lo, hi = day_boot(s2, sf, codes)
                L.append(f'    {fam} ({v}): R = {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}; lost {lf.mean():.4f}')
    if 'chosen_same_base' in cal and all(v in fds for v in cal['chosen_same_base'].values()):
        L.append(f'  S1b same base as E2, member chosen on S7 (Section 15 item 5): R = {OURS} / member at their frozen c, W 20 | W 50')
        for fam, v in cal['chosen_same_base'].items():
            pt, lo, hi = day_boot(s2, S_glob(v, W_MAIN)[0], codes)
            p5, l5, h5 = day_boot(S_glob(OURS, 50)[0], S_glob(v, 50)[0], codes)
            L.append(f'    {fam} ({v}): {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)} | {p5:.3f} 90 % [{l5:.3f}, {h5:.3f}] {label(l5, h5)}')
    L.append(f'  S2 own bound (c = 1, as published), W 20: safe distance and lost per flyer; R = {OURS} / chosen member:')
    for f in ALL_FLYERS:
        if f in fds:
            so, lo_ = S_at(fds[f], W_MAIN, I_C1)
            L.append(f'    {f}: mean S {so.mean():.2f} m, lost {int(lo_.sum())}/{m} = {lo_.mean():.4f}')
    s2o, _ = S_at(fds[OURS], W_MAIN, I_C1)
    for fam, v in ch.items():
        sv, _ = S_at(fds[v], W_MAIN, I_C1)
        pt, lo, hi = day_boot(s2o, sv, codes)
        L.append(f'    own bound R {fam} ({v}): {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}')
    L.append(f'  S3 W 50 (own frozen c50), R = {OURS} / chosen member (version choice stays the W 20 one):')
    s50o, _ = S_glob(OURS, 50)
    for fam, v in ch.items():
        sf, lf = S_glob(v, 50)
        pt, lo, hi = day_boot(s50o, sf, codes)
        L.append(f'    {fam} ({v}): {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}; lost {lf.mean():.4f}')
    if 'chosen_twin' in cal:
        L.append(f'  S3b W 50 against the member that was strongest at W 50 on S7, R = {OURS} / member:')
        for fam, v in {**cal['chosen_w50'], 'LAW': cal['chosen_twin']['W50']}.items():
            sf, lf = S_glob(v, 50)
            pt, lo, hi = day_boot(s50o, sf, codes)
            L.append(f'    {fam} ({v}): {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}; lost {lf.mean():.4f}')
    if ABL in fds:
        sa, la = S_glob(ABL, W_MAIN)
        pt, lo, hi = day_boot(s2, sa, codes)
        sao, _ = S_at(fds[ABL], W_MAIN, I_C1)
        pto, loo, hio = day_boot(s2o, sao, codes)
        L.append(f'  S4 ablation R_law = {OURS} / {ABL} at equal safety: {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {"LAW-EQ" if lo > 1 else "not LAW-EQ"}; '
                 f'c {OURS} {cal["flyers"][OURS]["W20"]["c"]:g} vs {ABL} {cal["flyers"][ABL]["W20"]["c"]:g}; lost {ABL} {la.mean():.4f}; '
                 f'at the own bound: {pto:.3f} 90 % [{loo:.3f}, {hio:.3f}]')
    cl = seg['class'].astype(str).to_numpy() if 'class' in seg.columns else None
    if cl is not None:
        L.append(f'  S5 by wind class (bank label, reporting only; descriptive, strata are not powered for claims): R = {OURS} / chosen member, lost {OURS} | member')
        for c in sorted(set(cl)):
            k = cl == c
            parts = []
            for fam, v in ch.items():
                sf, lf = S_glob(v, W_MAIN)
                pt, lo, hi = day_boot(s2[k], sf[k], codes[k])
                parts.append(f'{fam} {pt:.3f} [{lo:.3f}, {hi:.3f}] ({l2[k].mean():.3f} | {lf[k].mean():.3f})')
            L.append(f'    {c} (n {int(k.sum())}): ' + '; '.join(parts))
    if 'e0p_def_hd' in fds:               # Section 19 item 5: the PX4 port with the same sensors as E2, always reported next to the three-axis one, W 20 and W 50, by class
        L.append(f'  S10 PX4 by compass (e0p_def_hd: the SAME heading sample as {OURS}; e0p_def_cm: a perfect three-axis field, more information than {OURS}; e0p_def: soft iron and motor field), R = {OURS} / member:')
        for v in ('e0p_def_hd', 'e0p_def_cm', 'e0p_def'):
            for W in WV:
                (so, _), (sf, lf) = S_glob(OURS, W), S_glob(v, W)
                parts = [('all', np.ones(m, bool))] + ([(c, cl == c) for c in sorted(set(cl))] if cl is not None else [])
                L.append(f'    {v} W {W}: ' + '; '.join(f'{nm} {q[0]:.3f} [{q[1]:.3f}, {q[2]:.3f}]' for nm, q in ((nm, day_boot(so[k], sf[k], codes[k])) for nm, k in parts)) + f'; lost {lf.mean():.4f}')
    s9 = {}
    if 'chosen_twin' in cal:
        for W in WV:
            s9[W] = equal_distance(fds, codes, OURS, cal['flyers'][OURS][f'W{W}']['idx'], [f for f in ALL_FLYERS if f != OURS], W)
            L.append(f'  S9 lost flights at EQUAL mean commanded distance, W {W}: {OURS} at its frozen c commands {s9[W]["D"]:.1f} m and loses {100 * s9[W]["ours"]:.1f} %; every rival at the same mean distance '
                     '(mixture of two neighbouring scales, matched without the loss):')
            for f, r in s9[W]['rivals'].items():
                L.append(f'    {f}: lost {100 * r["share"]:.1f} %, {100 * r["diff"]:+.1f} points 90 % [{100 * r["diff_ci"][0]:+.1f}, {100 * r["diff_ci"][1]:+.1f}], ratio {r["ratio"]:.1f} [{r["ratio_ci"][0]:.1f}, {r["ratio_ci"][1]:.1f}]'
                         + ('' if r['reached'] else f' (DOES NOT REACH the distance: at most {r["dmax"]:.1f} m)'))
    # regime scale (DG2 rule, frozen on S7)
    D2 = _dg2()
    L.append(f'  S6 regime scale (the DG2 rule: k-means k {D2.K_GROUPS} on {[c for c, _ in D2.FEATURES]}, one c per learned group, learned on S7 only and frozen; '
             f'NO finite-sample margin, so its lost rate is not equal to the main rule\'s; the band below is informational):')
    reg = {}
    for f in V3:
        fr = cal['regime'].get(f)
        if f not in fds or fr is None:
            continue
        if 'skipped' in fr or fr['k'] == 0:
            L.append(f'    {f}: not evaluated ({fr.get("skipped", "no group learned")})')
            continue
        X = D2.feature_matrix(df, seg, f, D2.FEATURES)
        s, l, g = D2.judge(regime_thaw(fr), fds[f], X, np.arange(m), W_MAIN)
        reg[f] = (s, l, g)
        sone, lone = S_glob(f, W_MAIN)
        pt, lo, hi = day_boot(s, sone, codes)
        grp = ', '.join(f'rank {fr["rank"][j]}: c {fr["c"][j]:g}, n {int((g == j).sum())}, lost {int(l[g == j].sum())}' for j in range(fr['k']))
        L.append(f'    {f}@regime: mean S {s.mean():.2f} m vs one-c {sone.mean():.2f} m, R = {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}; lost {int(l.sum())}/{m} = {l.mean():.4f} '
                 f'(one-c {lone.mean():.4f}; band {xrate:.4f}: {"inside" if l.mean() <= xrate + 1e-12 else "OUTSIDE"}); groups {grp}')
    if OURS in reg:
        s, l, _ = reg[OURS]
        for fam, v in ch.items():
            sf, lf = S_glob(v, W_MAIN)
            pt, lo, hi = day_boot(s, sf, codes)
            L.append(f'    {OURS}@regime / {fam} ({v}): {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}; lost {l.mean():.4f} vs {lf.mean():.4f}'
                     f'{"; unequal safety" if abs(l.mean() - lf.mean()) > UNEQUAL_PP else ""}')
        if ABL in reg:
            pt, lo, hi = day_boot(s, reg[ABL][0], codes)
            L.append(f'    {OURS}@regime / {ABL}@regime: {pt:.3f} 90 % [{lo:.3f}, {hi:.3f}] {label(lo, hi)}')
    L.append('  per source, NEES, true run, S7-to-S8 shrinkage, make-up, tolerance curve: s8_tables.py (S78_criteria.md Section 20 item 6); simple stop rules: s8_rivals.py (Section 16)')
    return '\n'.join(L), dict(verdict=vd, labels=labels, p2=p2, R=R, lost=float(lr), x_rate=float(xrate), p3=p3, s9=s9,
                              regime={f: dict(S=v[0], lost=v[1], g=v[2]) for f, v in reg.items()})


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    for c in ('calibrate', 'judge', 'mechanics'):
        p = sub.add_parser(c)
        p.add_argument('--features', nargs='+', required=True)
        p.add_argument('--segments', required=True)
        p.add_argument('--out', required=(c != 'calibrate'), default=None,
                       help='calibrate: required for v3; for v5 it defaults to analysis/staged/env/S7_calib_v5.json')
        if c == 'judge':
            p.add_argument('--calib', required=True)
        p.add_argument('--flights', required=True)
        p.add_argument('--tests-green', action='store_true')
        if c != 'judge':
            p.add_argument('--version', choices=sorted(VERSIONS), default='v3',
                           help='v3 (default, as frozen at s7-freeze), v5 (S78_criteria.md Section 13: e2cm5 / e0cm5 + 8 competitors), v5b (Section 15: + the 6 competitors on the strapdown base) , v5c (Section 18: + the 6 stronger rivals of fc) or v5d (Section 19: + e0p_def_hd)')
            p.add_argument('--ref-e2cm3', default=None, help='v5 / v5b only: s7v5_ref_e2cm3.csv (old e2cm3 export rows, from s7b_merge.py), used by M8s')
    a = ap.parse_args(argv)
    version = getattr(a, 'version', 'v3')
    if a.cmd == 'calibrate':
        if a.out is None:
            if version == 'v3':
                ap.error('calibrate --version v3 needs --out')
            a.out = os.path.join(HERE, '..', '..', 'analysis', 'staged', 'env', VERSIONS[version]['calib'])
        if version != 'v3' and os.path.basename(a.out) == VERSIONS['v3']['calib']:
            ap.error(f'calibrate --version {version} never writes {VERSIONS["v3"]["calib"]} (the frozen e2cm3 file)')
        if version != 'v3' and os.path.exists(a.out):
            ap.error(f'{a.out} exists: a freeze file is never overwritten')
    df = load_features(a.features)
    seg = load_segments(a.segments)
    if a.cmd in ('calibrate', 'mechanics'):
        fl = pd.read_csv(a.flights, dtype={c: str for c in _dg2().STR_COLS})
        ref = pd.read_csv(a.ref_e2cm3) if getattr(a, 'ref_e2cm3', None) else None
        if version != 'v3' and ref is None:
            print(version + ': --ref-e2cm3 not given, M8s is NOT_EVAL (INCOMPLETE): calibrate refuses')
        v, L = mech_lines(mechanics(fl, df, seg, a.tests_green, version=version, ref=ref), version)
        if a.cmd == 'mechanics' or v != 'PASS':
            txt = '\n'.join(L)
            with open(a.out if a.cmd == 'mechanics' else a.out + '.mechanics.txt', 'w') as f:
                f.write(txt + '\n')
            print(txt)
            return {'PASS': 0, 'FAIL': 1, 'INCOMPLETE': 2}[v] if a.cmd == 'mechanics' else 4
    if a.cmd == 'calibrate':
        out = calibrate(df, seg, production=True, version=version)
        with open(a.out, 'w') as f:
            json.dump(out, f, indent=1)
        txt = '\n'.join(L) + '\n' + calib_report(out)
        with open(a.out + '.txt', 'w') as f:
            f.write(txt + '\n')
        print(txt)
        print(f'calibration written: {a.out} (sha256 {hashlib.sha256(open(a.out, "rb").read()).hexdigest()})')
        return 3 if stop_lines(out) else 0
    with open(a.calib) as f:
        cal = json.load(f)
    if cal.get('version') != 'v5d':
        ap.error('S8 is judged only with S7_calib_v5d.json (S78_criteria.md Section 19)')
    fl = pd.read_csv(a.flights, dtype={c: str for c in _dg2().STR_COLS})
    rep = mechanics_s8(fl, df, seg, cal, a.tests_green)
    v = mech_verdict(rep)
    if v != 'PASS':                       # L33: an incomplete or broken S8 set prints no ratio
        txt = '\n'.join([f'{r[1]:>14}  {r[0]:<4} {r[2]}' for r in rep.rows] + [f'S8 MECHANICS {v}: no ratio is computed or printed (S78_criteria.md Sections 11 and 18, bug L33)'])
        with open(a.out, 'w') as f:
            f.write(txt + '\n')
        print(txt)
        return 4
    text, _ = judge(df, seg, cal, production=True)
    with open(a.out, 'w') as f:
        f.write(text + '\n')
    print(text)
    return 0


if __name__ == '__main__':
    sys.exit(main())
