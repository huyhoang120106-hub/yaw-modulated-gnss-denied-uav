import sys,numpy as np,pandas as pd
S=sys.argv[1]; T=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); K=['log_id','cut']; ok=T.assign(b=~(T.pre95<=3)).groupby(K).agg(b=('b','any'),m=('mag_sd','first'),vehicle=('vehicle','first')).reset_index(); ok=ok[(ok.m<=20)&~ok.b]
d=pd.read_csv(S+'/gap/swap_real.csv').merge(ok[K+['vehicle']],on=K); pool=T[T.flyer=='e0cm5_pool'][K+['e40']].rename(columns={'e40':'tabp'}); d=d.merge(pool,on=K); print(len(d),'outages',d.vehicle.nunique(),'vehicles')
L=lambda x: np.log(x.clip(2,500).fillna(500))
for a,b in (('base','tab'),('base_e0cm5_pool','tabp')): z=d.dropna(subset=['base_e0cm5_pool']) if a!='base' else d; r=np.exp(L(z[a])-L(z[b])); print('port against the table:',a,'median ratio',r.median().round(3),'10-90 %',r.quantile([.1,.9]).round(2).tolist(),'corr',np.corrcoef(L(z[a]),L(z[b]))[0,1].round(3))
gm=lambda x: np.exp(L(x).groupby(d.vehicle).mean().mean()); rng=np.random.default_rng(1); u=d.vehicle.unique(); s=pd.read_csv(S+'/gap/swap_sim.csv'); gs=lambda x: np.exp(L(x).mean())
print(f"{'case':10s} real: geo m, median m, ratio to base [90 %] | sim (40, strong wind): geo m, ratio")
for c in ['base','heading','tilt','attitude','bias','gyro','att_bias','wind','wind_head','nodrag','R0','R10','R01']:
    if c not in d: continue
    r=(L(d[c])-L(d.base)).groupby(d.vehicle).mean(); b=[r.sample(len(r),replace=True,random_state=int(rng.integers(1e9))).mean() for _ in range(1000)]
    print(f"{c:10s} {gm(d[c]):5.1f} {d[c].median():5.1f}  {np.exp(r.mean()):.2f} [{np.exp(np.percentile(b,5)):.2f}, {np.exp(np.percentile(b,95)):.2f}]"+(f" | {gs(s[c]):5.1f}  {gs(s[c])/gs(s.base):.2f}" if c in s else ''))
print('observed wind moved, median m: real',d.w_move.median().round(1),'sim',s.w_move.median().round(1),'| error at the cut m',d.e_cut.median().round(2),s.e_cut.median().round(2),'| velocity error at the cut m/s',d.v_cut.median().round(3),s.v_cut.median().round(3),'| vibration var x,y real',d.dnx.median().round(2),d.dny.median().round(2),'sim',s.dnx.median().round(2),s.dny.median().round(2))
d['q']=pd.qcut(d.w_move,3,labels=['small','mid','large']); print(d.groupby('q')[['w_move','base','wind','attitude','heading']].median().round(1).to_string()); print('rank corr base with w_move',d.base.corr(d.w_move,method='spearman').round(2),'dnx',d.base.corr(d.dnx+d.dny,method='spearman').round(2),'v_cut',d.base.corr(d.v_cut,method='spearman').round(2))
d.to_csv(S+'/gap/real_clean.csv',index=False)
