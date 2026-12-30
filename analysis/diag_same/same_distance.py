# exploratory: the same trade-off read the other way: lost flights at equal flown distance; head room of the stop
import sys, numpy as np, pandas as pd
S=sys.argv[1]
fc=pd.read_csv(S+'/gh_fc/results/env/fc_features.csv'); c0=pd.read_csv(S+'/gh_c0d/results/env/c0d_features.csv')
v5=pd.read_csv(S+'/gh_v5/results/env/v5_features.csv')
dev=pd.concat([fc,c0[c0.flyer.isin(['iaer1005','vb5','e0p_def'])],v5[v5.flyer=='e0cm5']])
s7=pd.read_csv(S+'/s7v5b/s7v5b_features.csv')
def curve(a,f,w):
    g=a[a.flyer==f].sort_values('seed'); n=sum(c.startswith(f'ds{w}_') for c in g.columns)
    ds=g[[f'ds{w}_{j+1}' for j in range(n)]].to_numpy(float); lo=(g[[f'dg{w}_{j+1}' for j in range(n)]].to_numpy(float)!=0)
    return ds,lo,g[f'L{w}'].to_numpy(float),g
for nm,a,fl in (('DEV 139',dev,['e2cm5','e0cm5','e0cm5_pool','iaer1005','iaer1005_pool','iaer1005_q10','vb5_pool','vb5_q05','e0p_def','e0p_def_cm']),('S7 600 (in-sample)',s7,['e2cm5','e0cm5','iaer1005','vb5','e0p_def'])):
    for w in (20,50):
        ds,lo,L,g=curve(a,'e2cm5',w); n=len(ds); ok=np.flatnonzero(lo.mean(0)<=0.05); Sm=np.where(lo,0,ds).mean(0); j=ok[np.argmax(Sm[ok])]; D0=ds[:,j].mean()
        print(f'== {nm} W{w}: e2 commanded mean {D0:.1f} m lost {lo[:,j].sum()} of {n}; mean L* {np.nanmean(L):.0f}, median {np.nanmedian(L):.0f}; used share of L* (median) {np.nanmedian(ds[:,j]/L):.2f}')
        for f in fl:
            d,l,Lf,_=curve(a,f,w); m=d.mean(0); o=np.argsort(m); x=np.interp(D0,m[o],l.mean(0)[o])*n
            fix=[100*np.mean(Lf<D) for D in ((75,100,125,150) if w==20 else (100,150,200,250))]
            print(f'   {f:14s} own stop, same mean distance: lost {x:5.1f} ({100*x/n:4.1f} %)   fixed distance, lost %: '+' '.join(f'{v:5.1f}' for v in fix))
        cls=g['cls'].to_numpy()
        print('   e2 by class: ',{c:(round(np.where(lo,0,ds)[cls==c,j].mean()),round(np.nanmedian(L[cls==c]))) for c in ('light','moderate','strong')})
