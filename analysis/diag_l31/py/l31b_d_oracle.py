# L31b diagnosis part (d): ceilings from the oracle replays of diag_l31b_replay.m (variants oatt, owind, ovel, oall; base for the reference). env: L31B_REP (concatenated csv).
# The oracles replace the state at the outage start by the truth of the flight record (a hypothetical bound, NOT an estimator). Prints per variant the median RMS ratio to base (error 5-40 s),
# the median L20 ratio and the number of flights with L20 < 75 m, and for the 4 tail flights (base L20 < 75 m) their RMS and L20.
import os
import numpy as np, pandas as pd
r = pd.read_csv(os.environ['L31B_REP'], header=None, names=['f', 'v', 't', 'en', 'ee', 'd', 'r95'])
rows = []
for (f, v), h in r.groupby(['f', 'v']):
    h = h[h.t > 0].sort_values('t'); e = np.hypot(h.en, h.ee).values; t = h.t.values
    m = (t >= 5) & (t <= 40); ex = np.where(e > 10)[0]
    rows.append(dict(f=f, v=v, rms=float(np.sqrt((e[m] ** 2).mean())), L20=float(h.d.values[ex[0]]) if len(ex) else float(h.d.values[-1]), cens=int(len(ex) == 0)))
X = pd.DataFrame(rows); P = X.pivot(index='f', columns='v', values='rms'); L = X.pivot(index='f', columns='v', values='L20')
P = P.dropna(); L = L.loc[P.index]
print('flights', len(P)); print(P.round(1).to_string())
for v in [c for c in P.columns if c != 'base']:
    print(f'{v:6s} RMS ratio median {(P[v] / P.base).median():.2f} (lower>10%: {int(((P[v] / P.base) < 0.9).sum())}, higher>10%: {int(((P[v] / P.base) > 1.1).sum())}) | L20 ratio median {(L[v] / L.base).median():.2f} | L20<75: base {int((L.base < 75).sum())} -> {int((L[v] < 75).sum())}')
tl = P.index[L.base < 75]
print('tail flights (base L20 < 75):'); print(pd.concat([P.loc[tl].add_prefix('rms_'), L.loc[tl].add_prefix('L20_')], axis=1).round(0).to_string())
