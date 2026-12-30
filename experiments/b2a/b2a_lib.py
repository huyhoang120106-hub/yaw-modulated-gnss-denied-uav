"""Stage B2a (analysis/staged/B2a_criteria.md): drag-law identification on PX4 logs.

Data: 10 Hz samples per window, dict with keys
  f   (N, 2)  horizontal body specific force [m/s^2] (accelerometer x, y, averaged over 0.1 s)
  az  (N,)    vertical body specific force magnitude [m/s^2]
  R   (N,3,3) body (FRD) -> NED rotation
  v   (N, 3)  NED ground velocity [m/s]
Models: 'L', 'Q', 'LQ', 'LQT'. Nuisance: wind (N, E) per window, bias (x, y) per log.
"""
import numpy as np

DT = 0.1             # NUMERIC: sample period (criteria: 10 Hz)
T_WIN = 60.0         # NUMERIC: window length [s] (criteria)
EPH_MAX = 3.0        # CHECK: [m] criteria
VD_MAX = 1.0         # CHECK: [m/s] criteria
TILT_MAX = np.radians(35.0)   # CHECK: criteria
V_MAX_MIN = 4.0      # CHECK: [m/s] max ground speed in a window (criteria)
V_SPREAD_MIN = 3.0   # CHECK: [m/s] 95th - 5th percentile ground speed (criteria)
DIR_V_MIN = 2.0      # CHECK: [m/s] samples entering the direction span (criteria)
DIR_SPAN_MIN = np.radians(90.0)   # CHECK: criteria
N_WIN_MIN = 4        # CHECK: eligible windows per log (criteria)
MODELS = ('L', 'Q', 'LQ', 'LQT')
N_OUTER = 60         # NUMERIC: alternating iterations (max)
TOL = 1e-9           # NUMERIC: relative cost change at convergence
WIND_GRID = np.arange(-12.0, 12.1, 3.0)   # NUMERIC: [m/s] initial wind search grid


def quat_to_R(q):
    """Hamilton quaternions (N, 4) [w x y z], body -> NED."""
    w, x, y, z = q[:, 0], q[:, 1], q[:, 2], q[:, 3]
    R = np.empty((q.shape[0], 3, 3))
    R[:, 0, 0] = 1 - 2*(y*y + z*z)
    R[:, 0, 1] = 2*(x*y - w*z)
    R[:, 0, 2] = 2*(x*z + w*y)
    R[:, 1, 0] = 2*(x*y + w*z)
    R[:, 1, 1] = 1 - 2*(x*x + z*z)
    R[:, 1, 2] = 2*(y*z - w*x)
    R[:, 2, 0] = 2*(x*z - w*y)
    R[:, 2, 1] = 2*(y*z + w*x)
    R[:, 2, 2] = 1 - 2*(x*x + y*y)
    return R


def dir_span(ang):
    """Smallest arc [rad] containing all angles."""
    if ang.size < 2:
        return 0.0
    a = np.sort(np.mod(ang, 2*np.pi))
    gaps = np.diff(np.concatenate([a, [a[0] + 2*np.pi]]))
    return 2*np.pi - gaps.max()


def window_ok(w, inair, fix, eph):
    """Eligibility of one window (criteria); inair, fix, eph sampled on the window's grid."""
    v = w['v']
    gs = np.hypot(v[:, 0], v[:, 1])
    tilt = np.arccos(np.clip(w['R'][:, 2, 2], -1, 1))
    if not (inair.all() and (fix >= 3).all() and (eph <= EPH_MAX).all()):
        return False, 'gnss/air'
    if not ((np.abs(v[:, 2]) <= VD_MAX).all() and (tilt <= TILT_MAX).all()):
        return False, 'vz/tilt'
    if gs.max() < V_MAX_MIN or np.percentile(gs, 95) - np.percentile(gs, 5) < V_SPREAD_MIN:
        return False, 'speed'
    m = gs >= DIR_V_MIN
    if dir_span(np.arctan2(v[m, 1], v[m, 0])) < DIR_SPAN_MIN:
        return False, 'direction'
    return True, 'ok'


def vrel_body(w, wind):
    vr = w['v'] - np.array([wind[0], wind[1], 0.0])
    return np.einsum('nji,nj->ni', w['R'], vr)          # R^T v


def regressors(model, vb, az, az_bar):
    """Per axis i: (N, n_k) regressor matrix of the drag parameters (k >= 0)."""
    s = np.linalg.norm(vb, axis=1)
    out = []
    for i in range(2):
        vi = vb[:, i]
        cols = {'L': [-vi], 'Q': [-s*vi], 'LQ': [-vi, -s*vi], 'LQT': [-(az/az_bar)*vi, -s*vi]}[model]
        out.append(np.stack(cols, axis=1))
    return out


def nnls_bias(X, y):
    """min |X k + b - y|, k >= 0 (active-set enumeration, n_k <= 2), b free."""
    n = X.shape[1]
    best = None
    for mask in range(1 << n):
        idx = [j for j in range(n) if mask >> j & 1]
        A = np.column_stack([X[:, idx], np.ones(len(y))]) if idx else np.ones((len(y), 1))
        sol = np.linalg.lstsq(A, y, rcond=None)[0]
        k = np.zeros(n)
        k[idx] = sol[:-1]
        if (k < 0).any():
            continue
        c = np.sum((X @ k + sol[-1] - y)**2)
        if best is None or c < best[0]:
            best = (c, k, sol[-1])
    return best[1], best[2]


def predict(model, w, wind, k, b, az_bar):
    vb = vrel_body(w, wind)
    X = regressors(model, vb, w['az'], az_bar)
    return np.stack([X[i] @ k[i] + b[i] for i in range(2)], axis=1)


def cost(model, W, winds, k, b, az_bar):
    return sum(np.sum((predict(model, w, wd, k, b, az_bar) - w['f'])**2) for w, wd in zip(W, winds))


def fit_wind(model, w, wd, k, b, az_bar, iters=8):
    """Gauss-Newton on one window's wind (drag and bias fixed)."""
    h = 1e-4
    for _ in range(iters):
        r = (predict(model, w, wd, k, b, az_bar) - w['f']).ravel()
        J = np.empty((r.size, 2))
        for j in range(2):
            d = wd.copy()
            d[j] += h
            J[:, j] = ((predict(model, w, d, k, b, az_bar) - w['f']).ravel() - r)/h
        step = np.linalg.lstsq(J, -r, rcond=None)[0]
        c0 = np.sum(r**2)
        a = 1.0
        while a > 1e-3:
            if np.sum((predict(model, w, wd + a*step, k, b, az_bar) - w['f'])**2) < c0:
                wd = wd + a*step
                break
            a /= 2
        if np.linalg.norm(a*step) < 1e-6:
            break
    return wd


def fit(model, W, k_fixed=None):
    """Fit drag (unless k_fixed), bias and window winds. Returns dict."""
    az_bar = np.mean(np.concatenate([w['az'] for w in W]))
    winds = [np.zeros(2) for _ in W]
    nk = 1 if model in ('L', 'Q') else 2
    k = k_fixed if k_fixed is not None else [np.zeros(nk), np.zeros(nk)]
    b = np.zeros(2)

    def drag_step(winds, k):
        Xs = [regressors(model, vrel_body(w, wd), w['az'], az_bar) for w, wd in zip(W, winds)]
        F = np.concatenate([w['f'] for w in W])
        kk, bb = [], np.zeros(2)
        for i in range(2):
            X = np.concatenate([x[i] for x in Xs])
            if k_fixed is None:
                ki, bi = nnls_bias(X, F[:, i])
            else:
                ki = k_fixed[i]
                bi = np.mean(F[:, i] - X @ ki)
            kk.append(ki)
            bb[i] = bi
        return kk, bb

    k, b = drag_step(winds, k)
    # initial winds from a grid (drag from the zero-wind fit), then alternate
    for j, w in enumerate(W):
        best = None
        for gn in WIND_GRID:
            for ge in WIND_GRID:
                c = np.sum((predict(model, w, np.array([gn, ge]), k, b, az_bar) - w['f'])**2)
                if best is None or c < best[0]:
                    best = (c, np.array([gn, ge]))
        winds[j] = best[1]
    c_old = np.inf
    for it in range(N_OUTER):
        k, b = drag_step(winds, k)
        winds = [fit_wind(model, w, wd, k, b, az_bar) for w, wd in zip(W, winds)]
        c = cost(model, W, winds, k, b, az_bar)
        if abs(c_old - c) <= TOL*max(c, 1e-12):
            break
        c_old = c
    n = sum(w['f'].size for w in W)
    return {'model': model, 'k': k, 'b': b, 'winds': winds, 'az_bar': az_bar, 'cost': c,
            'rmse': np.sqrt(c/n), 'iters': it + 1}


def holdout(model, Wa, Wb):
    """Fit on log A, predict log B with drag fixed, nuisance re-fitted on B: RMSE on B."""
    fa = fit(model, Wa)
    fb = fit(model, Wb, k_fixed=fa['k'])
    return fa, fb['rmse']


def lq_covariance(fr, W):
    """Gauss-Newton covariance of all parameters at an LQ / LQT fit; returns per-axis
    (rel SE k1, rel SE k2, corr(k1, k2)) and the max |corr| between winds and drag terms."""
    model, az_bar = fr['model'], fr['az_bar']
    th0 = np.concatenate([fr['k'][0], fr['k'][1], fr['b'], np.concatenate(fr['winds'])])

    def resid(th):
        k = [th[0:2], th[2:4]]
        b = th[4:6]
        ws = [th[6 + 2*j: 8 + 2*j] for j in range(len(W))]
        return np.concatenate([(predict(model, w, wd, k, b, az_bar) - w['f']).ravel() for w, wd in zip(W, ws)])

    r0 = resid(th0)
    J = np.empty((r0.size, th0.size))
    for j in range(th0.size):
        h = 1e-6*max(1.0, abs(th0[j]))
        d = th0.copy()
        d[j] += h
        J[:, j] = (resid(d) - r0)/h
    s2 = np.sum(r0**2)/max(r0.size - th0.size, 1)
    C = np.linalg.pinv(J.T @ J)*s2
    sd = np.sqrt(np.maximum(np.diag(C), 0))
    Cr = C/np.outer(sd, sd)
    out = []
    for i in range(2):
        k1, k2 = th0[2*i], th0[2*i + 1]
        out.append((sd[2*i]/max(k1, 1e-12), sd[2*i + 1]/max(k2, 1e-12), Cr[2*i, 2*i + 1]))
    wind_drag = np.max(np.abs(Cr[6:, 0:4])) if len(W) else np.nan
    return out, wind_drag


def drag_at(k, model, V):
    """Drag magnitude per mass along an axis at airspeed V (LQ form)."""
    return k[0]*V + k[1]*V*V
