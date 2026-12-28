import sys,glob,numpy as np,pandas as pd
S=sys.argv[1]; d=pd.read_csv(S+'/gap/real_clean.csv').merge(pd.read_csv(S+'/gap/feat.csv')[['log_id','cut','yaw_dev','dv','vsd','tiltmax']],on=['log_id','cut']); L=lambda x: np.log(x.clip(2,500).fillna(500)); G=lambda x,v: np.exp(L(x).groupby(v).mean().mean()); rng=np.random.default_rng(4)
def row(n,m):
    z=d[m]; r=(L(z.tilt)-L(z.base)).groupby(z.vehicle).mean(); b=[r.sample(len(r),replace=True,random_state=int(rng.integers(1e9))).mean() for _ in range(800)]; w=(L(z.wind)-L(z.base)).groupby(z.vehicle).mean()
    print(f"{n:44s} n {m.sum():3d} veh {z.vehicle.nunique():3d} | E2 {G(z.base,z.vehicle):5.1f} m | tilt known {G(z.tilt,z.vehicle):5.1f}, ratio {np.exp(r.mean()):.2f} [{np.exp(np.percentile(b,5)):.2f},{np.exp(np.percentile(b,95)):.2f}] | wind known {G(z.wind,z.vehicle):5.1f}, ratio {np.exp(w.mean()):.2f}")
row('all',d.base.notna()|True)
st=(d.yaw_dev<15)&(d.dv<1.5); row('straight and steady (yaw < 15 deg, dv < 1.5)',st); row('yaw < 15 deg, speed changes',(d.yaw_dev<15)&(d.dv>=1.5)); row('yaw > 15 deg, dv < 3',(d.yaw_dev>=15)&(d.dv<3)); row('yaw > 90 deg and dv > 3',(d.yaw_dev>=90)&(d.dv>=3))
q=d.dnx+d.dny; row('vibration, lowest third',q<=q.quantile(1/3)); row('vibration, highest third',q>q.quantile(2/3))
for a,b in ((0,.73),(.73,1.03),(1.03,9)): row(f'learned sigma {a}-{b}',(d.law_sig>a)&(d.law_sig<=b))
s=pd.read_csv(S+'/gap/swap_sim.csv'); print(f"simulation, straight, strong wind: E2 {np.exp(L(s.base).mean()):.1f} | tilt known {np.exp(L(s.tilt).mean()):.1f} | wind known {np.exp(L(s.wind).mean()):.1f}")
z=pd.concat([pd.read_csv(f) for f in glob.glob(S+'/gap/s3/*_a.csv')]).merge(pd.read_csv(S+'/gap/when_real.csv'),on='vehicle').merge(d[['log_id','cut','dv','vsd','yaw_dev','tiltmax']],on=['log_id','cut'])
for y in ('th0','rate40','rest'): print(y,'rank corr with',{c:z[y].corr(z[c],method='spearman').round(2) for c in ('rotlp','rotz','gyvib','dv','vsd','tiltmax','e40')})
