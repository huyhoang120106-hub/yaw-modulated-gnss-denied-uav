"""Stage WS (analysis/staged/env/WS_criteria.md; PLAN_v5 S0): the root check on measured wind, no flight.

For each quality-passed dev segment: a loss at T_LOSS s; the vehicle's stand-in wind estimate (the measured wind,
first-order low-passed with tau_e, plus white noise sigma_n, at 1 Hz) over the HIST s before it; four predictors of
the wind after the loss (B1 hold, B2 hold the 60 s mean, S1 single-scale Gauss-Markov + mean random walk, M multi-
scale Gauss-Markov layers), each fitted on the history only; the wind-only drift dp(tau) = int (w_true - w_hat) dt
against the unfiltered measured wind; honesty rho = median NEES / 1.386 under the predictor's own covariance.
Usage:
  python3 ws_check.py <segments dir> [--case main|te1|te10|sn0|sn1] [--max N]
"""
import csv
import math
import os
import sys

import numpy as np
import scipy.io
from scipy.optimize import nnls

FS = 20.0               # [Hz] segment rate (WD)
T_LOSS = 1000.0         # [s] CHECK: WS_criteria.md
HIST = 600.0            # [s] CHECK: history before the loss
TAUS = (30, 60, 120, 300)   # [s] CHECK: horizons
TAU_E = 3.0             # [s] RANGE: low-pass of the stand-in estimate (cases 1, 10 s)
SIG_N = 0.5             # [m/s] RANGE: white noise of the stand-in estimate per axis (cases 0, 1 m/s)
Q_WBAR = 0.01           # [m/s/sqrt(s)] SOURCE: config/params_default.m e.q_wbar (S1's mean random walk)
M_TAUS = (2.0, 10.0, 60.0, 300.0)   # [s] CHECK: E2's layer grid (WS_criteria.md)
S1_LAGS = np.unique(np.round(np.logspace(0, math.log10(60), 15)).astype(int))     # [s] CHECK
M_LAGS = np.unique(np.round(np.logspace(0, math.log10(300), 30)).astype(int))     # [s] CHECK
S1_TGRID = np.logspace(math.log10(0.5), math.log10(300), 60)                       # [s] NUMERIC: S1's tau grid
B2_WIN = 60             # [s] CHECK: B2's mean window
P0_MEAN = 100.0         # [m^2/s^2] NUMERIC: broad prior of the mean wind
MED_CHI2 = 1.386        # [-] median of chi2 with 2 dof
SEED = 92650            # [-] CHECK: the estimate-noise draws (dev block I's last seed; no flight uses this stream)
CASES = {'main': (TAU_E, SIG_N), 'te1': (1.0, SIG_N), 'te10': (10.0, SIG_N), 'sn0': (TAU_E, 0.0), 'sn1': (TAU_E, 1.0)}


def lowpass(w, tau, fs):
    a = math.exp(-1.0/(tau*fs))
    y = np.empty_like(w)
    acc = w[:, 0].copy()
    for k in range(w.shape[1]):
        acc = a*acc + (1 - a)*w[:, k]
        y[:, k] = acc
    return y


def struct_fn(y, lags):
    """Structure function of a 1 Hz series (2 x n), averaged over both axes."""
    return np.array([np.mean((y[:, l:] - y[:, :-l])**2) for l in lags])


def d_gm(lags, tau):
    return 2.0*(1.0 - np.exp(-np.asarray(lags, float)/tau))


def fit_m(y):
    """E2's layers: variances s_k >= 0 at M_TAUS and the white variance r >= 0 (NNLS on the structure function)."""
    D = np.maximum(struct_fn(y, M_LAGS), 1e-9)
    A = np.column_stack([d_gm(M_LAGS, t) for t in M_TAUS] + [2.0*np.ones(len(M_LAGS))])
    x, _ = nnls(A/D[:, None], np.ones(len(D)))       # relative least squares: every lag counts alike
    return list(zip(M_TAUS, x[:-1])), x[-1]


def fit_s1(y):
    """E1h-like: one GM gust (sigma^2, tau on a grid) + white r, lags 1-60 s, the mean random walk Q_WBAR fixed."""
    D = struct_fn(y, S1_LAGS) - Q_WBAR**2*S1_LAGS
    best = None
    for t in S1_TGRID:
        A = np.column_stack([d_gm(S1_LAGS, t), 2.0*np.ones(len(S1_LAGS))])
        Dp = np.maximum(D, 1e-6)
        x, res = nnls(A/Dp[:, None], np.ones(len(Dp)))
        if best is None or res < best[0]:
            best = (res, t, x)
    return [(best[1], best[2][0])], best[2][1]


def fit_s2(y):
    """Logged variant S2 (E2 in the real filter has two wind slots): one GM gust (sigma^2, tau on a grid) + a mean
    random walk with its intensity FITTED (not fixed) + white r, lags 1-300 s (WS.md, logged, not judged)."""
    D = struct_fn(y, M_LAGS)
    D = np.maximum(D, 1e-9)
    best = None
    for t in S1_TGRID:
        A = np.column_stack([d_gm(M_LAGS, t), M_LAGS.astype(float), 2.0*np.ones(len(M_LAGS))])
        x, res = nnls(A/D[:, None], np.ones(len(D)))
        if best is None or res < best[0]:
            best = (res, t, x)
    return [(best[1], best[2][0])], best[2][2], math.sqrt(best[2][1])


def kf_predict(y, layers, r, q_mean, horizons):
    """Kalman filter (1 Hz) on the history y (2 x n) with state [m, g_1..g_K], then predicted to the horizons.
    Returns per axis the predicted wind (2 x H) and, per horizon, the variance of the integrated wind error (same for
    both axes: the same model and data timing)."""
    K = len(layers)
    n = 1 + K
    phi = np.array([1.0] + [math.exp(-1.0/t) for t, _ in layers])
    Q = np.diag([q_mean**2] + [s*(1 - math.exp(-2.0/t)) for t, s in layers])
    H = np.ones(n)
    P0 = np.diag([P0_MEAN] + [s for _, s in layers])
    rr = max(r, 1e-4)
    Hmax = max(horizons)
    out_w = np.zeros((2, Hmax))
    var = None
    for ax in range(2):
        x = np.zeros(n)
        x[0] = y[ax, 0]
        P = P0.copy()
        for k in range(y.shape[1]):
            if k:
                x = phi*x
                P = (phi[:, None]*P*phi[None, :]) + Q
            S = H @ P @ H + rr
            G = P @ H/S
            x = x + G*(y[ax, k] - H @ x)
            P = P - np.outer(G, H @ P)
        # forward: augmented [state, p]; p_{j+1} = p_j + (H x_j) * 1 s
        Pa = np.zeros((n + 1, n + 1))
        Pa[:n, :n] = P
        F = np.zeros((n + 1, n + 1))
        F[:n, :n] = np.diag(phi)
        F[n, :n] = H
        F[n, n] = 1.0
        Qa = np.zeros((n + 1, n + 1))
        Qa[:n, :n] = Q
        v = np.zeros(Hmax)
        xm = x.copy()
        for j in range(Hmax):
            out_w[ax, j] = H @ xm
            Pa = F @ Pa @ F.T + Qa
            xm = phi*xm
            v[j] = Pa[n, n]
        var = v
    return out_w, np.array([var[h - 1] for h in horizons])


def drift(w_true20, w_hat1, horizons):
    """dp(tau) = int_0^tau (w_true - w_hat) dt; w_true at 20 Hz, w_hat at 1 Hz (held over each second)."""
    n = int(max(horizons)*FS)
    wt = w_true20[:, :n]
    wh = np.repeat(w_hat1, int(FS), axis=1)[:, :n]
    c = np.cumsum(wt - wh, axis=1)/FS
    return np.array([c[:, int(h*FS) - 1] for h in horizons]).T      # 2 x H


def one(seg, tau_e, sig_n, rng):
    """seg: 2 x N horizontal wind (m/s) at 20 Hz. Returns |dp| per predictor and NEES for S1, M (H horizons)."""
    kL = int(T_LOSS*FS)
    k0 = int((T_LOSS - HIST)*FS)
    est = lowpass(seg[:, k0:kL], tau_e, FS)[:, int(FS) - 1::int(FS)]
    est = est + sig_n*rng.standard_normal(est.shape)
    w_true = seg[:, kL:]
    Hm = max(TAUS)
    res = {}
    res['B1'] = drift(w_true, np.repeat(est[:, -1:], Hm, axis=1), TAUS)
    res['B2'] = drift(w_true, np.repeat(est[:, -B2_WIN:].mean(axis=1, keepdims=True), Hm, axis=1), TAUS)
    lay1, r1 = fit_s1(est)
    wh1, v1 = kf_predict(est, lay1, r1, Q_WBAR, TAUS)
    res['S1'] = drift(w_true, wh1, TAUS)
    lay2, r2, q2 = fit_s2(est)
    wh2, v2 = kf_predict(est, lay2, r2, q2, TAUS)
    res['S2'] = drift(w_true, wh2, TAUS)
    layM, rM = fit_m(est)
    whM, vM = kf_predict(est, layM, rM, 0.0, TAUS)
    res['M'] = drift(w_true, whM, TAUS)
    mag = {k: np.hypot(v[0], v[1]) for k, v in res.items()}
    nees = {'S1': (res['S1']**2).sum(axis=0)/v1, 'M': (res['M']**2).sum(axis=0)/vM,
            'S2': (res['S2']**2).sum(axis=0)/v2}
    return mag, nees, layM, lay1


def hl_ratio(a, b):
    """Paired HL ratio a / b with a 95 % CI (Walsh averages of log ratios, normal approximation)."""
    lr = np.log(np.maximum(a, 1e-3)/np.maximum(b, 1e-3))
    n = lr.size
    if n < 5:
        return float('nan'), float('nan'), float('nan')
    i, j = np.triu_indices(n)
    W = np.sort((lr[i] + lr[j])/2.0)
    hl = np.median(W)
    k = int(math.floor(n*(n + 1)/4.0 - 1.959964*math.sqrt(n*(n + 1)*(2*n + 1)/24.0)))
    k = max(k, 0)
    return math.exp(hl), math.exp(W[k]), math.exp(W[-k - 1])


def load_segments(d, max_n=None):
    rows = [r for r in csv.DictReader(open(os.path.join(d, 'segments.csv')))
            if r['ok'] == '1' and r['split'].startswith('calibration')
            and float(r['start_utc_s']) >= 0]
    cache = {}
    n = 0
    for r in rows:
        key = (r['source'], r['day'])
        if key not in cache:
            cache.clear()
            f = os.path.join(d, '%s_%s.mat' % key)
            if not os.path.exists(f):
                continue
            cache[key] = scipy.io.loadmat(f)['segs_cms']
        yield r, cache[key][int(r['seg']), :2, :].astype(float)/100.0   # streamed: memory of one day only
        n += 1
        if max_n and n >= max_n:
            break


def main(d, case='main', max_n=None):
    tau_e, sig_n = CASES[case]
    rng = np.random.default_rng(SEED)
    acc = {}
    n_seg = 0
    for r, s in load_segments(d, max_n):
        n_seg += 1
        mag, nees, layM, _ = one(s, tau_e, sig_n, rng)
        for key in (r['class'], 'src:' + r['source'].split('_')[0], 'all'):
            a = acc.setdefault(key, {'mag': {k: [] for k in mag}, 'nees': {'S1': [], 'M': [], 'S2': []}, 'lay': []})
            for k in mag:
                a['mag'][k].append(mag[k])
            for k in nees:
                a['nees'][k].append(nees[k])
            a['lay'].append([v for _, v in layM])
    print('WS (%s: tau_e %.0f s, sigma_n %.1f m/s): %d dev segments, loss at %.0f s, history %.0f s'
          % (case, tau_e, sig_n, n_seg, T_LOSS, HIST))
    verdict = {}
    for key in sorted(acc, key=lambda k: (k.startswith('src:'), k)):
        a = acc[key]
        n = len(a['mag']['M'])
        M = {k: np.array(v) for k, v in a['mag'].items()}
        N = {k: np.array(v) for k, v in a['nees'].items()}
        print('\n%s (n = %d)' % (key, n))
        print('  median |dp| [m] at tau %s:' % (TAUS,))
        for k in ('B1', 'B2', 'S1', 'M', 'S2'):
            print('    %-3s %s' % (k, ' '.join('%7.1f' % x for x in np.median(M[k], axis=0))))
        rho = {k: np.median(N[k], axis=0)/MED_CHI2 for k in N}
        print('  rho (median NEES / 1.386): S1 %s | M %s' % (' '.join('%.2f' % x for x in rho['S1']),
                                                            ' '.join('%.2f' % x for x in rho['M'])))
        print('  rho, logged variant S2 (E2 two slots): %s' % ' '.join('%.2f' % x for x in rho['S2']))
        i120 = TAUS.index(120)
        meds = {k: np.median(M[k][:, i120]) for k in ('B1', 'B2', 'S1')}
        best = min(meds, key=meds.get)
        hl, lo, hi = hl_ratio(M['M'][:, i120], M[best][:, i120])
        print('  tau 120 s: M / best (%s) HL %.2f [%.2f, %.2f]' % (best, hl, lo, hi))
        lay = np.median(np.array(a['lay']), axis=0)
        print('  M layer variances (median) at tau %s s: %s [m^2/s^2]' % (M_TAUS, ' '.join('%.3f' % x for x in lay)))
        if key in ('light', 'moderate', 'strong'):
            verdict[key] = dict(n=n, r1=(hl <= 0.90 and hi < 1.0), rhoM=rho['M'][i120], rhoS=rho['S1'][i120])
    if case == 'main':
        judged = {k: v for k, v in verdict.items() if v['n'] >= 30}
        print('\nRules (WS_criteria.md), judged classes (n >= 30): %s; not judged: %s'
              % (sorted(judged), sorted(set(verdict) - set(judged))))
        r1 = sum(v['r1'] for v in judged.values()) >= 2
        r2m = all(0.67 <= v['rhoM'] <= 1.5 for v in judged.values()) and len(judged) > 0
        r2s = sum(not (0.67 <= v['rhoS'] <= 1.5) for v in judged.values()) >= 2
        for k, v in sorted(judged.items()):
            print('  %-8s n %4d  R1 %s  rho(120) M %.2f S1 %.2f' % (k, v['n'], 'yes' if v['r1'] else 'no', v['rhoM'], v['rhoS']))
        print('R1 (prediction): %s' % ('PASS' if r1 else 'FAIL'))
        print('R2 (honesty): M in band in every judged class %s; S1 out of band in >= 2 %s -> %s'
              % (r2m, r2s, 'PASS' if (r2m and r2s) else 'FAIL'))
        if r2m and r2s:
            print('WS: ROOT CONFIRMED%s' % (' + PREDICTION ROOM' if r1 else ''))
        else:
            print('WS: ROOT NOT CONFIRMED (R2 FAIL): STOP, hypotheses only')


if __name__ == '__main__':
    case = sys.argv[sys.argv.index('--case') + 1] if '--case' in sys.argv else 'main'
    mx = int(sys.argv[sys.argv.index('--max') + 1]) if '--max' in sys.argv else None
    main(sys.argv[1], case, mx)
