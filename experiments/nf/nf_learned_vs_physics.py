"""Neural-Fly real flights: does a learned force model (Neural-Fly style) predict the aerodynamic force better than
our physics drag model? (analysis/staged/env/NF_check.md, check 5). No data in this repo: the Neural-Fly data are for
personal / educational use only and need the authors' written permission for further use; pass the path of a local
clone (https://github.com/aerorobotics/neural-fly).

Leave one wind condition out. On the held-out condition, both models use the first 30 s (1500 samples at 50 Hz) to
adapt and are scored on the rest (about 90 s), body x, y force RMSE [N]:
  constant   the held-out mean (floor);
  physics    f_i = -(c1 v_i + c2 |v| v_i) + b_i on the body air velocity, free constant horizontal wind (grid +
             Nelder-Mead), per-axis least squares;
  learned    an MLP 11 -> 50 -> 60 -> 50 -> 3 (ReLU) on Neural-Fly's inputs [v, q, pwm], trained on the other five
             conditions; 'no adaptation' as trained, '+ adaptation' its last hidden layer (+ bias) as the basis phi
             and the linear coefficients a refitted by ridge least squares on the 30 s (Neural-Fly's f = phi(x) a).
Simplified Neural-Fly: no DAIML adversarial training, sklearn instead of torch, steady fan wind.
Run: python -I experiments/nf/nf_learned_vs_physics.py <neural-fly clone>
"""
import json
import sys
import warnings

import numpy as np
import pandas as pd
from scipy.optimize import minimize
from sklearn.neural_network import MLPRegressor
from sklearn.preprocessing import StandardScaler

warnings.filterwarnings('ignore')
CONDS = ['nowind', '10wind', '20wind', '30wind', '40wind', '50wind']
N_ADAPT = 1500          # CHECK: 30 s at 50 Hz
LAM = 1e-2              # CHECK: ridge on the adapted coefficients


def load(root):
    D = {}
    for c in CONDS:
        d = pd.read_csv(f'{root}/data/training/custom_random3_baseline_{c}.csv')
        P = lambda col: np.array([json.loads(x) for x in d[col]])  # noqa: E731
        D[c] = dict(t=d.t.values, v=P('v'), q=P('q'), pwm=P('pwm'), R=P('R').reshape(-1, 3, 3), fa=P('fa'))
    return D


def run(D):
    X = lambda c: np.c_[D[c]['v'], D[c]['q'], D[c]['pwm']]  # noqa: E731
    tob = lambda c, idx, f: np.einsum('nji,nj->ni', D[c]['R'][idx], f)  # noqa: E731  (world -> body)

    def physics(c, tr, te):
        def vbody(idx, w):
            u = D[c]['v'][idx].copy()
            u[:, :2] -= w
            return tob(c, idx, u)[:, :2]

        y_tr = tob(c, tr, D[c]['fa'][tr])[:, :2]

        def fit(w):
            vb = vbody(tr, w)
            s = np.linalg.norm(vb, axis=1)
            cs, r = [], 0.0
            for i in range(2):
                A = np.c_[-vb[:, i], -s * vb[:, i], np.ones(len(s))]
                p = np.linalg.lstsq(A, y_tr[:, i], rcond=None)[0]
                cs.append(p)
                r += np.sum((y_tr[:, i] - A @ p) ** 2)
            return r, cs
        best = min((fit(np.array([a, e]))[0], a, e) for a in range(-8, 9) for e in range(-8, 9))
        w = minimize(lambda w: fit(w)[0], [best[1], best[2]], method='Nelder-Mead').x
        _, cs = fit(w)
        vb = vbody(te, w)
        s = np.linalg.norm(vb, axis=1)
        pred = np.c_[[-(cs[i][0] * vb[:, i] + cs[i][1] * s * vb[:, i]) + cs[i][2] for i in range(2)]].T
        return np.sqrt(np.mean((tob(c, te, D[c]['fa'][te])[:, :2] - pred) ** 2))

    rows = []
    for h in CONDS:
        n = len(D[h]['t'])
        tr, te = np.arange(N_ADAPT), np.arange(N_ADAPT, n)
        Xo = np.vstack([X(c) for c in CONDS if c != h])
        Yo = np.vstack([D[c]['fa'] for c in CONDS if c != h])
        sc = StandardScaler().fit(Xo)
        m = MLPRegressor(hidden_layer_sizes=(50, 60, 50), activation='relu', max_iter=300, random_state=0,
                         early_stopping=True).fit(sc.transform(Xo), Yo)

        def phi(Z):
            a = sc.transform(Z)
            for W, b in zip(m.coefs_[:-1], m.intercepts_[:-1]):
                a = np.maximum(a @ W + b, 0)
            return np.c_[a, np.ones(len(a))]
        Ftr, Fte = phi(X(h)[tr]), phi(X(h)[te])
        A = np.linalg.solve(Ftr.T @ Ftr + LAM * np.eye(Ftr.shape[1]), Ftr.T @ D[h]['fa'][tr])
        y = tob(h, te, D[h]['fa'][te])[:, :2]
        rmse = lambda p: np.sqrt(np.mean((y - p) ** 2))  # noqa: E731
        r = (rmse(y.mean(0)), physics(h, tr, te),
             rmse(tob(h, te, m.predict(sc.transform(X(h)[te])))[:, :2]), rmse(tob(h, te, Fte @ A)[:, :2]))
        rows.append(r)
        print(f'{h:7s}: held-out body-x,y force RMSE [N]: constant {r[0]:.3f} | physics model (ours) {r[1]:.3f} | '
              f'learned, no adaptation {r[2]:.3f} | learned + 30 s adaptation {r[3]:.3f}')
    r = np.median(np.array(rows), 0)
    print('median: constant %.3f | physics %.3f | learned no-adapt %.3f | learned + adapt %.3f' % tuple(r))
    return np.array(rows)


if __name__ == '__main__':
    run(load(sys.argv[1] if len(sys.argv) > 1 else '../aerorobotics/neural-fly'))
