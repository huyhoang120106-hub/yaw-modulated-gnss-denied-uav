# Does ONE formula, fed only with the three numbers E2 identifies in flight, predict how far the drone really gets before its error reaches 10 / 25 m, over winds, sites, speeds and widths? S7 (600) and spd (139 x 4 speeds). S8 is not read.
import sys, numpy as np, pandas as pd
S = sys.argv[1]; QA, SL, SA, dt = .0095, .40, .1, .05
def growth(L, T=400):          # covariance of the one-axis filter: GNSS on for 80 s, then off -> horizontal rms error every 0.25 s
    n = len(L); sg, Tg, q = L.T; sg = np.maximum(sg, .05); ag = np.exp(-dt/np.maximum(Tg, .05)); F = np.repeat(np.eye(6)[None], n, 0); F[:, 0, 1] = F[:, 1, 2] = F[:, 1, 3] = dt; F[:, 5, 5] = ag
    Q = np.zeros((n, 6, 6)); Q[:, 2, 2] = QA**2*dt; Q[:, 1, 1] = .0005**2*dt; Q[:, 3, 3] = 1e-8*dt; Q[:, 4, 4] = np.maximum(q, 1e-3)**2*dt; Q[:, 5, 5] = sg**2*(1-ag**2)
    P = np.zeros((n, 6, 6)); P[:, range(6), range(6)] = np.c_[np.ones(n), np.ones(n)*.25, np.ones(n)*.01, np.ones(n)*.04, np.ones(n)*400, sg**2]; out = []
    def upd(P, H, r): PH = P@H; return P-PH[:, :, None]*PH[:, None, :]/(PH@H+r)[:, None, None]
    Ha = np.array([0, SL, 0, 1., SL, SL]); I = np.eye(6); k0 = int(80/dt)
    for k in range(k0+int(T/dt)):
        P = F@P@F.transpose(0, 2, 1)+Q; P = upd(P, Ha, SA**2)
        if k < k0 and k % 4 == 0: P = upd(upd(P, I[0], .25), I[1], .0025)
        if k >= k0 and (k-k0) % 5 == 4: out.append(np.sqrt(2*P[:, 0, 0]))
    return np.array(out)
def show(name, d, v):
    G = growth(d[['law_sig', 'law_T', 'law_q']].to_numpy()); t = (np.arange(len(G))+1)*.25; r = []
    for W, e in ((20, 10.), (50, 25.)):
        h = G > e; ts = np.where(h.any(0), t[h.argmax(0)], np.nan); p = ts*v; a = d[f'L{W}'].to_numpy(); ok = np.isfinite(p) & np.isfinite(a) & (a > 0); q = pd.qcut(p[ok], 6, labels=False, duplicates='drop')
        r.append(pd.DataFrame(dict(set=name, W=W, p=p[ok], a=a[ok], q=q))); cs = pd.Series(p[ok]).corr(pd.Series(a[ok]), method='spearman')
        print(f'{name:14s} +-{W//2:2d} m: formula median {np.median(p[ok]):5.0f} m, flown {np.median(a[ok]):5.0f} m | per flight rank correlation {cs:.2f} | six groups, formula -> flown median: ' + ', '.join(f'{x.p.median():.0f}->{x.a.median():.0f}' for _, x in r[-1].groupby('q')))
    return r
R = []; f = pd.read_csv(S+'/s7v5d/s7v5d_features.csv'); R += show('S7 5 m/s', f[f.flyer == 'e2cm5'], 5.); g = pd.read_csv(S+'/spd/run/results/env/spd_features.csv')
for v in (5, 8, 11, 14): R += show(f'dev {v} m/s', g[g.flyer == f'e2cm5_v{v:02d}'], float(v))
A = pd.concat(R); m = A.groupby(['set', 'W', 'q'])[['p', 'a']].median(); b = np.polyfit(np.log(m.p), np.log(m.a), 1); res = np.log(m.a)-np.polyval(b, np.log(m.p)); print(f'all {len(m)} groups on one line: flown = {np.exp(b[1]):.2f} x formula^{b[0]:.2f}, scatter {100*(np.exp(res.std())-1):.0f} %, range {m.a.min():.0f}-{m.a.max():.0f} m; ratio flown/formula p10-p90 {np.percentile(m.a/m.p, 10):.2f}-{np.percentile(m.a/m.p, 90):.2f}')
