"""Stage WSC (analysis/staged/env/WSC_criteria.md; logged): E2's wind law fitted THROUGH the estimator's response.

S2  : the two-slot law (GM gust sigma, T + mean random walk q + white s_n) fitted directly to the estimate's
      structure function (ws_check.fit_s2), predicted by a KF that treats the estimate as the wind.
S2c : the same law fitted to the structure function the law WOULD produce after the estimator's first-order response
      of known tau_e (+ white s_n), and predicted by a KF that models the estimate as the low-passed wind.
Usage: python3 ws_corrected.py <segments dir> [--case main|te1|te10|sn0|sn1] [--max N]
"""
import math
import os
import sys

import numpy as np
from scipy.linalg import expm
from scipy.optimize import nnls

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ws_check as W  # noqa: E402

TAUS = W.TAUS


def sf_gm_lp(lags, T, te):
    """Half structure function of a unit-variance GM (time constant T) after a first-order low-pass te."""
    L = np.asarray(lags, float)
    if abs(T - te) < 1e-3:
        T = te + 1e-3
    c = T/(T*T - te*te)
    return c*((T - te) - (T*np.exp(-L/T) - te*np.exp(-L/te)))


def sf_rw_lp(lags, te):
    """Half structure function of a unit-intensity random walk after a first-order low-pass te (times q^2)."""
    L = np.asarray(lags, float)
    return 0.5*(L - te*(1.0 - np.exp(-L/te)))


def fit_s2c(y, te):
    D = np.maximum(W.struct_fn(y, W.M_LAGS)/2.0, 1e-9)          # half SF
    best = None
    for T in W.S1_TGRID:
        A = np.column_stack([sf_gm_lp(W.M_LAGS, T, te), sf_rw_lp(W.M_LAGS, te), np.ones(len(W.M_LAGS))])
        x, res = nnls(A/D[:, None], np.ones(len(D)))
        if best is None or res < best[0]:
            best = (res, T, x)
    _, T, x = best
    return dict(sig2=x[0], T=T, q2=x[1], r=x[2])


def disc(Ac, Qc, dt=1.0):
    """Van Loan discretization."""
    n = Ac.shape[0]
    M = np.zeros((2*n, 2*n))
    M[:n, :n] = -Ac
    M[:n, n:] = Qc
    M[n:, n:] = Ac.T
    E = expm(M*dt)
    Phi = E[n:, n:].T
    Qd = Phi @ E[:n, n:]
    return Phi, (Qd + Qd.T)/2.0


def kf_predict_lp(y, law, te, horizons):
    """States [m (RW q), g (GM sigma, T), e (estimate = low-passed m + g)]; measurement e + white s_n; then the
    forward prediction of the TRUE wind m + g with its integrated-error variance."""
    T = law['T']
    s2 = law['sig2']
    q2 = law['q2']
    r = max(law['r'], 1e-4)
    Ac = np.array([[0, 0, 0], [0, -1.0/T, 0], [1.0/te, 1.0/te, -1.0/te]])
    Qc = np.diag([q2, 2.0*s2/T, 0.0])
    Phi, Qd = disc(Ac, Qc)
    H = np.array([0.0, 0.0, 1.0])
    Aa = np.zeros((4, 4))
    Aa[:3, :3] = Ac
    Aa[3, :2] = 1.0
    Qa = np.zeros((4, 4))
    Qa[:3, :3] = Qc
    Phia, Qda = disc(Aa, Qa)
    Hm = max(horizons)
    out_w = np.zeros((2, Hm))
    var = None
    for ax in range(2):
        x = np.array([y[ax, 0], 0.0, y[ax, 0]])
        P = np.diag([W.P0_MEAN, s2, 1.0])
        for k in range(y.shape[1]):
            if k:
                x = Phi @ x
                P = Phi @ P @ Phi.T + Qd
            S = H @ P @ H + r
            G = P @ H/S
            x = x + G*(y[ax, k] - H @ x)
            P = P - np.outer(G, H @ P)
        Pa = np.zeros((4, 4))
        Pa[:3, :3] = P
        xa = np.append(x, 0.0)
        v = np.zeros(Hm)
        for j in range(Hm):
            out_w[ax, j] = xa[0] + xa[1]
            xa = Phia @ xa
            Pa = Phia @ Pa @ Phia.T + Qda
            v[j] = Pa[3, 3]
        var = v
    return out_w, np.array([var[h - 1] for h in horizons])


def one(seg, te, sn, rng):
    kL = int(W.T_LOSS*W.FS)
    k0 = int((W.T_LOSS - W.HIST)*W.FS)
    est = W.lowpass(seg[:, k0:kL], te, W.FS)[:, int(W.FS) - 1::int(W.FS)]
    est = est + sn*rng.standard_normal(est.shape)
    wt = seg[:, kL:]
    lay2, r2, q2 = W.fit_s2(est)
    wh2, v2 = W.kf_predict(est, lay2, r2, q2, TAUS)
    d2 = W.drift(wt, wh2, TAUS)
    law = fit_s2c(est, te)
    whc, vc = kf_predict_lp(est, law, te, TAUS)
    dc = W.drift(wt, whc, TAUS)
    return (np.hypot(d2[0], d2[1]), np.hypot(dc[0], dc[1]), (d2**2).sum(axis=0)/v2, (dc**2).sum(axis=0)/vc,
            (lay2[0][1], lay2[0][0], q2), (law['sig2'], law['T'], math.sqrt(law['q2'])))


def main(d, case='main', max_n=None):
    te, sn = W.CASES[case]
    rng = np.random.default_rng(W.SEED)
    acc = {}
    n = 0
    for r, s in W.load_segments(d, max_n):
        n += 1
        m2, mc, n2, nc, l2, lc = one(s, te, sn, rng)
        for key in (r['class'], 'all'):
            a = acc.setdefault(key, {'m2': [], 'mc': [], 'n2': [], 'nc': [], 'l2': [], 'lc': []})
            for k, v in zip(('m2', 'mc', 'n2', 'nc', 'l2', 'lc'), (m2, mc, n2, nc, l2, lc)):
                a[k].append(v)
    print('WSC (%s: tau_e %.0f s, sigma_n %.1f m/s): %d dev segments' % (case, te, sn, n))
    i120 = TAUS.index(120)
    for key in ('light', 'moderate', 'strong', 'all'):
        if key not in acc:
            continue
        a = {k: np.array(v) for k, v in acc[key].items()}
        r2 = np.median(a['n2'], axis=0)/W.MED_CHI2
        rc = np.median(a['nc'], axis=0)/W.MED_CHI2
        hl, lo, hi = W.hl_ratio(a['mc'][:, i120], a['m2'][:, i120])
        print('%-8s n %4d | rho S2 %s | rho S2c %s | |dp120| S2 %.1f S2c %.1f | S2c/S2 HL %.3f [%.3f, %.3f]' % (
            key, len(a['m2']), ' '.join('%.2f' % x for x in r2), ' '.join('%.2f' % x for x in rc),
            np.median(a['m2'][:, i120]), np.median(a['mc'][:, i120]), hl, lo, hi))
        print('         law (median) S2: sig2 %.3f T %.1f q %.3f | S2c: sig2 %.3f T %.1f q %.3f' % (
            *np.median(a['l2'], axis=0), *np.median(a['lc'], axis=0)))


if __name__ == '__main__':
    case = sys.argv[sys.argv.index('--case') + 1] if '--case' in sys.argv else 'main'
    mx = int(sys.argv[sys.argv.index('--max') + 1]) if '--max' in sys.argv else None
    main(sys.argv[1], case, mx)
