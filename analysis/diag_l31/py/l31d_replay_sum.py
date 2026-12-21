# L31d part 3: summary of diag_l31d_replay.m CSVs (open-loop replay variants) for one flyer: L20 (first 1 Hz sample with true error > 10 m, distance flown along the ORIGINAL truth path),
# the same for W 50 (error > 25 m, censored at the last sample), velocity error at 10 / 20 s, position error at 20 / 45 s. 'base' is taken from the 1 Hz record (= the replay base to 5e-4 m, checked).
# env: L31D_SER (series CSV), L31D_REP (directory of r_l31d_<flyer>_<seed>.csv); argv[1] = flyer.
import os, sys, glob
import numpy as np, pandas as pd
fl = sys.argv[1] if len(sys.argv) > 1 else 'e2cm3'
dfs = [pd.read_csv(f, header=None, names=['f', 'v', 't', 'en', 'ee', 'vn', 've', 'dist', 'r95'], on_bad_lines='skip') for f in sorted(glob.glob(os.path.join(os.environ['L31D_REP'], f'r_l31d_{fl}_*.csv')))]
d = pd.concat(dfs)
for c in ['t', 'en', 'ee', 'vn', 've', 'dist']: d[c] = pd.to_numeric(d[c], errors='coerce')
d = d.dropna(); d['seed'] = d.f.str.extract(r'_(\d+)$')[0].astype(int)
s = pd.read_csv(os.environ['L31D_SER']); s = s[s.flyer == fl]
bb = []
for sd, g in s.groupby('seed'):
    g = g.sort_values('t'); k0 = np.where(g.t.values <= 0)[0][-1]
    dist = np.hypot(g.pt_n.values - g.pt_n.values[k0], g.pt_e.values - g.pt_e.values[k0])
    bb.append(pd.DataFrame(dict(seed=sd, v='base', t=g.t.values, en=g.ep_n.values, ee=g.ep_e.values, vn=g.ev_n.values, ve=g.ev_e.values, dist=dist)))
d = pd.concat([d[d.v != 'base'], pd.concat(bb)[lambda x: (x.t >= 0) & (x.t <= 60)]])
d['ep'] = np.hypot(d.en, d.ee); d['ev'] = np.hypot(d.vn, d.ve)
order = ['base', 'nomeas', 'ins', 'ins_g', 'ins_c', 'ins_cg', 'ins_e', 'ins_eg', 'insm_c10', 'rk2', 'rk4', 'rk8', 'rk16', 'rk32', 'rk100', 'owt']
vs = [v for v in order if v in set(d.v)]
rows = []
for (sd, v), g in d.groupby(['seed', 'v']):
    g = g.sort_values('t'); g = g[(g.t > 0) & (g.t <= 59)]
    if len(g) == 0 or g.t.max() < 50: continue
    ex = g[g.ep > 10]; e5 = g[g.ep > 25]
    r = dict(seed=sd, v=v, L20=ex.dist.iloc[0] if len(ex) else np.nan, L50=e5.dist.iloc[0] if len(e5) else g.dist.iloc[-1], cens50=0 if len(e5) else 1)
    for T in [10, 20, 45]:
        gg = g.iloc[(g.t - T).abs().argmin()]; r[f'ev{T}'] = gg.ev; r[f'ep{T}'] = gg.ep
    rows.append(r)
R = pd.DataFrame(rows)
pd.set_option('display.width', 250)
for c in ['L20', 'L50', 'ev10', 'ev20', 'ep20', 'ep45']:
    P = R.pivot(index='v', columns='seed', values=c).reindex(vs); P['median'] = P.median(axis=1, skipna=True); print(c); print(P.round(2 if c.startswith('ev') else 1).to_string())
print('L50 censored (no exit by 59 s):'); print(R.pivot(index='v', columns='seed', values='cens50').reindex(vs).sum(axis=1).to_string())
