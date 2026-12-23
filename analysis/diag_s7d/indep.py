# independent recomputation (no import from the repo): scale by hand, day bootstrap, by wind class
import sys, numpy as np, pandas as pd
S,root=sys.argv[1:3]
g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); x=pd.read_csv(S+'/s7v5c/s7v5c_features.csv').set_index(['flyer','seed'])
day=(g.source.astype(str)+'_'+g.day.astype(str)).to_numpy(); cls=g['class'].to_numpy(); print('days',len(set(day)),pd.Series(cls).value_counts().to_dict())
print([c for c in x.columns if c.lower().startswith('l')][:12])
C=np.round(np.arange(1,41)*0.1,1)
def flyer(f,W,a=17):
    t=x.loc[f].reindex(g.index); ds=t[[f'ds{W}_{i}' for i in range(1,41)]].to_numpy(float); dg=t[[f'dg{W}_{i}' for i in range(1,41)]].to_numpy(float)
    lost=np.where(np.isnan(ds),1.0,dg); n=lost.sum(0); k=next(i for i in range(40) if (n[i:]<=a).all())
    return C[k],np.where(lost[:,k]>0,0,np.nan_to_num(ds[:,k])),lost[:,k],t
rng=np.random.default_rng(77); u,inv=np.unique(day,return_inverse=True)
B=[np.bincount(rng.integers(0,len(u),len(u)),minlength=len(u))[inv] for _ in range(4000)]
def ci(o,s,m): 
    v=[(b*m*o).sum()/(b*m*s).sum() for b in B if (b*m).sum()>0]; return np.percentile(v,[5,95])
for W in (20,50):
    c0,o,lo,to=flyer('e2cm5',W)
    print(f'W{W} e2cm5 c {c0} S {o.mean():.2f} lost',{k:int(lo[cls==k].sum()) for k in ('light','moderate','strong')},'S by class',{k:round(o[cls==k].mean(),1) for k in ('light','moderate','strong')})
    for f in ('e0cm5_pool','iaer1005','iaer1005_q10','vb5','vb5_q05','e0p_def_cm'):
        c,s,l,t=flyer(f,W); r=[f'all {o.mean()/s.mean():.3f} [%.3f, %.3f]'%tuple(ci(o,s,np.ones(600)))]
        for k in ('light','moderate','strong'):
            m=(cls==k)*1.; r.append(f'{k} {o[cls==k].mean()/s[cls==k].mean():.3f} [%.3f, %.3f] lost {int(l[cls==k].sum())} S {s[cls==k].mean():.0f}'%tuple(ci(o,s,m)))
        print(f'  {f} c {c}: '+' | '.join(r))
LC=[c for c in x.columns if c in ('L20','Lstar20','Ls20','Lstar_20')]
if LC:
    for k in ('light','moderate','strong'): print('median L*20',k,{f:round(np.nanmedian(x.loc[f].reindex(g.index)[LC[0]].to_numpy(float)[cls==k])) for f in ('e2cm5','e0cm5_pool','iaer1005_q10','vb5_q05','e0p_def_cm')},'p5',{f:round(np.nanpercentile(x.loc[f].reindex(g.index)[LC[0]].to_numpy(float)[cls==k],5)) for f in ('e2cm5','e0cm5_pool','e0p_def_cm')})
