"""Logged analyses on top of WS (analysis/staged/env/WS_criteria.md; not judged, no criteria file).

1. AR predictors: AR(p) on the 600 s, 1 Hz stand-in estimate history, p in 1..20 by AIC, least squares;
   AR  = coefficients shared by both horizontal axes, an intercept per axis, a pooled innovation variance;
   ARa = coefficients, intercept and innovation variance per axis (logged variant).
   Forecast recursively for 300 s; the covariance of the integrated wind error from the AR companion state-space
   augmented with an integrator, driven by the fitted innovation variance (parameters and mean taken as known).
   Paired with B2, S1, S2, M on the same segments and the same estimate draws.
2. Dryden twins: for a class-stratified sample of the real segments, a synthetic MIL-F-8785C low-altitude Dryden
   horizontal wind with the same segment mean wind vector and sigma_u (segments.csv, std of horizontal speed);
   sigma_v = sigma_u; L_u = L_v = h / (0.177 + 0.000823 h)^1.2 (h = 20 m in ft); Taylor V = |(5, 0) m/s - wbar|,
   floored at 1 m/s (main, D); logged variant D0: V = |wbar| floored at 1 m/s (a fixed mast, like the anemometers).
   Longitudinal (along the airspeed vector): first order, H_u = sigma_u sqrt(2T/pi) / (1 + T s), T = L_u / V.
   Lateral: the full second-order 8785C form, H_v = sigma_v sqrt(T/pi) (1 + sqrt(3) T s) / (1 + T s)^2,
   discretized exactly at 20 Hz (Van Loan) and scaled to the stationary variance sigma_v^2.
   Same stand-in estimate and predictors (S1, S2, M, plus B2 and AR) on the twins and on the real segments.

Usage: python3 ws_ar_dryden.py --test | python3 ws_ar_dryden.py <segments dir> [--max N] [--nd N_per_class]
"""
import csv
import math
import os
import sys
import time

import numpy as np
import scipy.linalg
import scipy.signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   
import ws_check as W  # noqa: E402

TAUS = W.TAUS
HM = max(TAUS)
PMAX = 20
SEED_EST = 92900      # estimate-noise draws, per segment SeedSequence([SEED_EST, row, variant])
SEED_DRY = 92901      # Dryden wind draws, per segment SeedSequence([SEED_DRY, row, variant])
SEED_SUB = 92902      # the stratified sample for the Dryden twins
H_FLY = 20.0          # [m]
V_FLY = np.array([5.0, 0.0])   # [m/s] vehicle ground velocity (north)
V_MIN = 1.0
FT = 0.3048


def dryden_L():
    h = H_FLY/FT
    return h/(0.177 + 0.000823*h)**1.2*FT       # [m]


# ---------------------------------------------------------------- AR
def ar_design(y, p, t0):
    """Rows t = t0..n-1 of one axis: X = [y_{t-1} .. y_{t-p}], target y_t."""
    n = y.size
    X = np.column_stack([y[t0 - i:n - i] for i in range(1, p + 1)])
    return X, y[t0:]


def fit_ar(y, shared=True, pmax=PMAX, intercept=True):
    """y: 2 x n. Returns per axis (a (p,), c, sigma2, p). p by AIC on the common sample t = pmax..n-1, then refit at
    that p on all rows t = p..n-1. shared: one coefficient vector and one innovation variance for both axes (an
    intercept per axis); else everything per axis."""
    axes_sets = [(0, 1)] if shared else [(0,), (1,)]
    out = []

    def design(axs, p, t0):
        Xs, ys = [], []
        for j, ax in enumerate(axs):
            X, t = ar_design(y[ax], p, t0)
            if intercept:
                I = np.zeros((X.shape[0], len(axs)))
                I[:, j] = 1.0
                X = np.hstack([X, I])
            Xs.append(X)
            ys.append(t)
        return np.vstack(Xs), np.concatenate(ys)

    for axs in axes_sets:
        best = None
        for p in range(1, pmax + 1):
            X, t = design(axs, p, pmax)
            b = np.linalg.lstsq(X, t, rcond=None)[0]
            s2 = np.mean((t - X @ b)**2)
            aic = t.size*math.log(s2) + 2*X.shape[1]
            if best is None or aic < best[0]:
                best = (aic, p)
        p = best[1]
        X, t = design(axs, p, p)
        b = np.linalg.lstsq(X, t, rcond=None)[0]
        s2 = np.sum((t - X @ b)**2)/(t.size - X.shape[1])
        for j, ax in enumerate(axs):
            out.append((ax, b[:p], b[p + j] if intercept else 0.0, s2, p))
    out.sort(key=lambda r: r[0])
    return [r[1:] for r in out]


def ar_forecast(y_ax, a, c, h):
    p = a.size
    buf = list(y_ax[-p:][::-1])          # most recent first
    f = np.empty(h)
    for j in range(h):
        v = c + float(np.dot(a, buf[:p]))
        f[j] = v
        buf.insert(0, v)
    return f


def ar_int_var(a, s2, horizons, integ=1):
    """Var of S_h = sum_{j<h} e_{n+j}, the integrated forecast error of the wind over h 1-s steps, by propagating the
    AR companion state-space x (p) augmented with integ integrators; the innovation variance s2 enters x[0] each
    step. integ = 1: the AR models the wind itself (e = x[0]); integ = 2: the AR models the wind's 1-s increments
    (ARI), the level error Y is the sum of the increment errors, then S integrates Y."""
    p = a.size
    n = p + integ
    G = np.zeros((n, n))
    G[0, :p] = a
    if p > 1:
        G[1:p, 0:p - 1] = np.eye(p - 1)
    bv = np.zeros(n)
    bv[0] = 1.0
    if integ == 1:
        G[p, 0] = 1.0                      # S_{j+1} = S_j + x_j[0]
        G[p, p] = 1.0
    else:
        G[p, :p] = a                       # Y_{j+1} = Y_j + x_{j+1}[0] = Y_j + (F x_j)[0] + eps
        G[p, p] = 1.0
        bv[p] = 1.0
        G[p + 1, p] = 1.0                  # S_{j+1} = S_j + Y_j
        G[p + 1, p + 1] = 1.0
    Q = s2*np.outer(bv, bv)
    Pa = Q.copy()                          # the first step's error is known to be one innovation
    v = np.empty(max(horizons))
    for j in range(max(horizons)):
        Pa = G @ Pa @ G.T + Q
        v[j] = Pa[n - 1, n - 1]
    return np.array([v[h - 1] for h in horizons])


def ar_int_var_psi(a, s2, horizons, integ=1):
    """Check: the same variance from the psi weights, s2 * sum_k Psi_k^2, Psi = cumsum^integ(psi)."""
    hm = max(horizons)
    psi = np.zeros(hm)
    psi[0] = 1.0
    for j in range(1, hm):
        psi[j] = sum(a[i]*psi[j - 1 - i] for i in range(min(a.size, j)))
    Ps = psi
    for _ in range(integ):
        Ps = np.cumsum(Ps)
    return np.array([s2*np.sum(Ps[:h]**2) for h in horizons])


def ar_predict(est, shared, diff=False):
    if not diff:
        fits = fit_ar(est, shared)
        wh = np.vstack([ar_forecast(est[ax], fits[ax][0], fits[ax][1], HM) for ax in range(2)])
        var = np.vstack([ar_int_var(f[0], f[2], TAUS) for f in fits])          # 2 x H
    else:                                  # ARI: AR on the increments, no intercept (no drift)
        d = np.diff(est, axis=1)
        fits = fit_ar(d, shared, intercept=False)
        wh = np.vstack([est[ax, -1] + np.cumsum(ar_forecast(d[ax], fits[ax][0], 0.0, HM)) for ax in range(2)])
        var = np.vstack([ar_int_var(f[0], f[2], TAUS, integ=2) for f in fits])
    stat = max(np.max(np.abs(np.roots(np.r_[1.0, -f[0]]))) for f in fits)
    return wh, var, fits[0][3], stat


# ---------------------------------------------------------------- Dryden
def lateral_ss(T):
    """Continuous 8785C lateral shaping (unit white input), H = (1 + sqrt3 T s)/(1 + T s)^2, controllable form."""
    num = [math.sqrt(3.0)*T, 1.0]
    den = [T*T, 2.0*T, 1.0]
    A, B, C, D = scipy.signal.tf2ss(num, den)
    return A, B, C


def discretize(A, B, dt):
    n = A.shape[0]
    M = np.zeros((2*n, 2*n))
    M[:n, :n] = -A
    M[:n, n:] = B @ B.T
    M[n:, n:] = A.T
    E = scipy.linalg.expm(M*dt)
    Ad = E[n:, n:].T
    Qd = Ad @ E[:n, n:]
    return Ad, 0.5*(Qd + Qd.T)


def dryden_seg(wbar, sig, V, n, rng, fs=W.FS):
    """2 x n horizontal wind (N, E) at fs: wbar + Dryden u (along the airspeed) and v (across)."""
    L = dryden_L()
    T = L/max(V, V_MIN)
    dt = 1.0/fs
    nb = int(10*T*fs)                     # burn-in to stationarity
    # longitudinal: exact AR(1)
    a = math.exp(-dt/T)
    e = rng.standard_normal(n + nb)
    u = scipy.signal.lfilter([sig*math.sqrt(1 - a*a)], [1.0, -a], e)[nb:]
    # lateral: exact discretization, output scaled to sigma_v = sig
    A, B, C = lateral_ss(T)
    Ad, Qd = discretize(A, B, dt)
    Pst = scipy.linalg.solve_discrete_lyapunov(Ad, Qd)
    k = sig/math.sqrt((C @ Pst @ C.T).item())
    Lc = np.linalg.cholesky(Qd + 1e-18*np.eye(2))
    E2 = rng.standard_normal((2, n + nb))
    v = np.zeros(n + nb)
    for col in range(2):                  # y = C (zI - Ad)^-1 Lc[:, col] e_col, summed
        num, den = scipy.signal.ss2tf(Ad, Lc[:, col:col + 1], C, np.zeros((1, 1)))
        v += scipy.signal.lfilter(num[0], den, E2[col])
    v = k*v[nb:]
    return u, v, T


def make_twin(wbar, sig, mode, n, rng):
    va = V_FLY - wbar
    if mode == 'D':
        V = float(np.hypot(*va))
        e1 = va/np.hypot(*va) if np.hypot(*va) > 1e-6 else np.array([1.0, 0.0])
    else:                                  # D0: fixed mast, longitudinal along the mean wind
        V = float(np.hypot(*wbar))
        e1 = wbar/np.hypot(*wbar) if np.hypot(*wbar) > 1e-6 else np.array([1.0, 0.0])
    V = max(V, V_MIN)
    u, v, T = dryden_seg(wbar, sig, V, n, rng)
    e2 = np.array([-e1[1], e1[0]])
    w = wbar[:, None] + np.outer(e1, u) + np.outer(e2, v)
    return w, T


# ---------------------------------------------------------------- predictors on one segment
def run_one(seg, rng, tau_e=W.TAU_E, sig_n=W.SIG_N, with_m=True):
    kL = int(W.T_LOSS*W.FS)
    k0 = int((W.T_LOSS - W.HIST)*W.FS)
    est = W.lowpass(seg[:, k0:kL], tau_e, W.FS)[:, int(W.FS) - 1::int(W.FS)]
    est = est + sig_n*rng.standard_normal(est.shape)
    w_true = seg[:, kL:]
    res, var = {}, {}
    res['B2'] = W.drift(w_true, np.repeat(est[:, -W.B2_WIN:].mean(axis=1, keepdims=True), HM, axis=1), TAUS)
    lay1, r1 = W.fit_s1(est)
    wh, v = W.kf_predict(est, lay1, r1, W.Q_WBAR, TAUS)
    res['S1'], var['S1'] = W.drift(w_true, wh, TAUS), np.vstack([v, v])
    lay2, r2, q2 = W.fit_s2(est)
    wh, v = W.kf_predict(est, lay2, r2, q2, TAUS)
    res['S2'], var['S2'] = W.drift(w_true, wh, TAUS), np.vstack([v, v])
    if with_m:
        layM, rM = W.fit_m(est)
        wh, v = W.kf_predict(est, layM, rM, 0.0, TAUS)
        res['M'], var['M'] = W.drift(w_true, wh, TAUS), np.vstack([v, v])
    info = {'tau_s1': lay1[0][0], 'tau_s2': lay2[0][0]}
    for name, shared, dif in (('AR', True, False), ('ARa', False, False), ('ARI', True, True)):
        wh, v, p, stat = ar_predict(est, shared, dif)
        res[name], var[name] = W.drift(w_true, wh, TAUS), v
        info['p_' + name], info['root_' + name] = p, stat
    mag = {k: np.hypot(d[0], d[1]) for k, d in res.items()}
    nees = {k: (res[k]**2/var[k]).sum(axis=0) for k in var}
    return mag, nees, info


# ---------------------------------------------------------------- tests
def test():
    print('=== TEST 1: AR(2) synthetic, known answer ===')
    a_true = np.array([1.2, -0.4])
    c_mu = np.array([3.0, -1.0])
    s_true = 0.5
    print('truth: a = %s, mean = %s, sigma_eps = %.2f (roots |z| = %.3f)'
          % (a_true, c_mu, s_true, np.max(np.abs(np.roots([1, -1.2, 0.4])))))
    v1 = ar_int_var(a_true, s_true**2, TAUS)
    v2 = ar_int_var_psi(a_true, s_true**2, TAUS)
    print('integrated-error var, state-space vs psi weights: %s | %s  (max rel diff %.1e)'
          % (np.round(v1, 3), np.round(v2, 3), np.max(np.abs(v1/v2 - 1))))
    v3 = ar_int_var(a_true, s_true**2, TAUS, integ=2)
    v4 = ar_int_var_psi(a_true, s_true**2, TAUS, integ=2)
    print('same for ARI (integ 2): %s | %s  (max rel diff %.1e)' % (np.round(v3, 1), np.round(v4, 1), np.max(np.abs(v3/v4 - 1))))
    rng = np.random.default_rng(92903)
    nrep = 2000
    ps, A, S2, nees_true, nees_fit, errs = [], [], [], [], [], []
    for _ in range(nrep):
        n = 600 + HM + 200
        e = s_true*rng.standard_normal((2, n))
        y = np.zeros((2, n))
        for t in range(2, n):
            y[:, t] = a_true[0]*y[:, t - 1] + a_true[1]*y[:, t - 2] + e[:, t]
        y = y[:, 200:] + c_mu[:, None]
        hist, fut = y[:, :600], y[:, 600:]
        fits = fit_ar(hist, True)
        ps.append(fits[0][3])
        A.append(fits[0][0][:2] if fits[0][0].size >= 2 else np.r_[fits[0][0], 0.0])
        S2.append(fits[0][2])
        wh = np.vstack([ar_forecast(hist[ax], fits[ax][0], fits[ax][1], HM) for ax in range(2)])
        cs = np.cumsum(fut - wh, axis=1)
        dp = np.array([cs[:, h - 1] for h in TAUS]).T
        vf = ar_int_var(fits[0][0], fits[0][2], TAUS)
        nees_fit.append((dp**2).sum(axis=0)/vf)
        # with the true model (true mean, true coefficients)
        wt = np.vstack([ar_forecast(hist[ax], a_true, c_mu[ax]*(1 - a_true.sum()), HM) for ax in range(2)])
        cs = np.cumsum(fut - wt, axis=1)
        dpt = np.array([cs[:, h - 1] for h in TAUS]).T
        nees_true.append((dpt**2).sum(axis=0)/v1)
    ps = np.array(ps)
    A = np.array(A)
    print('AIC order p over %d reps: p=2 in %.1f %%, p in {2,3} in %.1f %%, median p %d, max p %d'
          % (nrep, 100*np.mean(ps == 2), 100*np.mean((ps >= 2) & (ps <= 3)), np.median(ps), ps.max()))
    sel = ps == 2
    print('a_hat (p=2 fits): mean %s, sd %s; sigma_eps hat: mean %.3f'
          % (np.round(A[sel].mean(axis=0), 3), np.round(A[sel].std(axis=0), 3), math.sqrt(np.mean(S2))))
    print('rho (median NEES/1.386) at tau %s:' % (TAUS,))
    print('  true model  %s' % ' '.join('%.2f' % x for x in np.median(nees_true, axis=0)/W.MED_CHI2))
    print('  fitted AR   %s' % ' '.join('%.2f' % x for x in np.median(nees_fit, axis=0)/W.MED_CHI2))
    print('  (true model must be ~1.00; fitted AR slightly > 1 from parameter/mean uncertainty, not in its cov)')

    # ARI on a known ARIMA(1,1,0): increments d_t = 0.5 d_{t-1} + e, e ~ N(0, 0.1^2)
    nees_t, nees_f, ps = [], [], []
    for _ in range(1000):
        n = 600 + HM + 100
        e = 0.1*rng.standard_normal((2, n))
        dd = np.zeros((2, n))
        for t in range(1, n):
            dd[:, t] = 0.5*dd[:, t - 1] + e[:, t]
        y = np.cumsum(dd, axis=1)[:, 100:] + 4.0
        hist, fut = y[:, :600], y[:, 600:]
        for tag, store in (('true', nees_t), ('fit', nees_f)):
            if tag == 'true':
                d = np.diff(hist, axis=1)
                wh = np.vstack([hist[ax, -1] + np.cumsum(ar_forecast(d[ax], np.array([0.5]), 0.0, HM)) for ax in range(2)])
                vv = ar_int_var(np.array([0.5]), 0.01, TAUS, integ=2)
            else:
                wh, var2, p, _ = ar_predict(hist, True, True)
                vv = var2[0]
                ps.append(p)
            cs = np.cumsum(fut - wh, axis=1)
            dp = np.array([cs[:, h - 1] for h in TAUS]).T
            store.append((dp**2).sum(axis=0)/vv)
    ps = np.array(ps)
    print('ARI on ARIMA(1,1,0) (phi 0.5, sigma 0.1), 1000 reps: AIC p = 1 in %.1f %%; rho true model %s; fitted %s'
          % (100*np.mean(ps == 1), ' '.join('%.2f' % x for x in np.median(nees_t, axis=0)/W.MED_CHI2),
             ' '.join('%.2f' % x for x in np.median(nees_f, axis=0)/W.MED_CHI2)))

    print('\n=== TEST 2: Dryden generator ===')
    L = dryden_L()
    print('L_u = L_v = %.1f m (h = %.1f ft -> %.1f ft)' % (L, H_FLY/FT, L/FT))
    rng = np.random.default_rng(92904)
    for V in (2.0, 8.0):
        us, vs, ru, rv = [], [], [], []
        for _ in range(20):
            u, v, T = dryden_seg(np.zeros(2), 1.0, V, 32000, rng)
            us.append(u.std())
            vs.append(v.std())
            lag = int(round(T*W.FS))
            ru.append(np.corrcoef(u[:-lag], u[lag:])[0, 1])
            rv.append(np.corrcoef(v[:-lag], v[lag:])[0, 1])
        # theory: rho_u(T) = e^-1; lateral 8785C r_v(tau) = e^{-tau/T}(1 - tau/(2T)) -> 0.5 e^-1 at tau = T
        print('V %.0f m/s, T %.1f s: std u %.3f v %.3f (target 1; 1600 s records, biased low when T is long) | '
              'corr at lag T: u %.3f (theory %.3f) v %.3f (theory %.3f)'
              % (V, T, np.mean(us), np.mean(vs), np.mean(ru), math.exp(-1), np.mean(rv), 0.5*math.exp(-1)))
    u, v, T = dryden_seg(np.zeros(2), 1.0, 2.0, 2000000, rng)
    print('long record (1e5 s, V 2 m/s, T %.1f s): std u %.3f v %.3f' % (T, u.std(), v.std()))
    for f in (0.25, 0.5, 1.0, 2.0):
        lag = int(round(f*T*W.FS))
        print('  lag %.2f T: corr u %.3f (theory %.3f)  v %.3f (theory %.3f)'
              % (f, np.corrcoef(u[:-lag], u[lag:])[0, 1], math.exp(-f), np.corrcoef(v[:-lag], v[lag:])[0, 1],
                 math.exp(-f)*(1 - f/2)))


# ---------------------------------------------------------------- main
def fmt(a, f='%7.1f'):
    return ' '.join(f % x for x in a)


def summarize(acc, keys_pred, keys_nees, title, n_lo=0):
    print('\n' + title)
    for key in sorted(acc, key=lambda k: (k.startswith('src:'), k)):
        a = acc[key]
        n = len(a['mag'][keys_pred[0]])
        print('\n%s (n = %d)' % (key, n))
        print('  median |dp| [m] at tau %s:' % (TAUS,))
        for k in keys_pred:
            print('    %-4s %s' % (k, fmt(np.median(np.array(a['mag'][k]), axis=0))))
        print('  rho (median NEES / 1.386) at tau %s:' % (TAUS,))
        for k in keys_nees:
            print('    %-4s %s' % (k, fmt(np.median(np.array(a['nees'][k]), axis=0)/W.MED_CHI2, '%7.2f')))


def main(d, max_n=None, nd=500):
    t0 = time.time()
    rows_all = list(csv.DictReader(open(os.path.join(d, 'segments.csv'))))
    idx = {(r['source'], r['day'], r['seg']): i for i, r in enumerate(rows_all)}
    sel = [r for r in rows_all if r['ok'] == '1' and r['split'].startswith('calibration')
           and float(r['start_utc_s']) >= 0]
    assert all(r['split'].startswith('calibration') for r in sel)
    rs = np.random.default_rng(SEED_SUB)
    dry = set()
    for cl in ('light', 'moderate', 'strong'):
        c = [idx[(r['source'], r['day'], r['seg'])] for r in sel if r['class'] == cl]
        dry.update(rs.choice(c, size=min(nd, len(c)), replace=False).tolist())
    print('Segments: %d dev (ok == 1, split calibration/dev); Dryden twins on a class-stratified sample of %d '
          '(up to %d per class, seed %d)' % (len(sel), len(dry), nd, SEED_SUB))
    print('Stand-in estimate tau_e %.0f s, sigma_n %.1f m/s; seeds: estimate %d, Dryden %d (SeedSequence per row)'
          % (W.TAU_E, W.SIG_N, SEED_EST, SEED_DRY))
    print('Dryden L_u = L_v = %.1f m (h = 20 m); V = |(5,0) - wbar| (D) or |wbar| (D0), floor %.0f m/s'
          % (dryden_L(), V_MIN))
    A1, A2 = {}, {}
    per = []
    n = 0
    for r, s in W.load_segments(d, max_n):
        i = idx[(r['source'], r['day'], r['seg'])]
        rng = np.random.default_rng([SEED_EST, i, 0])
        mag, nees, info = run_one(s, rng)
        n += 1
        rec = {'row': i, 'class': r['class'], 'source': r['source'], 'mag': mag, 'nees': nees, 'info': info}
        for key in (r['class'], 'src:' + r['source'].split('_')[0], 'all'):
            a = A1.setdefault(key, {'mag': {}, 'nees': {}, 'p': [], 'root': []})
            for k in mag:
                a['mag'].setdefault(k, []).append(mag[k])
            for k in nees:
                a['nees'].setdefault(k, []).append(nees[k])
            a['p'].append(info['p_AR'])
            a['root'].append(info['root_AR'])
        if i in dry:
            wbar = s.mean(axis=1)
            sig = float(r['sigma_u'])
            rec['wbar'], rec['sig'] = wbar, sig
            rec['sd_real'] = s.std(axis=1)
            for mode in ('D', 'D0'):
                w, T = make_twin(wbar, sig, mode, s.shape[1], np.random.default_rng([SEED_DRY, i, 1 if mode == 'D' else 2]))
                magd, neesd, infod = run_one(w, np.random.default_rng([SEED_EST, i, 1 if mode == 'D' else 2]))
                rec[mode] = {'mag': magd, 'nees': neesd, 'info': infod, 'T': T, 'sd': w.std(axis=1)}
            for src, mg, ne, inf in (('real', mag, nees, info), ('D', rec['D']['mag'], rec['D']['nees'], rec['D']['info']),
                                     ('D0', rec['D0']['mag'], rec['D0']['nees'], rec['D0']['info'])):
                for key in (r['class'], 'all'):
                    a = A2.setdefault(src, {}).setdefault(key, {'mag': {}, 'nees': {}, 'tau_s1': [], 'T': []})
                    for k in mg:
                        a['mag'].setdefault(k, []).append(mg[k])
                    for k in ne:
                        a['nees'].setdefault(k, []).append(ne[k])
                    a['tau_s1'].append(inf['tau_s1'])
                    if src != 'real':
                        a['T'].append(rec[src]['T'])
        per.append(rec)
        if n % 500 == 0:
            print('  ... %d segments, %.0f s' % (n, time.time() - t0), file=sys.stderr, flush=True)
    print('Processed %d segments in %.0f s' % (n, time.time() - t0))

    # ---------------- analysis 1
    summarize(A1, ('B2', 'S1', 'S2', 'M', 'AR', 'ARa', 'ARI'), ('S1', 'S2', 'M', 'AR', 'ARa', 'ARI'),
              '=== ANALYSIS 1: AR predictors vs B2, S1, S2, M (all dev segments, paired) ===')
    print('\nAR order (AIC, shared coefficients) and stationarity per group:')
    for key in sorted(A1, key=lambda k: (k.startswith('src:'), k)):
        p = np.array(A1[key]['p'])
        rt = np.array(A1[key]['root'])
        print('  %-12s p: median %d, IQR %d-%d, p = 20 in %.1f %%; max |root| median %.4f, >= 1 in %d segs'
              % (key, np.median(p), np.percentile(p, 25), np.percentile(p, 75), 100*np.mean(p == PMAX),
                 np.median(rt), int(np.sum(rt >= 1.0))))
    print('\nPaired HL ratio |dp_AR| / |dp_S2| [95 % CI] per horizon (and ARa / S2, ARI / S2, AR / S1, AR / B2 at 120 s):')
    for key in sorted(A1, key=lambda k: (k.startswith('src:'), k)):
        M = {k: np.array(v) for k, v in A1[key]['mag'].items()}
        cells = []
        for h in range(len(TAUS)):
            hl, lo, hi = W.hl_ratio(M['AR'][:, h], M['S2'][:, h])
            cells.append('%d s %.3f [%.3f, %.3f]' % (TAUS[h], hl, lo, hi))
        i120 = TAUS.index(120)
        extra = []
        for a, b in (('ARa', 'S2'), ('ARI', 'S2'), ('AR', 'S1'), ('AR', 'B2')):
            hl, lo, hi = W.hl_ratio(M[a][:, i120], M[b][:, i120])
            extra.append('%s/%s %.3f [%.3f, %.3f]' % (a, b, hl, lo, hi))
        print('  %-12s %s' % (key, ' | '.join(cells)))
        print('  %-12s at 120 s: %s' % ('', ' | '.join(extra)))

    # ---------------- analysis 2
    print('\n=== ANALYSIS 2: Dryden twins vs the same real segments (stratified sample) ===')
    print('rho (median NEES / 1.386) at tau %s; D = Dryden with V = |(5,0) - wbar|, D0 = V = |wbar|' % (TAUS,))
    for key in [k for k in ('light', 'moderate', 'strong', 'all') if k in A2['real']]:
        print('\n%s (n = %d)' % (key, len(A2['real'][key]['tau_s1'])))
        for k in ('S1', 'S2', 'M', 'AR', 'ARI'):
            line = []
            for src in ('real', 'D', 'D0'):
                line.append('%s %s' % (src, fmt(np.median(np.array(A2[src][key]['nees'][k]), axis=0)/W.MED_CHI2, '%5.2f')))
            print('  %-3s %s' % (k, ' | '.join(line)))
        print('  median |dp| at 120 s [m]: ' + ' | '.join(
            '%s %s' % (src, ' '.join('%s %.1f' % (k, np.median(np.array(A2[src][key]['mag'][k])[:, TAUS.index(120)]))
                                     for k in ('B2', 'S1', 'S2', 'M', 'AR'))) for src in ('real', 'D', 'D0')))
        print('  S1 fitted tau median [s]: real %.1f, D %.1f, D0 %.1f; Dryden T = L/V median: D %.1f, D0 %.1f'
              % tuple([np.median(A2[s][key]['tau_s1']) for s in ('real', 'D', 'D0')]
                      + [np.median(A2[s][key]['T']) for s in ('D', 'D0')]))
    recs = [r for r in per if 'D' in r]
    sdr = np.array([r['sd_real'] for r in recs])
    sdd = np.array([r['D']['sd'] for r in recs])
    sig = np.array([r['sig'] for r in recs])
    print('\nAmplitude check (whole 1600 s segment, median over the sample): sigma_u (csv, speed std) %.2f; '
          'real per-axis std N %.2f E %.2f; Dryden D per-axis std N %.2f E %.2f'
          % (np.median(sig), *np.median(sdr, axis=0), *np.median(sdd, axis=0)))
    np.savez_compressed(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'per_segment.npz'),
                        rows=np.array([r['row'] for r in per]),
                        cls=np.array([r['class'] for r in per]),
                        src=np.array([r['source'] for r in per]),
                        **{'mag_' + k: np.array([r['mag'][k] for r in per]) for k in per[0]['mag']},
                        **{'nees_' + k: np.array([r['nees'][k] for r in per]) for k in per[0]['nees']},
                        p_AR=np.array([r['info']['p_AR'] for r in per]),
                        dry_rows=np.array([r['row'] for r in recs]),
                        **{'%s_nees_%s' % (m, k): np.array([r[m]['nees'][k] for r in recs])
                           for m in ('D', 'D0') for k in recs[0]['D']['nees']},
                        **{'%s_mag_%s' % (m, k): np.array([r[m]['mag'][k] for r in recs])
                           for m in ('D', 'D0') for k in recs[0]['D']['mag']})


if __name__ == '__main__':
    if '--test' in sys.argv:
        test()
    else:
        mx = int(sys.argv[sys.argv.index('--max') + 1]) if '--max' in sys.argv else None
        nd = int(sys.argv[sys.argv.index('--nd') + 1]) if '--nd' in sys.argv else 500
        main(sys.argv[1], mx, nd)
