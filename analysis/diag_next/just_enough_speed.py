# Exploratory, dev flights of run spd only (139 segments x 4 speeds), no rule registered. Mission: go D metres after the loss with an error of at most 10 (25) m. Policy: the SLOWEST speed at which the filter's own
# stop distance (scale c) reaches D; if none does, do not enter. The scale is the smallest that keeps the lost share of the flown missions at or below 5 % over all D (in sample, for every filter alike).
import sys, re, numpy as np, pandas as pd
S = sys.argv[1]; g = pd.read_csv(S+'/spd/run/results/env/spd_features.csv'); V = np.array([5, 8, 11, 14]); fl = sorted({re.sub(r'_v\d\d$', '', x) for x in g.flyer if re.search(r'_v\d\d$', x)}); seeds = np.sort(g.seed.unique()); C = np.arange(1, 41)/10
for W, DD in ((20, (100, 150, 200, 250, 300)), (50, (200, 300, 400, 500))):
    print(f'+-{W//2} m, missions of {DD} m'); T = {}
    for f in fl:
        x = [g[g.flyer == f'{f}_v{v:02d}'].set_index('seed').reindex(seeds) for v in V]; T[f] = np.array([q[f'L{W}'].fillna(0) for q in x]), np.array([q[[f'ds{W}_{j}' for j in range(1, 41)]].fillna(0).to_numpy() for q in x])
    def policy(f, j, D): L, d = T[f]; ok = d[:, :, j] >= D; go = ok.any(0); i = ok.argmax(0); return go, go & (L[i, np.arange(len(seeds))] < D), V[i]
    for f in fl:
        for j in range(40):
            r = [policy(f, j, D) for D in DD]; n = sum(a.sum() for a, _, _ in r); l = sum(b.sum() for _, b, _ in r)
            if n and l <= .05*n: break
        done = [(a & ~b).mean() for a, b, _ in r]; print(f'  {f:13s} own choice  c {C[j]:.1f} | entered {100*n/len(DD)/len(seeds):3.0f} % | lost {100*l/n:4.1f} % of entered | completed per D ' + ' '.join('%3.0f' % (100*q) for q in done) + f' | mean {100*np.mean(done):3.0f} % | mean speed {np.concatenate([v[a] for a, _, v in r]).mean():4.1f} m/s')
        for k in (0, 3):
            L, d = T[f]
            for j in range(40):
                e = [d[k, :, j] >= D for D in DD]; n = sum(q.sum() for q in e); l = sum((q & (L[k] < D)).sum() for q, D in zip(e, DD))
                if n and l <= .05*n: break
            print(f'  {"":13s} always {V[k]:2d} m/s c {C[j]:.1f} | entered {100*n/len(DD)/len(seeds):3.0f} % | lost {100*l/max(n, 1):4.1f} % | completed mean {100*np.mean([(q & (L[k] >= D)).mean() for q, D in zip(e, DD)]):3.0f} %')
