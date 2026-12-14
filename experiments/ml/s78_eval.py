"""S7 calibration and S8 judgement at EQUAL SAFETY (analysis/staged/env/S78_criteria_draft.md; user decisions 2026-12-14).

  python3 -I s78_eval.py calibrate --features s7_a.csv [s7_b.csv ...] --segments s7_segments.csv --out calib.json
  python3 -I s78_eval.py judge     --features s8_a.csv [...]          --segments s8_segments.csv --calib calib.json --out report.txt

--features : P3N_EXPORT tables (one row per entered flight: seed, flyer, cls, r95_0, ..., L20, ds20_1, dg20_1, ...). The stop-scale grid is
             the 3D export's CF = 0.1:0.1:4 (config/p3n_export_params.m); the CSV does not store it, so the column count is checked.
--segments : CSV with columns seed, source, day: ALL segments of the set (the paired set). A segment without an export row of a flyer is a
             non-entry or failed flight: LOST at every c with S = 0 (draft Section 1). No seed is embedded here: the files carry them.
Reads no truth: the only inputs are the export columns; map features come from a whitelist (draft Section 12.2).
Python 3, numpy / pandas / scipy only; run with python3 -I.
"""
import argparse
import hashlib
import json
import sys

import numpy as np
import pandas as pd
from scipy.stats import betabinom, spearmanr

# ---- settings (CHECK = decided in the draft / by the director 2026-12-14; fixed before any S7 flight) ----
CF = np.round(np.arange(1, 41) * 0.1, 1)  # CHECK: stop scales of the export, config/p3n_export_params.m CF = 0.1:0.1:4
I_C1 = int(np.where(CF == 1.0)[0][0])     # index of c = 1 (0-based)
WV = (20, 50)                             # CHECK: W 20 judged, W 50 logged
W_MAIN = 20
ALPHA = 0.05                              # CHECK: target lost rate (user)
DELTA = 0.10                              # CHECK: probability that S8 shows more than alpha lost (user 2026-12-14)
M_S8 = 600                                # CHECK: number of S8 segments (PLAN_v5)
DEFF_MAX = 4.0                            # CHECK: clip of the common design effect (draft 3.4, GIẢ THUYẾT)
XMAX_Q = 0.95                             # CHECK: P2 / M3 band quantile of the Beta-Binomial lost count
TIE_M = 0.1                               # CHECK: [m] two versions with scores this close are tied (draft 3.2 item 5)
WIN_LOWER = 1.00                          # CHECK: CI lower bound that makes WIN (director 2026-12-14)
MEANINGFUL_LOWER = 1.10                   # CHECK: reported label of P1
USEFUL_LOWER = 1.05                       # CHECK: reported label of M1
UNEQUAL_PP = 0.02                         # CHECK: lost rates of f and e2cm differing by more than this are flagged
BOOT_REPS = 2000                          # CHECK: day-block bootstrap
BOOT_SEED = 20261214                      # NUMERIC: bootstrap RNG (not a flight seed)
RIDGE = 1.0                               # CHECK: ridge lambda of the map shape
CV_FOLDS = 5                              # CHECK: day-grouped folds
CV_GAIN = 0.05                            # CHECK: CV R^2 gain needed to accept a feature
MAX_FEAT = 2                              # CHECK: at most two features
Z_CLIP = 2.5                              # CHECK: clip of the normal scores
CSTAR_CAP = 4.0                           # CHECK: c* = inf is set to the ceiling when fitting the shape
MAP_TAG = 's7map'                         # CHECK: salt of the day split hash
OURS, ABL = 'e2cm', 'e0cm'
FAMILIES = {'IAE-R': ['iaer', 'iaer100'], 'IAE-R(s)': ['iaert', 'iaert100'], 'VB': ['vb'], 'VB(s)': ['vbt'], 'PX4': ['e0p', 'e0p_def']}
# first of a family list wins ties (shorter window; e0p over e0p_def), draft 3.2 item 5

WL_COMMON = ('r95_0', 'kd1', 'kd2', 'dn1', 'dn2', 'ram1', 'ram2', 'gq', 'gtau')   # draft 12.2 item 2
WL_OWN_EXTRA = ('cal_c1', 'cal_c2', 'cal_sig1', 'cal_sig2', 'cal_rmse1', 'cal_rmse2', 'cal_wal', 'cal_wcr', 'akf_r1', 'akf_r2', 'akf_r3',
                'akf_g1', 'akf_g2', 'akf_b', 'akf_g3', 'law_sig', 'law_T', 'law_q', 'law_sn', 'law_v_sig', 'law_v_T', 'law_v_q')
WHITELIST = {'COMMON': WL_COMMON, 'OWN': WL_COMMON + WL_OWN_EXTRA}   # a whitelist, not a blacklist: anything else is refused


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


def level_q(scores, mg):
    """The k-th smallest score such that at most mg['a'] scores exceed it (ONE function for the global c and the map level)."""
    s = np.sort(np.asarray(scores, float))
    a = mg['a']
    if len(s) == 0:
        return np.inf
    return float(s[len(s) - a - 1]) if a < len(s) else float(s[0])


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


def day_split(keys, tag=MAP_TAG):
    """Boolean mask: True = part A (first half of the days sorted by SHA-256 of '<source>|<day>|<tag>'), False = B. Whole days."""
    keys = np.asarray(keys)
    uniq = sorted(set(keys.tolist()))
    order = sorted(uniq, key=lambda k: hashlib.sha256(f'{k}|{tag}'.encode()).hexdigest())
    a_days = set(order[:len(order) // 2])
    return np.array([k in a_days for k in keys])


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


def pick_versions(glob):
    """Stronger version per family by the mean safe distance at its calibrated c (draft Section 4). Families with no data are skipped."""
    out = {}
    for fam, vers in FAMILIES.items():
        have = [v for v in vers if v in glob]
        if not have:
            continue
        best = have[0]
        for v in have[1:]:
            a, b = glob[best], glob[v]
            if a['infeasible'] != b['infeasible']:
                best = v if a['infeasible'] else best
            elif abs(b['mean_S'] - a['mean_S']) > TIE_M and b['mean_S'] > a['mean_S']:
                best = v
        out[fam] = best
    return out


# ---------------------------------------------------------------- map (draft Section 12)
def check_features(cols, mode):
    bad = [c for c in cols if c not in WHITELIST[mode]]
    if bad:
        raise ValueError(f'columns refused as map features (not on the {mode} whitelist): {bad}')


def feature_pool(fds, mask_a, mode, requested=None):
    """COMMON: whitelisted columns that are non-constant and non-NaN on part A (entered rows) for EVERY flyer; OWN: per flyer.
    `requested` (optional) is checked against the whitelist first: anything else is refused."""
    if requested is not None:
        check_features(requested, mode)
    cand = list(requested) if requested is not None else list(WHITELIST[mode])

    def usable(fd, c):
        if c not in fd.feat.columns:
            return False
        v = fd.feat[c].to_numpy(float)[mask_a & fd.entered]
        return len(v) > 1 and not np.isnan(v).any() and np.ptp(v) > 0
    if mode == 'COMMON':
        keep = [c for c in cand if all(usable(fd, c) for fd in fds.values())]
        return {f: keep for f in fds}
    return {f: [c for c in cand if usable(fd, c)] for f, fd in fds.items()}


def rank_normal(ref, x):
    """Normal scores of x against the sorted reference values (mid-ranks), clipped; NaN -> 0."""
    ref = np.sort(np.asarray(ref, float))
    x = np.asarray(x, float)
    r = (np.searchsorted(ref, x, 'left') + np.searchsorted(ref, x, 'right')) / 2.0
    from scipy.stats import norm
    z = np.clip(norm.ppf((r + 0.5) / (len(ref) + 1)), -Z_CLIP, Z_CLIP)
    return np.where(np.isnan(x), 0.0, z)


def _ridge(Z, y):
    mu = y.mean()
    zc = Z - Z.mean(axis=0)
    beta = np.linalg.solve(zc.T @ zc + RIDGE * np.eye(Z.shape[1]), zc.T @ (y - mu))
    return beta


def _cv_r2(Z, y, folds):
    pred = np.empty_like(y)
    for f in np.unique(folds):
        te = folds == f
        tr = ~te
        if Z.shape[1] == 0 or tr.sum() < 3:
            pred[te] = y[tr].mean() if tr.any() else 0.0
        else:
            beta = _ridge(Z[tr], y[tr])
            pred[te] = y[tr].mean() + (Z[te] - Z[tr].mean(axis=0)) @ beta
    return 1 - ((y - pred) ** 2).sum() / max(((y - y.mean()) ** 2).sum(), 1e-12)


def fit_shape(Xa, cstar_a, groups, names):
    """Forward selection (<= MAX_FEAT) on day-grouped CV R^2 of log c*, ridge fit. Xa: rank-normalised (n x p). -> dict names, coef, null, cv_r2."""
    y = np.log(np.minimum(np.asarray(cstar_a, float), CSTAR_CAP))
    gu = sorted(set(np.asarray(groups).tolist()), key=lambda k: hashlib.sha256(f'{k}|cv'.encode()).hexdigest())
    fold_of = {g: i % CV_FOLDS for i, g in enumerate(gu)}
    folds = np.array([fold_of[g] for g in np.asarray(groups).tolist()])
    sel, best = [], _cv_r2(np.zeros((len(y), 0)), y, folds)
    while len(sel) < MAX_FEAT:
        cand = [(_cv_r2(Xa[:, sel + [j]], y, folds), j) for j in range(Xa.shape[1]) if j not in sel]
        if not cand:
            break
        r2, j = max(cand)
        if r2 - best < CV_GAIN:
            break
        sel.append(j)
        best = r2
    coef = _ridge(Xa[:, sel], y).tolist() if sel else []
    return dict(names=[names[j] for j in sel], coef=coef, null=len(sel) == 0, cv_r2=float(best))


def g_of(fd, shape):
    names = shape.get('features', shape.get('names'))
    if shape['null'] or not names:
        return np.ones(fd.n)
    z = np.column_stack([rank_normal(shape['ref'][c], fd.feat[c].to_numpy(float)) for c in names])
    return np.exp(z @ np.asarray(shape['coef']))


def deploy_idx(g, q):
    """c(x) = q g(x), rounded UP to the grid, clipped to [CF[0], CF[-1]] (draft 12.2 item 5)."""
    c = np.clip(q * g, CF[0], CF[-1]) if np.isfinite(q) else np.full(len(g), CF[-1])
    return np.minimum(np.searchsorted(CF, c - 1e-9, 'left'), len(CF) - 1)


def build_map(fd, mode, names_pool, mask_a, codes, mg_fn, W=W_MAIN):
    """Shape on A (entered rows), level q on B (non-entries enter B's scores as +inf). mg_fn(n_B) -> margin dict."""
    cs = fd.cstar(W)
    a_rows = mask_a & fd.entered
    shape = dict(names=[], coef=[], null=True, cv_r2=0.0, ref={})
    if names_pool:
        ref = {c: np.sort(fd.feat[c].to_numpy(float)[a_rows]).tolist() for c in names_pool}
        Xa = np.column_stack([rank_normal(ref[c], fd.feat[c].to_numpy(float)[a_rows]) for c in names_pool])
        shape = fit_shape(Xa, cs[a_rows], codes[a_rows], names_pool)
        shape['ref'] = {c: ref[c] for c in shape['names']}
    b = ~mask_a
    mg = mg_fn(int(b.sum()))
    g = g_of(fd, shape)
    with np.errstate(divide='ignore', invalid='ignore'):
        sc = np.where(np.isfinite(cs), cs / g, np.inf)[b]
    q = level_q(sc, mg)
    return dict(mode=mode, features=shape['names'], coef=shape['coef'], null=shape['null'], cv_r2=shape['cv_r2'], ref=shape['ref'],
                q=q if np.isfinite(q) else None, k_eff=mg['k_eff'], n_eff=mg['n_eff'], m_eff=mg['m_eff'], a=mg['a'], n_A=int(mask_a.sum()),
                n_B=int(b.sum()), infeasible=not np.isfinite(q), deff=mg['deff'])


def map_apply(fd, mp, W=W_MAIN):
    """-> (grid index per segment, g, S, lost) of a stored map on a FlyerData."""
    g = g_of(fd, mp)
    idx = deploy_idx(g, np.inf if mp['q'] is None else mp['q'])
    s, l = S_at(fd, W, idx)
    return idx, g, s, l


# ---------------------------------------------------------------- bootstrap
def day_boot(num, den, codes, reps=BOOT_REPS, seed=BOOT_SEED):
    """Ratio of means sum(num) / sum(den) with a day-block bootstrap (percentile 95 % CI). -> point, lo, hi."""
    codes = np.asarray(codes)
    u, inv = np.unique(codes, return_inverse=True)
    gn = np.bincount(inv, weights=num, minlength=len(u))
    gd = np.bincount(inv, weights=den, minlength=len(u))
    pt = gn.sum() / gd.sum() if gd.sum() > 0 else np.nan
    rng = np.random.default_rng(seed)
    ix = rng.integers(0, len(u), (reps, len(u)))
    with np.errstate(divide='ignore', invalid='ignore'):
        r = gn[ix].sum(1) / gd[ix].sum(1)
    r = r[np.isfinite(r)]
    if len(r) == 0:
        return float(pt), np.nan, np.nan
    return float(pt), float(np.percentile(r, 2.5)), float(np.percentile(r, 97.5))


def label(lo, hi, win=WIN_LOWER):
    if not np.isfinite(lo):
        return 'PAR'
    return 'WIN' if lo > win else ('LOSE' if hi < 1.0 else 'PAR')


def clopper_pearson(x, n, a=0.05):
    from scipy.stats import beta
    lo = 0.0 if x == 0 else beta.ppf(a / 2, x, n - x + 1)
    hi = 1.0 if x == n else beta.ppf(1 - a / 2, x + 1, n - x)
    return float(lo), float(hi)


# ---------------------------------------------------------------- S7: calibrate
def calibrate(df, seg, deff=None):
    codes = day_codes(seg)
    flyers = sorted(df.flyer.unique())
    fds = {f: FlyerData(df, seg, f) for f in flyers}
    n = len(seg)
    if deff is None:
        deff, deff_by = estimate_deff(fds, codes)
    else:
        deff_by = {}
    mg = margin(n, deff)
    out = dict(cf=CF.tolist(), alpha=ALPHA, delta=DELTA, m=M_S8, n=n, deff=deff, deff_by_flyer=deff_by, margin=mg, x_max=x_max(mg),
               flyers={}, chosen={}, maps={})
    glob = {}
    for W in WV:
        glob[W] = calibrate_globals(fds, mg, W)
        for f, r in glob[W].items():
            out['flyers'].setdefault(f, {})[f'W{W}'] = r
    out['chosen'] = pick_versions(glob[W_MAIN])
    mask_a = day_split(day_keys(seg))
    out['split'] = dict(tag=MAP_TAG, n_A=int(mask_a.sum()), n_B=int((~mask_a).sum()))
    mg_fn = lambda nb: margin(nb, deff)  # noqa: E731
    for mode in ('COMMON', 'OWN'):
        pools = feature_pool(fds, mask_a, mode)
        for f, fd in fds.items():
            out['maps'].setdefault(f, {}).setdefault(f'W{W_MAIN}', {})[mode] = build_map(fd, mode, pools[f], mask_a, codes, mg_fn)
    return out


# ---------------------------------------------------------------- S8: judge
def verdict(p2, labels):
    """Draft Section 6 table. labels: family -> WIN / PAR / LOSE."""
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
    'C1-EQ WIN': 'claim: at equal safety E2 flies R (CI) times farther than each published competitor',
    'C1-EQ PARTIAL': 'claim only against the families with WIN; parity words for PAR',
    'C1-EQ PAR': 'no "farther" claim; C2 (honesty, NEES) and C4 carry the paper (PLAN_v5 Section 8: C1 at parity or worse, C2 holds); '
                 'if C2 also fails (not evaluated here) the paper is a measurement paper (C4 only)',
    'C1-EQ LOSE': 'a family flies farther at equal safety, reported by name; paper = honest-uncertainty filter + measurement study (C2 + C4)',
    'CAL-FAIL': 'frozen c did not transfer: numbers reported, "equal safety" claim not made, NO re-calibration on S8; hypotheses only, STOP, to the user',
}


def judge(df, seg, cal):
    codes = day_codes(seg)
    m = len(seg)
    flyers = set(cal['flyers'])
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
    # P2
    lr = l2.mean()
    cp = clopper_pearson(int(l2.sum()), m)
    p2 = bool(lr <= xrate + 1e-12)
    L.append(f'S8 judgement: {m} segments, {len(np.unique(codes))} days; frozen DEFF {cal["deff"]:g}, k {cal["margin"]["k_eff"]} of n_eff {cal["margin"]["n_eff"]}')
    L.append(f'P2 careful enough: {OURS} lost {int(l2.sum())}/{m} = {lr:.4f} (Clopper-Pearson {cp[0]:.4f}-{cp[1]:.4f}) vs x_max {xm:g} of m_eff {mg8["m_eff"]} = {xrate:.4f}: '
             f'{"PASS" if p2 else "FAIL"}')
    labels, rows = {}, []
    for fam, v in ch.items():
        sf, lf = S_glob(v, W_MAIN)
        pt, lo, hi = day_boot(s2, sf, codes)
        labels[fam] = label(lo, hi)
        flag = ('unequal safety' if abs(lf.mean() - lr) > UNEQUAL_PP else '') + (' INFEASIBLE' if cal['flyers'][v][f'W{W_MAIN}']['infeasible'] else '')
        rows.append(f'  {fam} ({v}): R = {pt:.3f} [{lo:.3f}, {hi:.3f}] {labels[fam]}{" meaningful" if lo >= MEANINGFUL_LOWER else ""}; '
                    f'lost f {lf.mean():.4f} vs {OURS} {lr:.4f}{"; " + flag.strip() if flag.strip() else ""}')
    L.append('P1 farther (R_f = mean S e2cm / mean S f at frozen c20, day bootstrap, WIN = lower > %.2f):' % WIN_LOWER)
    L += rows
    vd = verdict(p2, labels)
    L.append(f'VERDICT: {vd}: {PAPER[vd]}')
    # secondary: own bound, W 50, ablation
    L.append('Secondary (non-confirmatory):')
    for f in sorted(fds):
        so, lo_ = S_at(fds[f], W_MAIN, I_C1)
        L.append(f'  own bound c = 1 W20 {f}: mean S {so.mean():.2f} lost {lo_.mean():.4f}')
    s50o, _ = S_glob(OURS, 50)
    for fam, v in ch.items():
        sf, _ = S_glob(v, 50)
        pt, lo, hi = day_boot(s50o, sf, codes)
        L.append(f'  W50 (own frozen c50) {fam} ({v}): R = {pt:.3f} [{lo:.3f}, {hi:.3f}] {label(lo, hi)}')
    if ABL in fds:
        sa, _ = S_glob(ABL, W_MAIN)
        pt, lo, hi = day_boot(s2, sa, codes)
        L.append(f'  ablation R_law = {OURS} / {ABL}: {pt:.3f} [{lo:.3f}, {hi:.3f}] {"LAW-EQ" if lo > 1 else "not LAW-EQ"}; c {OURS} {cal["flyers"][OURS]["W20"]["c"]:g} vs {ABL} {cal["flyers"][ABL]["W20"]["c"]:g}')
    L.append('  not implemented here: NEES / L* tables (7.3), oracle-class c (7.4), per class / source (7.6), dev-to-test shrinkage (7.7)')
    # map endpoints M1-M4
    L.append('Safety map (draft 12.3):')
    maps = cal['maps']
    res = {}
    for mode in ('COMMON', 'OWN'):
        for f in sorted(fds):
            mp = maps.get(f, {}).get(f'W{W_MAIN}', {}).get(mode)
            if mp is None:
                continue
            idx, g, s, l = map_apply(fds[f], mp)
            mg_m = dict(n_eff=mp['n_eff'], k_eff=mp['k_eff'], m_eff=max(1, int(round(m / mp['deff']))))
            xr = x_max(mg_m) / mg_m['m_eff']
            res[(mode, f)] = dict(S=s, lost=l, idx=idx, g=g, m3=bool(l.mean() <= xr + 1e-12), xr=xr)
    for mode in ('COMMON', 'OWN'):
        if (mode, OURS) not in res:
            continue
        r = res[(mode, OURS)]
        pt, lo, hi = day_boot(r['S'], s2, codes)
        lab = 'MAP-WIN' if lo > WIN_LOWER else ('MAP-LOSE' if hi < 1 else 'MAP-PAR')
        L.append(f'  M1 {mode} {OURS}: R_map = {pt:.3f} [{lo:.3f}, {hi:.3f}] {lab}{" useful" if lo >= USEFUL_LOWER else ""}; features {maps[OURS]["W20"][mode]["features"] or "none (null map)"}; '
                 f'M3 lost {r["lost"].mean():.4f} <= {r["xr"]:.4f}: {"PASS" if r["m3"] else "FAIL"}')
        if mode == 'COMMON':
            success = r['m3'] and lo > WIN_LOWER
            L.append(f'  MAP SUCCESS (M3 for {OURS} and MAP-WIN): {"YES" if success else "NO"}')
        for fam, v in ch.items():
            if (mode, v) not in res:
                continue
            rf = res[(mode, v)]
            pt, lo, hi = day_boot(rf['S'], fds[v].S[W_MAIN][np.arange(m), cal['flyers'][v]['W20']['idx']], codes)
            p2m, l2m, h2m = day_boot(r['S'], rf['S'], codes)
            L.append(f'    competitor {fam} ({v}): own map / global R = {pt:.3f} [{lo:.3f}, {hi:.3f}]; M2 {OURS}-map / {v}-map = {p2m:.3f} [{l2m:.3f}, {h2m:.3f}] '
                     f'{label(l2m, h2m)}; M3 lost {rf["lost"].mean():.4f} {"PASS" if rf["m3"] else "FAIL"}')
        fd = fds[OURS]
        cs = fd.cstar(W_MAIN)
        okc = np.isfinite(cs) & fd.entered
        rho = spearmanr(r['g'][okc], cs[okc])[0] if okc.sum() > 2 and np.ptp(r['g'][okc]) > 0 and np.ptp(cs[okc]) > 0 else float('nan')
        gi = cal['flyers'][OURS]['W20']['idx']
        L.append(f'  M4 {mode} {OURS}: Spearman(g, c*) {rho:.3f}; share c(x) < global c {np.mean(r["idx"] < gi):.3f}, > {np.mean(r["idx"] > gi):.3f}')
    return '\n'.join(L), dict(verdict=vd, labels=labels, p2=p2)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    for c in ('calibrate', 'judge'):
        p = sub.add_parser(c)
        p.add_argument('--features', nargs='+', required=True)
        p.add_argument('--segments', required=True)
        p.add_argument('--out', required=True)
        if c == 'judge':
            p.add_argument('--calib', required=True)
    a = ap.parse_args(argv)
    df = load_features(a.features)
    seg = load_segments(a.segments)
    if a.cmd == 'calibrate':
        out = calibrate(df, seg)
        with open(a.out, 'w') as f:
            json.dump(out, f, indent=1)
        print(f'calibration written: {a.out}; DEFF {out["deff"]:g}; k {out["margin"]["k_eff"]}; chosen {out["chosen"]}')
    else:
        with open(a.calib) as f:
            cal = json.load(f)
        text, _ = judge(df, seg, cal)
        with open(a.out, 'w') as f:
            f.write(text + '\n')
        print(text)
    return 0


if __name__ == '__main__':
    sys.exit(main())
