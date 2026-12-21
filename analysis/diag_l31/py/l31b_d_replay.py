# L31b diagnosis (analysis/staged/env/L31b_diag.md) part (d): summary of the filter-setting variants replayed by diag_l31b_replay.m (true error of each variant on the same sensor stream).
# env: L31B_REP (csv). Per variant: median over flights of the true error at 10 / 20 / 30 s, of the exit distance L20 (first 1 Hz sample with error > 10 m), and the number of flights with L20 < 75 m.
import os
import numpy as np, pandas as pd
r = pd.read_csv(os.environ['L31B_REP'], header=None, names=['f', 'v', 't', 'en', 'ee', 'd', 'r95'])
rows = []
for (f, v), g in r.groupby(['f', 'v']):
    g = g[g.t > 0].sort_values('t'); e = np.hypot(g.en, g.ee).values; t = g.t.values
    ex = np.where(e > 10)[0]
    at = lambda T: e[int(np.argmin(abs(t - T)))]
    m = (t >= 5) & (t <= 40)
    rows.append(dict(f=f, v=v, rms=float(np.sqrt((e[m] ** 2).mean())), e10=at(10), e20=at(20), e30=at(30), L20=g.d.values[ex[0]] if len(ex) else g.d.values[-1], cens=int(len(ex) == 0), r95_20=g.r95.values[int(np.argmin(abs(t - 20)))]))
R = pd.DataFrame(rows)
order = ['base', 'sig05', 'sig2', 'sig3', 'q01', 'q10', 'qv05', 'qv2', 'qv4', 'tau05', 'tau2', 'accnd2', 'racc4', 'racc025', 'gyro05']
print('flights', R.f.nunique())
S = R.groupby('v').agg(n=('f', 'count'), rms=('rms', 'median'), e10=('e10', 'median'), e20=('e20', 'median'), e30=('e30', 'median'), L20_med=('L20', 'median'), L20_min=('L20', 'min'), n_lt75=('L20', lambda x: int((x < 75).sum())), r95_20=('r95_20', 'median')).reindex(order)
print(S.round(1))
b = R[R.v == 'base'].set_index('f').L20
print('RMS error 5-40 s relative to base (median ratio), flights with lower RMS than base by > 10 % / higher by > 10 %; L20 likewise:')
for v in order[1:]:
    x = R[R.v == v].set_index('f').L20 / b
    rb = R[R.v == 'base'].set_index('f').rms; y = R[R.v == v].set_index('f').rms / rb
    print(f'  {v:7s} RMS ratio {y.median():.2f} (lower {int((y < 0.9).sum())}, higher {int((y > 1.1).sum())}) | L20 ratio {x.median():.2f} (longer {int((x > 1.1).sum())}, shorter {int((x < 0.9).sum())})')
