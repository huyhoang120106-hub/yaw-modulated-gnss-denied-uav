# Exploratory, no flight: if something from OUTSIDE is added, does learning the wind still matter? One-axis error model of what_to_add_model.py (dev wind, 139 segments), each addition with the
# law E2 learned in flight and with the best constant law (e0cm5_pool). Distances at equal safety: each at its own smallest scale with at most 5 % lost. Last block: a single position fix (0.5 m, as the
# model's GNSS) is available ON REQUEST; the filter asks for one when its scaled own bound reaches the limit; reported: distance between fixes. Usage: external_addon_model.py <scratch> <repo root>
import sys, numpy as np, pandas as pd, scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S, root = sys.argv[1:3]; QA0, SL, SA, DT, V, H_S = 0.0095, 0.40, 0.1, 0.05, 5.0, 240
W = io.loadmat(root+'/data/s3_wind.mat', squeeze_me=True, struct_as_record=False); fs = float(W['fs']); seg = W['segs_cms']
g = pd.read_csv(root+'/data/s3_segments.csv').set_index('seed')
e = pd.read_csv(S+'/gh_fc/results/env/fc_features.csv').merge(pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv')[['seed', 'flyer', 't_entry']], on=['seed', 'flyer'], suffixes=('', '_f'))
e = e[e.flyer == 'e2cm5'].set_index('seed').sort_index(); e = e[np.isfinite(e.t_entry)]; ks = e.index.to_numpy(); cls = g['class'].reindex(ks).to_numpy(); te = e.t_entry.to_numpy()
def wind(i, a, b): return seg[int(g.row[ks[i]])-1][:2, int(round((te[i]+a)*fs)):int(round((te[i]+b)*fs))].astype(float)/100
w_ = np.array([wind(i, -80, H_S) for i in range(len(ks))])
LAW = {'learned': np.c_[e.law_sig, e.law_T, e.law_q], 'constant': np.repeat([[.7495, 7.4598, .05831]], len(ks), 0)}
def run(a):
    name, lw, qa, sn, dn, db, fix = a; QA = QA0*qa; n = len(ks); R = 6; bd = db*np.random.default_rng(23).standard_normal((n, 2, R)); rs = np.random.default_rng(11); rg = np.random.default_rng(5); N = w_.shape[2]; k0 = int(80/DT); dt = DT
    F = np.eye(6); F[0, 1] = F[1, 2] = F[1, 3] = dt; F = np.repeat(F[None], n, 0); sg, Tg, q = LAW[lw].T; sg = np.maximum(sg, .05); ag = np.exp(-dt/np.maximum(Tg, .05)); F[:, 5, 5] = ag
    Q = np.zeros((n, 6, 6)); Q[:, 2, 2] = QA**2*dt; Q[:, 1, 1] = .0005**2*dt; Q[:, 3, 3] = 1e-8*dt; Q[:, 4, 4] = np.maximum(q, 1e-3)**2*dt; Q[:, 5, 5] = sg**2*(1-ag**2)
    P = np.zeros((n, 6, 6)); P[:, range(6), range(6)] = np.c_[np.ones(n), np.ones(n)*.25, np.ones(n)*.01, np.ones(n)*.04, np.ones(n)*400, sg**2]
    ex = np.zeros((n, 2, R, 4)); ex[..., 2] = .1*rg.standard_normal((n, 2, R)); ex[..., 3] = .2*rg.standard_normal((n, 2, R)); xh = np.zeros((n, 2, R, 6)); out = []; sd = []; last = np.zeros(n); iv = []
    Ha = np.array([0, SL, 0, 1., SL, SL]); Hp = np.eye(6)[0]; Hv = np.eye(6)[1]; Hs = np.array([0, 1., 0, 0, 1., 1.])
    def upd(P, xh, H, y, r, on=None):
        PH = P@H; s = PH@H+r; K = PH/s[:, None]
        if on is not None: K = K*on[:, None]
        inn = y-xh@H; return P-K[:, :, None]*PH[:, None, :], xh+inn[..., None]*K[:, None, None, :]
    for k in range(N):
        ex[..., 0] += ex[..., 1]*dt; ex[..., 1] += (ex[..., 2]+ex[..., 3])*dt+.0005*np.sqrt(dt)*rg.standard_normal((n, 2, R)); ex[..., 2] += QA*np.sqrt(dt)*rg.standard_normal((n, 2, R))
        P = F@P@F.transpose(0, 2, 1)+Q; xh = np.einsum('nij,narj->nari', F, xh); nz, n1, n2 = rg.standard_normal((3, n, 2, R)); wk = w_[:, :, k][:, :, None]
        P, xh = upd(P, xh, Ha, SL*(ex[..., 1]+wk)+ex[..., 3]+SA*nz, SA**2)
        if k < k0 and k % 4 == 0: P, xh = upd(P, xh, Hp, ex[..., 0]+.5*n1, .25); P, xh = upd(P, xh, Hv, ex[..., 1]+.05*n2, .0025)
        if sn and k % 5 == 0: P, xh = upd(P, xh, Hs, ex[..., 1]+wk+sn*rs.standard_normal((n, 2, R)), sn**2)
        if dn and k >= k0 and k % 5 == 0: P, xh = upd(P, xh, Hv, ex[..., 1]+bd+dn*rs.standard_normal((n, 2, R)), dn**2+5*db**2)
        if k >= k0 and (k-k0) % 20 == 19:
            t = (k-k0+1)*dt; er = ex[..., 0]-xh[..., 0]; b = np.sqrt(5.991*P[:, 0, 0])
            if fix:
                on = fix[0]*b >= fix[1]
                if on.any():
                    r = np.hypot(er[:, 0], er[:, 1]); iv += [(i, t-last[i], (r[i] > fix[1]).mean()) for i in np.flatnonzero(on)]; last[on] = t
                    P, xh = upd(P, xh, Hp, ex[..., 0]+.5*rs.standard_normal((n, 2, R)), .25, on.astype(float))
            else: out.append(er); sd.append(b)
    if fix: return name, lw, np.array(iv), None
    E = np.array(out); return name, lw, np.hypot(E[:, :, 0], E[:, :, 1]), np.array(sd)
def score(r, b, c, lim):
    t = np.arange(len(r))+1; hit = c*b >= lim; k = np.where(hit.any(0), hit.argmax(0)-1, len(r)-1); d = np.where(k >= 0, t[np.maximum(k, 0)]*V, 0.)
    ok = np.array([r[np.maximum(k, 0), range(len(k)), m] <= lim for m in range(r.shape[2])]).T; return d[:, None]*ok, 1-ok
if __name__ == '__main__':
    adds = [('nothing (E2 as it is)', 1, 0, 0, 0), ('IMU x5 better', .2, 0, 0, 0), ('airspeed sensor 0.2 m/s, two axes', 1, .2, 0, 0), ('ground speed, 5 % bias', 1, 0, .3, .25), ('ground speed, 3 % bias', 1, 0, .2, .15), ('ground speed, 1 % bias', 1, 0, .1, .05)]
    CF = [1.0, 1.2, 1.4, 1.6, 1.8]; jobs = [(a[0], l)+a[1:]+(None,) for a in adds for l in LAW]+[('fix', l, 1, 0, 0, 0, (c, lim)) for lim in (10, 25) for l in LAW for c in CF]
    with ProcessPoolExecutor() as p: res = list(p.map(run, jobs))
    CG = np.arange(.4, 4.01, .1); R0 = {(n, l): (r, b) for n, l, r, b in res if b is not None}
    for lim in (10, 25):
        print(f'+-{lim} m, equal safety (<= 5 % lost): mean safe distance [m] with the learned law | with the constant law | ratio, light / moderate / strong | scales')
        for a in adds:
            o = {}
            for l in LAW:
                r, b = R0[a[0], l]; z = next((c for c in CG if score(r, b, c, lim)[1].mean() <= .05), CG[-1]); o[l] = (score(r, b, z, lim)[0], z)
            x, y = o['learned'][0], o['constant'][0]; print(f'  {a[0]:36s} | {x.mean():6.1f} | {y.mean():6.1f} | {x.mean()/y.mean():.2f}  ', ' / '.join('%.2f' % (x[cls == c].mean()/y[cls == c].mean()) for c in ('light', 'moderate', 'strong')), '| %.1f %.1f' % (o['learned'][1], o['constant'][1]))
    print('position fix on request: scale, share of requests that came too late (error already over the limit), mean distance between fixes [m], fixes per km')
    for j, (n, l, iv, _) in zip(jobs, res):
        if n == 'fix':
            m = pd.DataFrame(iv, columns=['i', 't', 'late']); d = 5*m.t.mean(); print(f'  +-{j[6][1]} m {l:8s} c {j[6][0]:.1f} | late {100*m.late.mean():4.1f} % | {d:6.1f} m | {1000/d:.1f} per km')
