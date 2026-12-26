import sys, numpy as np, pandas as pd
S=sys.argv[1]; R='/home/user/yaw-modulated-gnss-denied-uav/'
a=pd.read_csv(S+'/s7v5b/s7v5b_features.csv'); g7=pd.read_csv(R+'data/s7/s7_segments.csv'); print(list(g7.columns)[:12])
day=(g7.source+'|'+g7.day.astype(str)).set_axis(g7.seed)
rng=np.random.default_rng(3)
for w in (20,50):
    X={}
    for f in ('e2cm5','e0cm5','iaer1005','vb5','e0p_def'):
        g=a[a.flyer==f].sort_values('seed'); X[f]=(g[[f'ds{w}_{j+1}' for j in range(40)]].to_numpy(float),g[[f'dg{w}_{j+1}' for j in range(40)]].to_numpy(float)!=0); sd=g.seed.to_numpy()
    dd=day.loc[sd].to_numpy(); u=np.unique(dd); idx=[np.flatnonzero(dd==k) for k in u]
    ds,lo=X['e2cm5']; ok=np.flatnonzero(lo.mean(0)<=.05); j=ok[np.argmax(np.where(lo,0,ds).mean(0)[ok])]
    def rate(r):
        D0=ds[r,j].mean(); e=lo[r,j].mean(); o={}
        for f in X:
            m=X[f][0][r].mean(0); k=np.argsort(m); o[f]=np.interp(D0,m[k],X[f][1][r].mean(0)[k])
        return e,o
    e,o=rate(np.arange(len(sd))); B=[rate(np.concatenate([idx[i] for i in rng.integers(0,len(u),len(u))])) for _ in range(1000)]
    print('W',w,'e2 lost %.1f %%'%(100*e),{f:'%.1f %% [%.1f, %.1f], times e2 %.1f [%.1f, %.1f]'%(100*o[f],*np.percentile([100*b[1][f] for b in B],[5,95]),o[f]/e,*np.percentile([b[1][f]/b[0] for b in B],[5,95])) for f in o if f!='e2cm5'})
