# Exploratory, no flight: which addition would make the drone fly farther after the GNSS loss? One-axis error model of wind_preview_model.py (dev wind, 139 segments, laws of run fc).
# Doppler: ground velocity at 4 Hz, white noise plus a constant bias per run that the filter does not know (its R is inflated by the bias variance), used after the loss. IMU x5: the
# accelerometer/tilt random walk divided by 5. Faster: the same time errors read at 14 m/s (the drag slope is left as at 5 m/s: optimistic). Usage: what_to_add_model.py <scratch> <repo root>
import sys, numpy as np, pandas as pd, scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S, root = sys.argv[1:3]; QA0, SL, SA, DT, V, H_S = 0.0095, 0.40, 0.1, 0.05, 5.0, 240
W = io.loadmat(root+'/data/s3_wind.mat', squeeze_me=True, struct_as_record=False); fs = float(W['fs']); seg = W['segs_cms']
g = pd.read_csv(root+'/data/s3_segments.csv').set_index('seed')
e = pd.read_csv(S+'/gh_fc/results/env/fc_features.csv').merge(pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv')[['seed', 'flyer', 't_entry']], on=['seed', 'flyer'], suffixes=('', '_f'))
e = e[e.flyer == 'e2cm5'].set_index('seed').sort_index(); e = e[np.isfinite(e.t_entry)]; ks = e.index.to_numpy(); cls = g['class'].reindex(ks).to_numpy(); te = e.t_entry.to_numpy()
def wind(i, a, b): return seg[int(g.row[ks[i]])-1][:2, int(round((te[i]+a)*fs)):int(round((te[i]+b)*fs))].astype(float)/100
w_ = np.array([wind(i, -80, H_S) for i in range(len(ks))]); L = np.c_[e.law_sig, e.law_T, e.law_q]
def run(a):
    name, qa, dn, db = a; QA = QA0*qa; sn = tau = 0; bd = db*np.random.default_rng(23).standard_normal((len(ks), 2, 6)); rs = np.random.default_rng(11); n = len(ks); R = 6; rg = np.random.default_rng(5); N = w_.shape[2]; k0 = int(80/DT); dt = DT
    F = np.eye(6); F[0, 1] = F[1, 2] = F[1, 3] = dt; F = np.repeat(F[None], n, 0); sg, Tg, q = L.T; sg = np.maximum(sg, .05); ag = np.exp(-dt/np.maximum(Tg, .05)); F[:, 5, 5] = ag
    Q = np.zeros((n, 6, 6)); Q[:, 2, 2] = QA**2*dt; Q[:, 1, 1] = .0005**2*dt; Q[:, 3, 3] = 1e-8*dt; Q[:, 4, 4] = np.maximum(q, 1e-3)**2*dt; Q[:, 5, 5] = sg**2*(1-ag**2)
    P = np.zeros((n, 6, 6)); P[:, range(6), range(6)] = np.c_[np.ones(n), np.ones(n)*.25, np.ones(n)*.01, np.ones(n)*.04, np.ones(n)*400, sg**2]
    ex = np.zeros((n, 2, R, 4)); ex[..., 2] = .1*rg.standard_normal((n, 2, R)); ex[..., 3] = .2*rg.standard_normal((n, 2, R)); xh = np.zeros((n, 2, R, 6)); out = []
    Ha = np.array([0, SL, 0, 1., SL, SL]); Hp = np.eye(6)[0]; Hv = np.eye(6)[1]; Hs = np.array([0, 1., 0, 0, 1., 1.])
    def upd(P, xh, H, y, r):
        PH = P@H; s = PH@H+r; K = PH/s[:, None]; inn = y-xh@H; return P-K[:, :, None]*PH[:, None, :], xh+inn[..., None]*K[:, None, None, :]
    for k in range(N):
        ex[..., 0] += ex[..., 1]*dt; ex[..., 1] += (ex[..., 2]+ex[..., 3])*dt+.0005*np.sqrt(dt)*rg.standard_normal((n, 2, R)); ex[..., 2] += QA*np.sqrt(dt)*rg.standard_normal((n, 2, R))
        P = F@P@F.transpose(0, 2, 1)+Q; xh = np.einsum('nij,narj->nari', F, xh); nz, n1, n2, n3 = rg.standard_normal((4, n, 2, R)); wk = w_[:, :, k][:, :, None]
        P, xh = upd(P, xh, Ha, SL*(ex[..., 1]+wk)+ex[..., 3]+SA*nz, SA**2)
        if k < k0 and k % 4 == 0: P, xh = upd(P, xh, Hp, ex[..., 0]+.5*n1, .25); P, xh = upd(P, xh, Hv, ex[..., 1]+.05*n2, .0025)
        if sn and k % 5 == 0: P, xh = upd(P, xh, Hs, ex[..., 1]+wk+sn*rs.standard_normal((n, 2, R)), sn**2)
        if dn and k >= k0 and k % 5 == 0: P, xh = upd(P, xh, Hv, ex[..., 1]+bd+dn*rs.standard_normal((n, 2, R)), dn**2+5*db**2)
        if k >= k0 and (k-k0) % 5 == 4: out.append(ex[..., :1]-xh[..., :1])
    return name, np.array(out)[..., 0]
def dist(E):
    r = np.hypot(E[:, :, 0], E[:, :, 1]); t = (np.arange(len(r))+1)*.25
    o = []
    for lim in (10, 25):
        hit = r > lim; o.append(np.where(hit.any(0), t[hit.argmax(0)], t[-1])*V)
    return o
if __name__ == '__main__':
    jobs = [('E2 now', 1, 0, 0), ('IMU x5 better', .2, 0, 0), ('Doppler noise 0.1, bias 0.05 m/s (1 %% of 5 m/s)', 1, .1, .05), ('Doppler noise 0.2, bias 0.15 m/s (3 %%)', 1, .2, .15), ('Doppler noise 0.3, bias 0.25 m/s (5 %%)', 1, .3, .25)]
    print('median distance [m] | to a 10 m error: all, light, moderate, strong | to a 25 m error | flights that never got there in %d s' % H_S)
    def show(name, E, f=1.):
        a, b = dist(E); hit = (np.hypot(E[:, :, 0], E[:, :, 1]) > 10).any(0)
        print(f'{name.replace("%%", "%"):52s} |', ' '.join('%4.0f' % (f*np.median(a[m])) for m in (cls != '', cls == 'light', cls == 'moderate', cls == 'strong')), '| %4.0f | %.2f' % (f*np.median(b), 1-hit.mean()))
    with ProcessPoolExecutor(4) as ex_: res = list(ex_.map(run, jobs))
    for n, E in res: show(n, E)
    show('E2 now, flown at 14 m/s', res[0][1], 14/5)
