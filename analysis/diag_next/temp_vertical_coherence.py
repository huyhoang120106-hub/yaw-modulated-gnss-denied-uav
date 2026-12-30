# Share of the horizontal wind's variance that temperature and vertical wind can explain (multiple coherence, bias removed), per period band, 1 h blocks, along and across the hour's mean wind
import sys, glob, numpy as np
S, pat = sys.argv[1:3]; bands = [(8, 20), (20, 50), (50, 100), (100, 300)]; rows = []
for f in sorted(glob.glob(f'{S}/tw/out/{pat}*.npz')):
    z = np.load(f); x, fs = z['x'].astype(float), float(z['fs']); n = int(3600*fs); w = int(600*fs)
    for a in range(0, x.shape[1]-n+1, n):
        y = x[:, a:a+n]; bad = np.isnan(y[0])
        if bad.mean() > .01: continue
        k = np.arange(n); y = np.array([np.interp(k, k[~bad], q[~bad]) for q in y]); m = y[:2].mean(1); U = np.hypot(*m)
        if U < .5: continue
        c, s = m/U; al, cr = c*y[0]+s*y[1], -s*y[0]+c*y[1]; Z = np.array([al, cr, y[3], y[2]]); h = np.hanning(w); G = []
        for b in range(0, n-w+1, w//2):
            q = Z[:, b:b+w]; tt = np.arange(w)-w/2; q = q-q.mean(1, keepdims=True); q = q-(q@tt/(tt@tt))[:, None]*tt; G.append(np.fft.rfft(q*h, axis=1))
        G = np.array(G); fr = np.fft.rfftfreq(w, 1/fs); o = [U, al.std(), np.corrcoef(al, y[3])[0, 1], np.corrcoef(al, y[2])[0, 1]]
        for p, P in bands:
            i = (fr >= 1/P) & (fr <= 1/p); F = G[:, :, i].transpose(1, 0, 2).reshape(4, -1); C = F@F.conj().T; K = F.shape[1]*.6
            for t in (0, 1):
                for pr in ([2], [3], [2, 3]):
                    g = C[t, pr]; r = np.real(g@np.linalg.solve(C[np.ix_(pr, pr)], g.conj()))/C[t, t].real; o.append(1-(1-r)/(1-len(pr)/K))
        rows.append(o)
R = np.array(rows); print(pat, len(R), 'hours, mean wind quartiles', np.round(np.percentile(R[:, 0], [25, 50, 75]), 1), '| corr(along, T) quartiles', np.round(np.percentile(R[:, 2], [10, 25, 50, 75, 90]), 2), '| corr(along, up)', np.round(np.percentile(R[:, 3], [10, 25, 50, 75, 90]), 2))
j = 4
for b in bands:
    for t in ('along', 'cross'):
        for p in ('T', 'w', 'T+w'):
            q = R[:, j]; print(f'  period {b[0]:3d}-{b[1]:3d} s {t} from {p:4s}: explained share median {np.median(q):.2f}, quartiles {np.percentile(q, 25):.2f} {np.percentile(q, 75):.2f}, p90 {np.percentile(q, 90):.2f} | best error ratio at the median {np.sqrt(1-max(0, np.median(q))):.2f}'); j += 1
