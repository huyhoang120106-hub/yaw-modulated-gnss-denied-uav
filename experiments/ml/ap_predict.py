"""Stage AP (analysis/staged/env/AP_criteria.md): how much can a learned safe-distance predictor buy?

Input: the per-(segment, flyer) table of AP_EXPORT (MATLAB), results/env/ap_features.csv.
For each flyer and W (20, 50 m), with the true L*_W as the label (never a feature):
  fixed   one distance for all flights: the lower conformal 5 % quantile of the training L*;
  bound   the flyer's own 95 % bound scaled by c, c chosen on the training flights (largest mean safe distance with
          training danger <= 5 %), applied to the test flights (the calibrated own-bound stop, as SD's rule);
  ai_*    a lower-quantile model of log L* on the flyer's own features (only what it knows at the loss),
          conformalised by cross-conformal scores on the training flights (alpha = 5 %): primary LightGBM, logged
          linear quantile regression, sklearn gradient boosting, XGBoost, Gaussian process;
  perfect D_pred = L* (the ceiling of any predictor; not a method).
Splits: by segment (one segment = one wind record and seed; all flyers of a segment in the same fold), stratified by
class, 5 folds x R repeats. A flight's safe distance S = D_pred if D_pred < L* (stopped before the true error
exceeded W/2), else 0 (danger); for a censored L* (never exceeded in the logged pass) S = min(D_pred, L*), no danger.
Rules: analysis/staged/env/AP_criteria.md (fixed before the data were read).
"""
import argparse
import sys
import warnings

import numpy as np
import pandas as pd
from sklearn.ensemble import GradientBoostingRegressor
from sklearn.gaussian_process import GaussianProcessRegressor
from sklearn.gaussian_process.kernels import ConstantKernel, RBF, WhiteKernel
from sklearn.linear_model import QuantileRegressor
from sklearn.exceptions import ConvergenceWarning
from sklearn.model_selection import KFold, StratifiedKFold

ALPHA = 0.05            # CHECK: the predictor's target miss rate (as the 95 % bound)
Z95 = 1.6448536269514722  # SOURCE: standard normal 95 % one-sided quantile (GP lower bound)
WV = (20, 50)
OURS = 'e2o'
COMP = ['e0p', 'iaer', 'iaert', 'vb', 'vbt']
LOGGED = ['e2']
NAMES = {'e2o': 'E2 v2', 'e2': 'E2', 'e0p': 'E0 (PX4)', 'iaer': 'IAE-R', 'iaert': 'IAE-R(s)', 'vb': 'VB',
         'vbt': 'VB(s)'}
FEAT = ['r95_0', 'kd1', 'kd2', 'cal_c1', 'cal_c2', 'cal_sig1', 'cal_sig2', 'cal_rmse1', 'cal_rmse2', 'cal_wal',
        'cal_wcr', 'dn1', 'dn2', 'ram1', 'ram2', 'gq', 'gtau', 'akf_r1', 'akf_r2', 'akf_r3', 'akf_g1', 'akf_g2',
        'law_sig', 'law_T', 'law_q', 'law_sn']
MODELS = ['lgbm', 'linq', 'gbr', 'xgb', 'gp']
PRIMARY = 'lgbm'
N_INNER = 5             # CHECK: cross-conformal folds inside a training set
DANGER_MAX = 0.08       # CHECK: R-safe, 5 % plus the one-sided 95 % binomial allowance at n = 150 (5 % + 1.645 sd)


def make_model(name, seed):
    if name == 'lgbm':
        from lightgbm import LGBMRegressor
        return LGBMRegressor(objective='quantile', alpha=ALPHA, n_estimators=300, learning_rate=0.03, num_leaves=4,
                             min_child_samples=10, subsample=0.8, subsample_freq=1, colsample_bytree=0.8,
                             random_state=seed, verbose=-1)
    if name == 'xgb':
        from xgboost import XGBRegressor
        return XGBRegressor(objective='reg:quantileerror', quantile_alpha=ALPHA, n_estimators=300, max_depth=2,
                            learning_rate=0.03, subsample=0.8, colsample_bytree=0.8, min_child_weight=5,
                            random_state=seed)
    if name == 'gbr':
        return GradientBoostingRegressor(loss='quantile', alpha=ALPHA, n_estimators=200, max_depth=2,
                                         learning_rate=0.05, subsample=0.8, min_samples_leaf=10, random_state=seed)
    if name == 'linq':
        return QuantileRegressor(quantile=ALPHA, alpha=0.01, solver='highs')
    if name == 'gp':
        k = ConstantKernel(1.0) * RBF(length_scale=1.0) + WhiteKernel(1.0)
        return GaussianProcessRegressor(kernel=k, normalize_y=True, n_restarts_optimizer=2, random_state=seed)
    raise ValueError(name)


class Prep:
    """Median imputation and standardisation fitted on the training rows (for linq / gp; trees take NaN)."""

    def fit(self, X):
        self.m = np.nanmedian(X, axis=0)
        self.m[~np.isfinite(self.m)] = 0.0
        Xi = np.where(np.isnan(X), self.m, X)
        self.mu = Xi.mean(axis=0)
        self.sd = Xi.std(axis=0)
        self.sd[self.sd == 0] = 1.0
        return self

    def __call__(self, X):
        return (np.where(np.isnan(X), self.m, X) - self.mu) / self.sd


def fit_predict(name, Xtr, ytr, Xte, seed):
    """Lower-quantile prediction of log L*."""
    if name in ('linq', 'gp'):
        p = Prep().fit(Xtr)
        Xtr, Xte = p(Xtr), p(Xte)
    m = make_model(name, seed)
    with warnings.catch_warnings():
        if name == 'gp':
            warnings.simplefilter('ignore', ConvergenceWarning)   # GP kernel bounds; the fit is still used
        m.fit(Xtr, ytr)
    if name == 'gp':
        mu, sd = m.predict(Xte, return_std=True)
        return mu - Z95 * sd
    return m.predict(Xte)


def conformal_shift(scores, alpha):
    """The ceil((n+1)(1-alpha))-th smallest score (split / cross-conformal); +inf if that exceeds n."""
    s = np.sort(scores)
    k = int(np.ceil((len(s) + 1) * (1 - alpha)))
    return np.inf if k > len(s) else s[k - 1]


def ai_dpred(name, Xtr, ytr, Xte, seed):
    """Cross-conformal lower bound on log L*: out-of-fold scores q(x) - y on the training set, then the full fit."""
    sc = np.empty(len(ytr))
    for itr, iva in KFold(N_INNER, shuffle=True, random_state=seed).split(Xtr):
        sc[iva] = fit_predict(name, Xtr[itr], ytr[itr], Xtr[iva], seed) - ytr[iva]
    adj = conformal_shift(sc, ALPHA)
    q = np.clip(fit_predict(name, Xtr, ytr, Xte, seed), ytr.min(), ytr.max())   # review: no extrapolation beyond
    return np.exp(q - adj)            # the training L* range (linq gave 1e112 m)


def fixed_dpred(Ltr):
    """The lower conformal ALPHA quantile of the training L* (0 if n is too small)."""
    s = np.sort(Ltr)
    k = int(np.floor(ALPHA * (len(s) + 1)))
    return 0.0 if k < 1 else s[k - 1]


def outcome(dp, L, cen):
    """Safe distance S and danger for a predicted stop distance dp."""
    dp = np.asarray(dp, float)
    dang = (dp >= L) & (cen == 0)
    S = np.where(cen == 1, np.minimum(dp, L), np.where(dang, 0.0, dp))
    return S, dang.astype(float)


def run(df, reps, models, log=print):
    seeds_all = None
    for f in [OURS] + COMP:
        s = set(df.loc[(df.flyer == f) & df.L20.notna() & df.L50.notna(), 'seed'])
        seeds_all = s if seeds_all is None else seeds_all & s
    seeds = np.array(sorted(seeds_all))
    if len(seeds) < 30:
        raise SystemExit(f'AP: only {len(seeds)} segments have E2 v2 and all five competitors; at least 30 needed')
    cls = df.drop_duplicates('seed').set_index('seed').loc[seeds, 'cls'].values
    flyers = [OURS] + COMP + [f for f in LOGGED if (df.flyer == f).any()]
    log(f'AP: {len(seeds)} segments common to E2 v2 and the five competitors; {reps} repeats x 5 folds by segment')
    res = {}
    for f in flyers:
        d = df[df.flyer == f].set_index('seed').reindex(seeds)
        cols = [c for c in FEAT if d[c].notna().any() and d[c].nunique(dropna=True) > 1]
        X = d[cols].to_numpy(float)
        for W in WV:
            L = d[f'L{W}'].to_numpy(float)
            cen = d[f'cen{W}'].to_numpy(float)
            y = np.log(np.maximum(L, 1.0))
            ic = sorted(int(c.split('_')[1]) for c in d.columns if c.startswith(f'ds{W}_'))
            DS = d[[f'ds{W}_{i}' for i in ic]].to_numpy(float)
            DG = d[[f'dg{W}_{i}' for i in ic]].to_numpy(float)
            meths = ['fixed', 'bound'] + [f'ai_{m}' for m in models]
            acc = {m: {'S': np.zeros(len(seeds)), 'g': np.zeros(len(seeds)), 'dp': np.zeros(len(seeds))} for m in meths}
            ok = np.isfinite(L)
            for r in range(reps):
                skf = StratifiedKFold(5, shuffle=True, random_state=r)
                for tr, te in skf.split(seeds, cls):
                    tr = tr[ok[tr]]
                    te = te[ok[te]]
                    dpf = np.full(len(te), fixed_dpred(L[tr]))
                    # own bound: c with the largest mean training S at training danger <= ALPHA
                    Str = np.nanmean(DS[tr] * (1 - DG[tr]), axis=0)
                    gtr = np.nanmean(DG[tr], axis=0)
                    okc = np.where(gtr <= ALPHA)[0]
                    jc = okc[np.argmax(Str[okc])] if len(okc) else int(np.argmin(gtr))
                    out = {'fixed': (*outcome(dpf, L[te], cen[te]), dpf),
                           'bound': (DS[te, jc] * (1 - DG[te, jc]), DG[te, jc], DS[te, jc])}
                    for m in models:
                        dp = ai_dpred(m, X[tr], y[tr], X[te], 1000 * r + 7)
                        out[f'ai_{m}'] = (*outcome(dp, L[te], cen[te]), dp)
                    for m, (S, g, dp) in out.items():
                        acc[m]['S'][te] += S / reps
                        acc[m]['g'][te] += g / reps
                        acc[m]['dp'][te] += dp / reps
            acc['perfect'] = {'S': L.copy(), 'g': np.zeros(len(seeds)), 'dp': L.copy()}
            for m in acc:
                for key in ('S', 'g', 'dp'):
                    acc[m][key] = np.where(ok, acc[m][key], np.nan)   # review: missing segments are not zeros
            for m in acc:
                acc[m]['ecal'] = np.abs(acc[m]['dp'] - L)
                acc[m]['over'] = np.maximum(acc[m]['dp'] - L, 0) * (cen == 0)
                acc[m]['cons'] = np.maximum(L - acc[m]['dp'], 0)
            res[(f, W)] = {'acc': acc, 'L': L, 'cols': cols}
    return seeds, cls, res


def group_index(groups):
    """The indices of each group (one label per index), for CLUSTER_DRAW; None stays None."""
    if groups is None:
        return None
    g = np.asarray(groups)
    return [np.flatnonzero(g == x) for x in np.unique(g)]


def cluster_draw(rng, n, idx=None):
    """One bootstrap resample of 0..n-1: i.i.d. indices, or (idx = GROUP_INDEX(groups)) whole groups drawn with
    replacement, so segments cut from the same wind day stay together (stage RN revision 6)."""
    if idx is None:
        return rng.integers(0, n, n)
    return np.concatenate([idx[j] for j in rng.integers(0, len(idx), len(idx))])


def boot_ratio(a, b, nb=2000, seed=20261130, groups=None):
    rng = np.random.default_rng(seed)
    n = len(a)
    r = np.empty(nb)
    gi = group_index(groups)
    for i in range(nb):
        k = cluster_draw(rng, n, gi)
        r[i] = a[k].mean() / b[k].mean()
    return a.mean() / b.mean(), np.quantile(r, 0.025), np.quantile(r, 0.975)


def mn(a):
    """Mean over the finite entries (a logged flyer's missing segments are NaN)."""
    return float(np.nanmean(a))


def report(seeds, cls, res, models, log=print):
    out = {}
    for W in WV:
        log(f'\nW {W} m: flyer | method | mean safe distance S [m] | danger % | E_cal [m] (over / conservative) | mean D_pred [m]')
        for f in [OURS] + COMP + LOGGED:
            if (f, W) not in res:
                continue
            acc = res[(f, W)]['acc']
            for m in acc:
                a = acc[m]
                log(f'  {NAMES[f]:9s} | {m:9s} | {mn(a["S"]):6.1f} | {100 * mn(a["g"]):5.1f} | '
                    f'{mn(a["ecal"]):6.1f} ({mn(a["over"]):5.1f} / {mn(a["cons"]):5.1f}) | {mn(a["dp"]):6.1f}')
        A = res[(OURS, W)]['acc']
        ai = A[f'ai_{PRIMARY}']['S']
        gai = mn(A[f'ai_{PRIMARY}']['g'])
        base_m = max(['bound', 'fixed'], key=lambda m: mn(A[m]['S']))
        rh = boot_ratio(ai, A[base_m]['S'])
        best = max(((f, m) for f in COMP for m in ['fixed', 'bound', f'ai_{PRIMARY}']),
                   key=lambda fm: mn(res[(fm[0], W)]['acc'][fm[1]]['S']))
        re_ = boot_ratio(ai, res[(best[0], W)]['acc'][best[1]]['S'])
        bestp = max(((f, m) for f in COMP for m in ['fixed', 'bound']),
                    key=lambda fm: mn(res[(fm[0], W)]['acc'][fm[1]]['S']))
        rpub = boot_ratio(ai, res[(bestp[0], W)]['acc'][bestp[1]]['S'])
        rp = boot_ratio(A['perfect']['S'], ai)
        log(f'  -> E2 v2 + AI ({PRIMARY}): danger {100 * gai:.1f} %; / its best plain method ({base_m}) {rh[0]:.2f} '
            f'[{rh[1]:.2f}, {rh[2]:.2f}]; / best competitor ({NAMES[best[0]]}, {best[1]}) {re_[0]:.2f} '
            f'[{re_[1]:.2f}, {re_[2]:.2f}]; perfect / E2 v2 + AI {rp[0]:.2f} [{rp[1]:.2f}, {rp[2]:.2f}]')
        log(f'     vs the competitors as published (no AI; best of fixed / own bound: {NAMES[bestp[0]]}, {bestp[1]}): '
            f'{rpub[0]:.2f} [{rpub[1]:.2f}, {rpub[2]:.2f}]')
        for c in ['light', 'moderate', 'strong']:
            k = cls == c
            log(f'     [logged] {c}: E2 v2 + AI S {mn(ai[k]):.1f} m (danger {100 * mn(A[f"ai_{PRIMARY}"]["g"][k]):.1f} %); '
                f'{base_m} {mn(A[base_m]["S"][k]):.1f} m; best competitor {mn(res[(best[0], W)]["acc"][best[1]]["S"][k]):.1f} m')
        out[W] = {'danger': gai, 'help': rh, 'edge': re_, 'best': best, 'perfect': rp, 'edge_pub': rpub, 'best_pub': bestp}
    safe = all(out[W]['danger'] <= DANGER_MAX for W in WV)
    helps = all(out[W]['help'][0] >= 1.15 and out[W]['help'][1] > 1 for W in WV)
    decisive = all(out[W]['edge'][0] >= 2 and out[W]['edge'][1] > 1.5 for W in WV)
    clear = all(out[W]['edge'][0] >= 1.25 and out[W]['edge'][1] > 1 for W in WV)
    dpub = all(out[W]['edge_pub'][0] >= 2 and out[W]['edge_pub'][1] > 1.5 for W in WV)
    cpub = all(out[W]['edge_pub'][0] >= 1.25 and out[W]['edge_pub'][1] > 1 for W in WV)
    log(f'\nR-safe (danger of E2 v2 + AI <= {100 * DANGER_MAX:.0f} % at both W): {"PASS" if safe else "FAIL"}')
    log(f'R-help (/ its best plain method >= 1.15, CI lower > 1, both W): {"PASS" if helps else "FAIL"}')
    log(f'R-edge (/ best competitor): decisive (>= 2, CI lower > 1.5) {"yes" if decisive else "no"}; '
        f'clear (>= 1.25, CI lower > 1) {"yes" if clear else "no"}')
    log(f'R-edge-pub (/ best competitor as published, no AI): decisive {"yes" if dpub else "no"}; '
        f'clear {"yes" if cpub else "no"}')
    if not safe:
        dec = 'STOP: the predictor is not safe enough (hypotheses only)'
    elif helps and decisive:
        dec = 'AI predictor with a decisive edge'
    elif helps and clear:
        dec = 'AI predictor with a clear edge'
    elif helps:
        dec = 'AI helps ours, no edge over the competitors\' best'
    else:
        dec = 'AI does not add over the own bound / fixed distance'
    log(f'AP decision (AP_criteria.md): {dec}')
    return {'safe': safe, 'helps': helps, 'decisive': decisive, 'clear': clear, 'decisive_pub': dpub, 'clear_pub': cpub,
            'decision': dec, 'W': out}


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('csv', nargs='?', default='results/env/ap_features.csv')
    ap.add_argument('--reps', type=int, default=10)
    ap.add_argument('--models', default=','.join(MODELS))
    a = ap.parse_args(argv)
    models = a.models.split(',')
    assert PRIMARY in models
    df = pd.read_csv(a.csv)
    seeds, cls, res = run(df, a.reps, models)
    return report(seeds, cls, res, models)


if __name__ == '__main__':
    main()
    sys.exit(0)
