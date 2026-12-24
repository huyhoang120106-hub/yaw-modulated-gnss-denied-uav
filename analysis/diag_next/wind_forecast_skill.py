# Exploratory, no flight: how well can the wind of the next h seconds be forecast from its own past? Training: S7 calibration wind (600 segments, days shared with the dev set removed);
# test: the 139 dev segments. The past is the TRUE wind (optimistic: a drone knows it with noise). Usage: wind_forecast_skill.py <scratch> <repo root>
import sys, numpy as np, pandas as pd, scipy.io as io
from sklearn.linear_model import RidgeCV
from sklearn.ensemble import HistGradientBoostingRegressor as GB
S, root = sys.argv[1:3]; H = [1, 2, 5, 10, 20, 30, 60]; PAST = 300
d3 = pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); d7 = pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed')
e = pd.read_csv(S+'/gh_fc/results/env/fc_features.csv'); e = e[e.flyer == 'e2cm5'].drop_duplicates('seed').set_index('seed'); e = e[np.isfinite(e.law_sig)]
one = lambda x: x[:2].astype(float).reshape(2, -1, 20).mean(2)/100                                     # 1 s means, N E
W3 = io.loadmat(root+'/data/s3_wind.mat', squeeze_me=True)['segs_cms']; te = [(s, one(W3[int(d3.row[s])-1])) for s in e.index]
W7 = {c: io.loadmat(f'{root}/data/s7/s7_wind_{c}.mat', squeeze_me=True)['segs_cms'] for c in ('light', 'moderate', 'strong')}
src = lambda r: (r.source.split('_')[0], str(r.day)); bad = {src(d3.loc[s]) for s in e.index}; k7 = d7.groupby('class').cumcount()
tr = [(s, one(W7[d7['class'][s]][k7[s]])) for s in d7.index if src(d7.loc[s]) not in bad]
print('training segments', len(tr), 'test segments', len(te))
def kf(z, sg, T, q):            # E2's law: mean = random walk, gust = first order; returns the last mean and gust
    a = np.exp(-1/max(T, .05)); x = np.array([z[:30].mean(), 0.]); P = np.diag([1., sg**2]); Q = np.diag([q**2, sg**2*(1-a*a)]); F = np.diag([1, a]); h = np.ones(2)
    for v in z: x = F@x; P = F@P@F+Q; s = h@P@h+.05**2; K = P@h/s; x = x+K*(v-h@x); P = P-np.outer(K, h@P)
    return x, a
def rows(L, law=False, step=100):
    X, Y, G, B = [], [], [], []
    for s, w in L:
        for t in range(PAST, w.shape[1]-max(H), step):
            for ax in (0, 1):
                p = w[ax, t-PAST:t]; o = w[1-ax, t-PAST:t]; l = p[-1]; f = p[-60:][::-1]-l; bl = [p[-m:].mean()-l for m in (5, 10, 20, 30, 60, 120, 300)]; sd = [p[-m:].std() for m in (10, 30, 60, 300)]
                X.append(np.r_[f[1:], bl, sd, o[-1]-o[-10:].mean(), o[-1]-o[-60:].mean(), abs(l), np.hypot(p.mean(), o.mean())]); Y.append([w[ax, t:t+h].mean()-l for h in H]); G.append(s)
                if law:
                    x, a = kf(p, *e.loc[s, ['law_sig', 'law_T', 'law_q']]); B.append([x[0]+x[1]*np.mean(a**np.arange(1, h+1))-l for h in H])
    return np.array(X), np.array(Y), np.array(G), np.array(B)
X, Y, _, _ = rows(tr); Xt, Yt, G, B = rows(te, True); nl = 59+7; print('rows', len(X), len(Xt)); c = d3['class'].reindex(G).to_numpy(); mu, sd = X.mean(0), X.std(0)
rms = lambda x: np.sqrt((x**2).mean())
print('rms error of the forecast mean wind over the next h seconds [m/s] and the position error it makes [m]')
print('h [s] | hold last | E2 law | linear, trained | boosted trees, trained | trees / law | error in position after h, law | trees | same, strong wind only: law trees')
for j, h in enumerate(H):
    r = RidgeCV(np.logspace(-1, 5, 13)).fit((X[:, :nl]-mu[:nl])/sd[:nl], Y[:, j]).predict((Xt[:, :nl]-mu[:nl])/sd[:nl]); b = GB(max_iter=300, learning_rate=.04, max_leaf_nodes=15, min_samples_leaf=60, l2_regularization=5, random_state=0).fit(X, Y[:, j]).predict(Xt)
    y = Yt[:, j]; E = [y, y-B[:, j], y-r, y-b]; v = [rms(x) for x in E]; m = c == 'strong'
    print(f'{h:3d} | '+' | '.join('%.2f' % x for x in v)+f' | {v[3]/v[1]:.2f} | {h*v[1]:.1f} | {h*v[3]:.1f} | {h*rms(E[1][m]):.1f} {h*rms(E[3][m]):.1f}')
