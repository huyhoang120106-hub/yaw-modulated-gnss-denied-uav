# dev half only, exploratory (2026-12-30): how far off is "keep the last GNSS velocity", the rule GateIO falls back to, on the outages where E2 was scored?
import sys,numpy as np,pandas as pd,scipy.io as sio
S=sys.argv[1]
T=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); E=T[T.flyer=='e2cm5']
rows=[]
for l in sorted(E.log_id.unique()):
    m=sio.loadmat(S+'/rfdev/all/'+l+'.mat')
    if not rows: print({k:getattr(v,'shape',None) for k,v in m.items() if k[0]!='_'})
    tl=m['t_last'].ravel(); cut=np.sort(m['cut'].ravel()); v=m['zv'][:2]; p=m['zg'][:2]
    for r,cc in zip(E[E.log_id==l].sort_values('cut').itertuples(),cut):
        j=int(np.where(tl<=cc)[0][-1]); v0=np.nanmean(v[:,max(0,j-4):j+1],axis=1); o=dict(log_id=l,cut=r.cut,cc=cc)
        for h in (10,20,40,60):
            i=int(np.argmin(np.abs(tl-(tl[j]+h)))); o[f'h{h}']=np.hypot(*(p[:,j]+v0*(tl[i]-tl[j])-p[:,i])) if abs(tl[i]-tl[j]-h)<.6 else np.nan
        rows.append(o)
d=pd.DataFrame(rows); print('cut mismatch max',(d.cut-d.cc).abs().max())
W=T.pivot_table(index=['log_id','cut'],columns='flyer',values=['e20','e40','e60']); W.columns=[f'{b}_{a}' for a,b in W.columns]
f=pd.read_csv(S+'/gap/feat.csv')[['log_id','cut','yaw_dev','dv','vm']]
d=d.merge(E[['log_id','cut','vehicle','mag_sd']],on=['log_id','cut']).merge(f,on=['log_id','cut']).merge(W.reset_index(),on=['log_id','cut'])
bad=T[T.mag_sd<=20].assign(b=lambda x:~(x.pre95<=3)).groupby(['log_id','cut']).b.any(); d=d[d.mag_sd<=20]; d=d[~bad.reindex(pd.MultiIndex.from_frame(d[['log_id','cut']])).to_numpy()]
c=lambda x:np.log(x.fillna(500).clip(2,500)); rng=np.random.default_rng(5)
def ratio(q,a,b):
    z=(c(q[a])-c(q[b])).groupby(q.vehicle).mean().to_numpy(); B=np.exp(z[rng.integers(0,len(z),(2000,len(z)))].mean(1)); return '%.2f [%.2f, %.2f]'%(np.exp(z.mean()),*np.quantile(B,[.05,.95]))
steady=(d.yaw_dev<15)&(d.dv<1.5); hover=d.vm<1
for n,q in (('all',d),('steady',d[steady]),('steady, moving > 1 m/s',d[steady&~hover]),('steady, hover',d[steady&hover]),('turning or changing speed',d[~steady])):
    print(f'{n}: {len(q)} outages, {q.vehicle.nunique()} vehicles')
    for h in (20,40,60): print(f'   {h} s: median hold {q[f"h{h}"].median():.1f} m, E2 {q[f"e2cm5_e{h}"].median():.1f} m | hold / E2 {ratio(q,f"h{h}",f"e2cm5_e{h}")} | hold / best PX4 {ratio(q,f"h{h}",f"e0p_def_hd_e{h}")}')
