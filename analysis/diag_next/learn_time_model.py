# Exploratory, no flight: how long must E2 observe the wind before the loss? Design numbers for LEARN_criteria.md. One-axis error model of wind_preview_model.py on the measured dev wind
# (139 segments), with the law fitted by a port of E2_WIND_LAW on the last X s of the measured wind (1 Hz, plus 0.2 m/s white noise) instead of the law of the flight.
# Usage: learn_time_model.py <scratch> <repo root>
import sys, numpy as np, pandas as pd, scipy.io as io
from concurrent.futures import ProcessPoolExecutor
from scipy.optimize import nnls
S, root = sys.argv[1:3]; QA, SL, SA, DT, V, H_S = 0.0095, 0.40, 0.1, 0.05, 5.0, 120
LAGS = [1, 2, 3, 5, 7, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300]; NPAIR = 30; TG = np.geomspace(.5, 300, 60)
W = io.loadmat(root+'/data/s3_wind.mat', squeeze_me=True, struct_as_record=False); fs = float(W['fs']); seg = W['segs_cms']
g = pd.read_csv(root+'/data/s3_segments.csv').set_index('seed')
e = pd.read_csv(S+'/gh_fc/results/env/fc_features.csv').merge(pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv')[['seed', 'flyer', 't_entry']], on=['seed', 'flyer'], suffixes=('', '_f'))
e = e[e.flyer == 'e2cm5'].set_index('seed').sort_index(); e = e[np.isfinite(e.t_entry)]; ks = e.index.to_numpy(); cls = g['class'].reindex(ks).to_numpy(); te = e.t_entry.to_numpy()
def wind(i, a, b): return seg[int(g.row[ks[i]])-1][:2, int(round((te[i]+a)*fs)):int(round((te[i]+b)*fs))].astype(float)/100
w_ = np.array([wind(i, -80, H_S) for i in range(len(ks))])
def law(w):
    n = w.shape[1]; tau, D = [], []
    for L in LAGS:
        if n-L >= NPAIR: tau.append(L); D.append(max(np.mean(np.sum((w[:, L:]-w[:, :-L])**2, 0))/4, 1e-9))
    if len(tau) < 3: return None
    tau, D = np.array(tau, float), np.array(D); best = (np.inf, None)
    for T in TG:
        x, r = nnls(np.c_[1-np.exp(-tau/T), tau/2, np.ones(len(tau))]/D[:, None], np.ones(len(tau)))
        if r < best[0]: best = (r, (np.sqrt(x[0]), T, np.sqrt(x[1])))
    return best[1]
def laws(X):
    rg = np.random.default_rng(3); o = []
    for i in range(len(ks)):
        w = wind(i, -min(X, te[i]), 0)[:, ::int(fs)]; o.append(law(w+.2*rg.standard_normal(w.shape)))
    return np.array(o)
def run(a):
    name, L = a; n = len(ks); R = 6; rg = np.random.default_rng(5); N = w_.shape[2]; k0 = int(80/DT); dt = DT
    F = np.eye(6); F[0, 1] = F[1, 2] = F[1, 3] = dt; F = np.repeat(F[None], n, 0); sg, Tg, q = L.T; sg = np.maximum(sg, .05); ag = np.exp(-dt/np.maximum(Tg, .05)); F[:, 5, 5] = ag
    Q = np.zeros((n, 6, 6)); Q[:, 2, 2] = QA**2*dt; Q[:, 1, 1] = .0005**2*dt; Q[:, 3, 3] = 1e-8*dt; Q[:, 4, 4] = np.maximum(q, 1e-3)**2*dt; Q[:, 5, 5] = sg**2*(1-ag**2)
    P = np.zeros((n, 6, 6)); P[:, range(6), range(6)] = np.c_[np.ones(n), np.ones(n)*.25, np.ones(n)*.01, np.ones(n)*.04, np.ones(n)*400, sg**2]
    ex = np.zeros((n, 2, R, 4)); ex[..., 2] = .1*rg.standard_normal((n, 2, R)); ex[..., 3] = .2*rg.standard_normal((n, 2, R)); xh = np.zeros((n, 2, R, 6)); out = []; sd = []
    Ha = np.array([0, SL, 0, 1., SL, SL]); Hp = np.eye(6)[0]; Hv = np.eye(6)[1]
    def upd(P, xh, H, y, r):
        PH = P@H; s = PH@H+r; K = PH/s[:, None]; inn = y-xh@H; return P-K[:, :, None]*PH[:, None, :], xh+inn[..., None]*K[:, None, None, :]
    for k in range(N):
        ex[..., 0] += ex[..., 1]*dt; ex[..., 1] += (ex[..., 2]+ex[..., 3])*dt+.0005*np.sqrt(dt)*rg.standard_normal((n, 2, R)); ex[..., 2] += QA*np.sqrt(dt)*rg.standard_normal((n, 2, R))
        P = F@P@F.transpose(0, 2, 1)+Q; xh = np.einsum('nij,narj->nari', F, xh); nz, n1, n2 = rg.standard_normal((3, n, 2, R)); wk = w_[:, :, k][:, :, None]
        P, xh = upd(P, xh, Ha, SL*(ex[..., 1]+wk)+ex[..., 3]+SA*nz, SA**2)
        if k < k0 and k % 4 == 0: P, xh = upd(P, xh, Hp, ex[..., 0]+.5*n1, .25); P, xh = upd(P, xh, Hv, ex[..., 1]+.05*n2, .0025)
        if k >= k0 and (k-k0) % 20 == 19: out.append(ex[..., 0]-xh[..., 0]); sd.append(P[:, 0, 0].copy())
    E = np.array(out); return name, np.hypot(E[:, :, 0], E[:, :, 1]), np.sqrt(5.991*np.array(sd))
def score(r, b, c, lim):
    t = np.arange(len(r))+1; hit = c*b >= lim; k = np.where(hit.any(0), hit.argmax(0)-1, len(r)-1)      # the last sample before the scaled bound reaches the limit
    d = np.where(k >= 0, t[np.maximum(k, 0)]*V, 0.); ok = np.array([r[np.maximum(k, 0), range(len(k)), m] <= lim for m in range(r.shape[2])]).T
    return d[:, None]*ok, 1-ok
if __name__ == '__main__':
    X = [60, 120, 300, 600, 900]; full = np.c_[e.law_sig, e.law_T, e.law_q]; Ls = {x: laws(x) for x in X}
    print('port check at 900 s against the law of the flight: rank correlation sigma %.2f, median sigma %.2f / %.2f, q %.3f / %.3f' % (pd.Series(Ls[900][:, 0]).corr(pd.Series(full[:, 0]), 'spearman'), np.median(Ls[900][:, 0]), np.median(full[:, 0]), np.median(Ls[900][:, 2]), np.median(full[:, 2])))
    pool = np.repeat([[float(v) for v in sys.argv[3:6]]], len(ks), 0) if len(sys.argv) > 3 else None
    jobs = [(f'last {x} s', Ls[x]) for x in X]+[('law of the flight', full)]+([('constant law (pool)', pool)] if pool is not None else [])
    with ProcessPoolExecutor() as p: res = {n: (r, b) for n, r, b in p.map(run, jobs)}
    CG = np.arange(.6, 3.01, .1)
    for lim, cf in ((10, 1.2), (25, 1.3)):
        print(f'+-{lim} m | median true run | at the frozen scale {cf}: lost %, mean safe distance | at equal safety (own smallest scale with <= 5 % lost): scale, lost %, mean safe distance, per class')
        for n, (r, b) in res.items():
            s, l = score(r, b, cf, lim); z = next((c for c in CG if score(r, b, c, lim)[1].mean() <= .05), CG[-1]); s2, l2 = score(r, b, z, lim); hit = r > lim; t = np.where(hit.any(0), hit.argmax(0)+1, len(r))*V
            print(f'  {n:20s} | {np.median(t):4.0f} | {100*l.mean():4.1f} {s.mean():6.1f} | {z:.1f} {100*l2.mean():4.1f} {s2.mean():6.1f} |', ' '.join('%5.1f' % s2[cls == c].mean() for c in ('light', 'moderate', 'strong')))
