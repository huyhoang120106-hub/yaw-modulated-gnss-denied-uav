"""Neural-Fly's own method (DAIML, the authors' code and hyperparameters) vs our physics drag model on their
held-out test flights (analysis/staged/env/NF_check.md, check 6). No Neural-Fly code or data in this repo (licence:
personal / educational use only, written permission needed for further use): pass the path of a local clone of
https://github.com/aerorobotics/neural-fly; its mlmodel.py / utils.py are imported from there.

Exactly as their training-and-validation.ipynb:
  train  data/training (6 wind conditions, random trajectories); dim_a 3; features v, q, pwm; label fa;
         crossentropy adversary; K_shot 32, phi_shot 256, alpha 0.01, lr 5e-4, frequency_h 2, SN 2, gamma 10;
         2/3 / 1/3 random split per condition; the model of epoch 200 (their stopping_epoch);
  test   data/experiment, baseline controller, figure-8, conditions nowind / 35wind / 70wind / 100wind (their regex)
         plus 70p20sint (gusty, 70 % +- 20 % sinusoid; not in their regex, added here);
         adapt a by least squares on samples 0:1000 (20 s), predict 1000:2000 (their vis_validation indices).
Only deviation: DataLoader num_workers 0 (no effect on the algorithm). Several training seeds (their notebook does
not fix one).
Physics model (ours): on the same 20 s, body x, y: f_i = -(c1 v_i + c2 |v| v_i) + b_i on the body air velocity with a
free constant horizontal wind (grid + Nelder-Mead), per-axis least squares; predict the next 20 s.
Score: body x, y force RMSE [N] (Neural-Fly's world-frame prediction rotated to body); world x, y also printed.
Run: python -I experiments/nf/nf_daiml_vs_physics.py <neural-fly clone> [n_seeds]
"""
import os
import sys
import warnings

import numpy as np
import torch
import torch.nn as nn
import torch.optim as optim
from scipy.optimize import minimize
from torch.utils.data.dataset import random_split

warnings.filterwarnings('ignore')
ROOT = sys.argv[1] if len(sys.argv) > 1 else '../aerorobotics/neural-fly'
NSEED = int(sys.argv[2]) if len(sys.argv) > 2 else 5
sys.path.insert(0, ROOT)
import mlmodel  # noqa: E402  (the authors' code)
import utils    # noqa: E402

torch.set_default_dtype(torch.float64)
IA, IV = (0, 1000), (1000, 2000)       # their adaptation / validation indices


def train(Data, seed):
    torch.manual_seed(seed)
    np.random.seed(seed)
    o = {'dim_x': Data[0].X.shape[1], 'dim_y': Data[0].Y.shape[1], 'num_c': len(Data), 'features': ['v', 'q', 'pwm'],
         'dim_a': 3, 'loss_type': 'crossentropy-loss', 'shuffle': True, 'K_shot': 32, 'phi_shot': 256, 'alpha': 0.01,
         'learning_rate': 5e-4, 'frequency_h': 2, 'SN': 2., 'gamma': 10., 'num_epochs': 201}
    TL, AL = [], []
    for i in range(o['num_c']):
        full = mlmodel.MyDataset(Data[i].X, Data[i].Y, Data[i].C)
        n = len(Data[i].X)
        tr, ad = random_split(full, [int(2 / 3 * n), n - int(2 / 3 * n)])
        TL.append(torch.utils.data.DataLoader(tr, batch_size=o['phi_shot'], shuffle=True, num_workers=0))
        AL.append(torch.utils.data.DataLoader(ad, batch_size=o['K_shot'], shuffle=True, num_workers=0))
    phi, h = mlmodel.Phi_Net(o), mlmodel.H_Net_CrossEntropy(o)
    crit, crit_h = nn.MSELoss(), nn.CrossEntropyLoss()
    opt_h = optim.Adam(h.parameters(), lr=o['learning_rate'])
    opt_p = optim.Adam(phi.parameters(), lr=o['learning_rate'])
    for epoch in range(o['num_epochs']):            # their loop, verbatim in substance; epoch 200 is the last
        arr = np.arange(o['num_c'])
        np.random.shuffle(arr)
        for i in arr:
            with torch.no_grad():
                k = next(iter(AL[i]))
                d = next(iter(TL[i]))
            opt_p.zero_grad()
            P = phi(k['input'])
            a = torch.inverse(P.T @ P) @ P.T @ k['output']
            if torch.norm(a, 'fro') > o['gamma']:
                a = a / torch.norm(a, 'fro') * o['gamma']
            cl = d['c'].type(torch.long)
            loss_f = crit(phi(d['input']) @ a, d['output'])
            loss_c = crit_h(h(phi(d['input'])), cl)
            (loss_f - o['alpha'] * loss_c).backward()
            opt_p.step()
            if np.random.rand() <= 1.0 / o['frequency_h']:
                opt_h.zero_grad()
                crit_h(h(phi(d['input'])), cl).backward()
                opt_h.step()
            for p in phi.parameters():
                M = p.detach().numpy()
                if M.ndim > 1:
                    s = np.linalg.norm(M, 2)
                    if s > o['SN']:
                        p.data = p / s * o['SN']
    phi.eval()
    return phi, o


def physics(R, v, fa, tr, te):
    tob = lambda idx, f: np.einsum('nji,nj->ni', R[idx], f)  # noqa: E731
    ytr = tob(tr, fa[tr])[:, :2]

    def vb(idx, w):
        u = v[idx].copy()
        u[:, :2] -= w
        return tob(idx, u)[:, :2]

    def fit(w):
        V = vb(tr, w)
        s = np.linalg.norm(V, axis=1)
        cs, r = [], 0.0
        for i in range(2):
            A = np.c_[-V[:, i], -s * V[:, i], np.ones(len(s))]
            p = np.linalg.lstsq(A, ytr[:, i], rcond=None)[0]
            cs.append(p)
            r += np.sum((ytr[:, i] - A @ p) ** 2)
        return r, cs
    best = min((fit(np.array([a, e]))[0], a, e) for a in range(-8, 9) for e in range(-8, 9))
    w = minimize(lambda w: fit(w)[0], [best[1], best[2]], method='Nelder-Mead').x
    _, cs = fit(w)
    V = vb(te, w)
    s = np.linalg.norm(V, axis=1)
    return np.c_[[-(cs[i][0] * V[:, i] + cs[i][1] * s * V[:, i]) + cs[i][2] for i in range(2)]].T


def main():
    cwd = os.getcwd()
    os.chdir(ROOT)
    Data = utils.format_data(utils.load_data('data/training'), features=['v', 'q', 'pwm'], output='fa')
    rawT = utils.load_data('data/experiment', expnames='(baseline_)(([0-9]*|no)wind|70p20sint)')
    os.chdir(cwd)
    Test = utils.format_data(rawT, features=['v', 'q', 'pwm'], output='fa')
    order = ['nowind', '35wind', '70wind', '100wind', '70p20sint']
    idx = {t.meta['condition']: i for i, t in enumerate(Test)}
    tr, te = np.arange(*IA), np.arange(*IV)
    rows = {c: {'const': None, 'phys': None, 'nf': []} for c in order}
    for c in order:
        r = rawT[idx[c]]
        y = np.einsum('nji,nj->ni', r['R'][te], r['fa'][te])[:, :2]
        rows[c]['const'] = np.sqrt(np.mean((y - y.mean(0)) ** 2))
        rows[c]['phys'] = np.sqrt(np.mean((y - physics(r['R'], r['v'], r['fa'], tr, te)) ** 2))
    for sd in range(NSEED):
        phi, o = train(Data, sd)
        for c in order:
            t, r = Test[idx[c]], rawT[idx[c]]
            _, yv, _, _ = mlmodel.validation(phi, None, t.X[tr], t.Y[tr], t.X[te], o)
            pb = np.einsum('nji,nj->ni', r['R'][te], yv)[:, :2]
            y = np.einsum('nji,nj->ni', r['R'][te], r['fa'][te])[:, :2]
            rows[c]['nf'].append((np.sqrt(np.mean((y - pb) ** 2)), np.sqrt(np.mean((t.Y[te, :2] - yv[:, :2]) ** 2))))
        print(f'seed {sd} trained', flush=True)
    print('\nHeld-out figure-8 flights, adapt 20 s, predict the next 20 s; body x, y force RMSE [N]')
    print('condition  | constant | physics (ours) | Neural-Fly DAIML: median over seeds [min, max] | NF world x,y')
    for c in order:
        nf = np.array(rows[c]['nf'])
        print(f'{c:10s} | {rows[c]["const"]:8.3f} | {rows[c]["phys"]:14.3f} | {np.median(nf[:, 0]):.3f} '
              f'[{nf[:, 0].min():.3f}, {nf[:, 0].max():.3f}] | {np.median(nf[:, 1]):.3f}')
    ph = np.array([rows[c]['phys'] for c in order])
    nf = np.array([np.median(np.array(rows[c]['nf'])[:, 0]) for c in order])
    print(f'median over conditions: physics {np.median(ph):.3f} | Neural-Fly {np.median(nf):.3f} | NF / physics '
          f'per condition {np.round(nf / ph, 2).tolist()}')


if __name__ == '__main__':
    main()
