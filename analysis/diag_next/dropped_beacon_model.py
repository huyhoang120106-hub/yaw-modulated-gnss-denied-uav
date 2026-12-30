# Exploratory, no flight: the drone carries N small radio beacons and drops them itself after the GNSS loss, alternately to the left and right of its track; each lies where the drone THINKS it dropped it
# and gives a range while in reach. How far does the drone get, and does the learned wind law still matter? Error model of external_addon_model.py on the dev wind (139 segments), both axes and the beacons
# in one filter (12 + 2N states). MY ASSUMPTIONS, no source yet: range noise 0.3 m at 2 Hz, reach 100 m (second block 50 m), one beacon every 40 m starting at the loss, 10 m to the side, landing scatter 2 m,
# height known, no blocked signal, every beacon survives. Usage: dropped_beacon_model.py <scratch> <repo root>
import sys, numpy as np, pandas as pd, scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S, root = sys.argv[1:3]; QA, SL, SA, DT, V, H_S, R = 0.0095, 0.40, 0.1, 0.1, 5.0, 240, 2
W = io.loadmat(root+'/data/s3_wind.mat', squeeze_me=True, struct_as_record=False); fs = float(W['fs']); seg = W['segs_cms']
g = pd.read_csv(root+'/data/s3_segments.csv').set_index('seed')
e = pd.read_csv(S+'/gh_fc/results/env/fc_features.csv').merge(pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv')[['seed', 'flyer', 't_entry']], on=['seed', 'flyer'], suffixes=('', '_f'))
e = e[e.flyer == 'e2cm5'].set_index('seed').sort_index(); e = e[np.isfinite(e.t_entry)]; ks = e.index.to_numpy(); te = e.t_entry.to_numpy()
def wind(i, a, b): return seg[int(g.row[ks[i]])-1][:2, int(round((te[i]+a)*fs)):int(round((te[i]+b)*fs))].astype(float)[:, ::2]/100
w_ = np.repeat(np.array([wind(i, -80, H_S) for i in range(len(ks))]), R, 0)
LAW = {'learned': np.repeat(np.c_[e.law_sig, e.law_T, e.law_q], R, 0), 'constant': np.repeat([[.7495, 7.4598, .05831]], len(w_), 0)}
def run(a):
    N, lw, reach = a; n = len(w_); m = 12+2*N; rg = np.random.default_rng(5); rs = np.random.default_rng(11); dt = DT; k0 = int(80/dt); sg, Tg, q = LAW[lw].T; sg = np.maximum(sg, .05); ag = np.exp(-dt/np.maximum(Tg, .05))
    F = np.repeat(np.eye(m)[None], n, 0); Q = np.zeros((n, m, m)); P = np.zeros((n, m, m)); xh = np.zeros((n, m)); ex = np.zeros((n, 2, 4)); ex[..., 2] = .1*rg.standard_normal((n, 2)); ex[..., 3] = .2*rg.standard_normal((n, 2))
    for o in (0, 6):
        F[:, o, o+1] = F[:, o+1, o+2] = F[:, o+1, o+3] = dt; F[:, o+5, o+5] = ag; Q[:, range(o, o+6), range(o, o+6)] = np.c_[np.zeros(n), np.full(n, .0005**2*dt), np.full(n, QA**2*dt), np.full(n, 1e-8*dt), np.maximum(q, 1e-3)**2*dt, sg**2*(1-ag**2)]
        P[:, range(o, o+6), range(o, o+6)] = np.c_[np.ones(n), np.ones(n)*.25, np.ones(n)*.01, np.ones(n)*.04, np.ones(n)*400, sg**2]
    I = np.eye(m); B = np.zeros((n, N, 2)); eB = np.zeros((n, N, 2)); up = 0; E = []; b = []
    def upd(P, xh, H, inn, r, on=1.):
        PH = np.einsum('nij,nj->ni', P, H); K = PH/(np.einsum('ni,ni->n', PH, H)+r)[:, None]*np.reshape(on, (-1, 1)); return P-K[:, :, None]*PH[:, None, :], xh+K*inn[:, None]
    for k in range(w_.shape[2]):
        ex[..., 0] += ex[..., 1]*dt; ex[..., 1] += (ex[..., 2]+ex[..., 3])*dt+.0005*np.sqrt(dt)*rg.standard_normal((n, 2)); ex[..., 2] += QA*np.sqrt(dt)*rg.standard_normal((n, 2))
        P = F@P@F.transpose(0, 2, 1)+Q; xh = np.einsum('nij,nj->ni', F, xh); nz, n1, n2 = rg.standard_normal((3, n, 2)); t = (k+1-k0)*dt; T = np.array([V*t, 0.])
        for x, o in ((0, 0), (1, 6)):
            H = np.zeros(m); H[[o+1, o+4, o+5]] = SL; H[o+3] = 1; P, xh = upd(P, xh, np.repeat(H[None], n, 0), SL*(ex[:, x, 1]+w_[:, x, k])+ex[:, x, 3]+SA/np.sqrt(2)*nz[:, x]-xh@H, SA**2/2)
            if k < k0 and k % 2 == 0:
                for j, s, z in ((0, .5, n1), (1, .05, n2)): P, xh = upd(P, xh, np.repeat(I[o+j][None], n, 0), ex[:, x, j]+s*z[:, x]-xh[:, o+j], s*s)
        if k >= k0:
            if up < N and V*t >= 40*up:
                j = 12+2*up; l = 2*rs.standard_normal((n, 2)); B[:, up] = T+[0, 10*(-1)**up]; eB[:, up] = ex[..., 0]-xh[:, [0, 6]]+l
                for x, o in ((0, 0), (1, 6)): P[:, j+x, :] = P[:, o, :]; P[:, :, j+x] = P[:, :, o]; P[:, j+x, j+x] += 0
                for x, o in ((0, 0), (1, 6)): P[:, j+x, j+x] = P[:, o, o]+4.
                P[:, j, j+1] = P[:, j+1, j] = P[:, 0, 6]; up += 1
            if (k-k0) % 5 == 4:
                for c in range(up):
                    ph = T+ex[..., 0]-xh[:, [0, 6]]; bh = B[:, c]+eB[:, c]-xh[:, 12+2*c:14+2*c]; d = ph-bh; r = np.maximum(np.hypot(*d.T), .5); u = d/r[:, None]; tr = np.hypot(*(T-B[:, c]).T); H = np.zeros((n, m)); H[:, [0, 6]] = u; H[:, [12+2*c, 13+2*c]] = -u
                    P, xh = upd(P, xh, H, r-tr-.3*rs.standard_normal(n), .09+.05, ((tr <= reach) & (tr > 12)).astype(float))
            if (k-k0) % 10 == 9: E.append(np.hypot(*(ex[..., 0]-xh[:, [0, 6]]).T)); b.append(np.sqrt(5.991*np.maximum(P[:, 0, 0], P[:, 6, 6])))
    return N, lw, reach, np.array(E), np.array(b)
def score(r, b, c, lim):
    t = np.arange(len(r))+1; hit = c*b >= lim; k = np.where(hit.any(0), hit.argmax(0)-1, len(r)-1); ok = r[np.maximum(k, 0), range(r.shape[1])] <= lim; return np.where(k >= 0, t[np.maximum(k, 0)]*V, 0.)*ok, 1-ok
if __name__ == '__main__':
    jobs = [(N, l, re) for N, re in ((0, 100), (4, 100), (8, 100), (8, 50)) for l in LAW]
    with ProcessPoolExecutor(4) as p: res = list(p.map(run, jobs))
    CG = np.arange(.4, 6.01, .1)
    for lim in (10, 25):
        print(f'+-{lim} m | beacons, reach, law | mean safe distance at equal safety (<= 5 % lost), scale | median distance to the limit [m] (240 s = 1200 m at most)')
        for N, l, re, r, b in res:
            z = next((c for c in CG if score(r, b, c, lim)[1].mean() <= .05), CG[-1]); h = r > lim; print(f'  {N} beacons, {re:3d} m, {l:8s} | {score(r, b, z, lim)[0].mean():6.1f}  {z:.1f} | {V*np.median(np.where(h.any(0), h.argmax(0)+1, len(r))):5.0f}')
