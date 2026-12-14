"""Synthetic logs for the B2a pipeline check (T-B2a, analysis/staged/B2a_criteria.md)."""
import numpy as np

from b2a_lib import DT, T_WIN

G = 9.81                      # [m/s^2]
ACC_ND = 150e-6*G             # [m/s^2/sqrt(Hz)] SOURCE: ICM-20689 DS Table 2, typ 150 ug/sqrt(Hz)
SIGMA = ACC_ND*np.sqrt(1/(2*DT))   # white noise of a 0.1 s average


def path_window(rng):
    """One 60 s window: out-and-back legs and a circle, speed 2-10 m/s, heading = track."""
    n = int(round(T_WIN/DT))
    t = np.arange(n)*DT
    psi0 = rng.uniform(0, 2*np.pi)
    v = np.zeros((n, 3))
    third = n//3
    sp = 2 + 8*(0.5 - 0.5*np.cos(2*np.pi*t/T_WIN))                      # 2 -> 10 -> 2 m/s
    hd = np.where(t < T_WIN/3, psi0, psi0 + np.pi)                       # out, back
    hd[2*third:] = psi0 + 2*np.pi*(t[2*third:] - t[2*third])/(T_WIN/3)   # circle
    v[:, 0] = sp*np.cos(hd)
    v[:, 1] = sp*np.sin(hd)
    c, s = np.cos(hd), np.sin(hd)
    R = np.zeros((n, 3, 3))
    R[:, 0, 0], R[:, 0, 1], R[:, 1, 0], R[:, 1, 1], R[:, 2, 2] = c, -s, s, c, 1
    return v, R


def drag(form, k1, k2, vb):
    s = np.linalg.norm(vb, axis=1)
    f = np.zeros((vb.shape[0], 2))
    for i in range(2):
        if form in ('L', 'LQ'):
            f[:, i] -= k1[i]*vb[:, i]
        if form in ('Q', 'LQ'):
            f[:, i] -= k2[i]*s*vb[:, i]
    return f


def make_log(rng, form, k1, k2, n_win=6, noise=True):
    W = []
    b = rng.uniform(-0.2, 0.2, 2)
    for _ in range(n_win):
        v, R = path_window(rng)
        sp = rng.uniform(0, 8)
        a = rng.uniform(0, 2*np.pi)
        wind = np.array([sp*np.cos(a), sp*np.sin(a), 0.0])
        vb = np.einsum('nji,nj->ni', R, v - wind)
        f = drag(form, k1, k2, vb) + b
        if noise:
            f = f + SIGMA*rng.standard_normal(f.shape)
        W.append({'f': f, 'az': np.full(v.shape[0], G), 'R': R, 'v': v})
    return W
