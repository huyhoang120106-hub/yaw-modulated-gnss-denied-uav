# Exploratory, no flight: devices that measure the ground speed ALONG THE TRACK ONLY (a thread or fibre paid out behind the drone and lying on the ground; two laser rangefinders, fore and aft, that see the
# same ground profile one after the other). Axis 0 = along track gets the speed measurement with a constant unknown bias (seventh state, prior = its spread), axis 1 = cross track gets nothing and rests
# on the drag and the wind law. Same one-axis model, wind and scoring as radar_dropout_model.py. Usage: along_track_model.py <scratch> <repo root>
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
    name, lw, dn, db, off, on_, both = a; qa, sn, fix = 1, 0, None; QA = QA0*qa; n = len(ks); R = 6; bd = db*np.random.default_rng(23).standard_normal((n, 2, R)); rs = np.random.default_rng(11); rg = np.random.default_rng(5); N = w_.shape[2]; k0 = int(80/DT); dt = DT
    F = np.eye(7); F[0, 1] = F[1, 2] = F[1, 3] = dt; F = np.repeat(F[None], n, 0); sg, Tg, q = LAW[lw].T; sg = np.maximum(sg, .05); ag = np.exp(-dt/np.maximum(Tg, .05)); F[:, 5, 5] = ag
    Q = np.zeros((n, 7, 7)); Q[:, 2, 2] = QA**2*dt; Q[:, 1, 1] = .0005**2*dt; Q[:, 3, 3] = 1e-8*dt; Q[:, 4, 4] = np.maximum(q, 1e-3)**2*dt; Q[:, 5, 5] = sg**2*(1-ag**2)
    P = np.zeros((2, n, 7, 7)); P[:, :, range(7), range(7)] = np.c_[np.ones(n), np.ones(n)*.25, np.ones(n)*.01, np.ones(n)*.04, np.ones(n)*400, sg**2, np.ones(n)*max(db, 1e-6)**2]
    ex = np.zeros((n, 2, R, 4)); ex[..., 2] = .1*rg.standard_normal((n, 2, R)); ex[..., 3] = .2*rg.standard_normal((n, 2, R)); xh = np.zeros((n, 2, R, 7)); out = []; sd = []; last = np.zeros(n); iv = []
    Ha = np.array([0, SL, 0, 1., SL, SL, 0]); Hp = np.eye(7)[0]; Hv = np.eye(7)[1]; Hr = np.array([0, 1., 0, 0, 0, 0, 1.]); Hs = None
    def upd(P, xh, H, y, r, on=None):
        PH = P@H; s = PH@H+r; K = PH/s[..., None]
        if on is not None: K = K*np.array(on, float)[:, None, None]
        inn = y-xh@H; return P-K[..., :, None]*PH[..., None, :], xh+inn[..., None]*K.transpose(1, 0, 2)[:, :, None, :]
    for k in range(N):
        ex[..., 0] += ex[..., 1]*dt; ex[..., 1] += (ex[..., 2]+ex[..., 3])*dt+.0005*np.sqrt(dt)*rg.standard_normal((n, 2, R)); ex[..., 2] += QA*np.sqrt(dt)*rg.standard_normal((n, 2, R))
        P = F[None]@P@F.transpose(0, 2, 1)[None]+Q[None]; xh = np.einsum('nij,narj->nari', F, xh); nz, n1, n2 = rg.standard_normal((3, n, 2, R)); wk = w_[:, :, k][:, :, None]
        P, xh = upd(P, xh, Ha, SL*(ex[..., 1]+wk)+ex[..., 3]+SA*nz, SA**2)
        if k < k0 and k % 4 == 0: P, xh = upd(P, xh, Hp, ex[..., 0]+.5*n1, .25); P, xh = upd(P, xh, Hv, ex[..., 1]+.05*n2, .0025)
        if sn and k % 5 == 0: P, xh = upd(P, xh, Hs, ex[..., 1]+wk+sn*rs.standard_normal((n, 2, R)), sn**2)
        if dn and k >= k0 and k % 5 == 0 and ((k-k0)*dt) % (off+on_) >= off: P, xh = upd(P, xh, Hr, ex[..., 1]+bd+dn*rs.standard_normal((n, 2, R)), dn**2, (1, both))
        if k >= k0 and (k-k0) % 20 == 19:
            t = (k-k0+1)*dt; er = ex[..., 0]-xh[..., 0]; b = np.sqrt(5.991*P[:, :, 0, 0].max(0)) if both else np.sqrt(3.841*P[1, :, 0, 0]+5.991*P[0, :, 0, 0])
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
    pats = [('nothing', 0, 0, 1, 0, 1), ('along track, bias 1 %', .2, .05, 0, 1, 0), ('along track, bias 3 %', .2, .15, 0, 1, 0), ('along track, bias 5 %', .2, .25, 0, 1, 0), ('both axes, bias 1 %', .2, .05, 0, 1, 1), ('both axes, bias 3 %', .2, .15, 0, 1, 1)]
    jobs = [(p[0], l)+p[1:] for p in pats for l in LAW]
    with ProcessPoolExecutor() as p: res = {(n, l): (r, b) for n, l, r, b in p.map(run, jobs)}
    CG = np.arange(.4, 6.01, .1)
    for lim in (10, 25):
        print(f'+-{lim} m, mean safe distance [m] learned law | constant law | ratio | light / moderate / strong | scales | median distance to the limit, learned / constant')
        for a in pats:
            o = {}; md = []
            for l in LAW:
                r, b = res[a[0], l]; z = next((c for c in CG if score(r, b, c, lim)[1].mean() <= .05), CG[-1]); o[l] = (score(r, b, z, lim)[0], z); h = r > lim; md.append(5*np.median(np.where(h.any(0), h.argmax(0)+1, len(r))))
            x, y = o['learned'][0], o['constant'][0]; print(f'  {a[0]:20s} | {x.mean():6.1f} | {y.mean():6.1f} | {x.mean()/y.mean():.2f} |', ' / '.join('%.2f' % (x[cls == c].mean()/y[cls == c].mean()) for c in ('light', 'moderate', 'strong')), '| %.1f %.1f | %4.0f / %4.0f' % (o['learned'][1], o['constant'][1], *md))
