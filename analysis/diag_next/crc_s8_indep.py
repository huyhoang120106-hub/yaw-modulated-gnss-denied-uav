# independent: loss from the true distance L*, scales typed by hand, own bootstrap; E2 from the published per-flight table
import sys,numpy as np,pandas as pd
S,R=sys.argv[1:3]; seg=pd.read_csv(R+'/data/s8/s8_segments.csv').set_index('seed'); A=pd.read_csv(S+'/gh_crcs8/results/env/s8_features.csv'); P=pd.read_csv(R+'/analysis/staged/env/S8_flights.csv'); F=pd.read_csv(S+'/gh_crcs8/results/env/s8_flights.csv')
rng=np.random.default_rng(11); u,inv=np.unique((seg.source+seg.day.astype(str)).to_numpy(),return_inverse=True); cl=seg['class'].to_numpy()
print('commit',F.commit.unique(),'rows',len(F),'seeds',F.seed.nunique())
for W,c in ((20,{'crc5n':12,'crc5x_pool':12}),(50,{'crc5n':14,'crc5x_pool':14})):
    v={}
    for n in ('e2cm5','e0cm5_pool'):
        g=P[P.flyer==n].set_index('seed').reindex(seg.index); v[n]=np.where(g[f'lost{W}']==0,g[f'stop{W}'].fillna(0),0.); print('W',W,n,'lost',int((g[f'lost{W}']!=0).sum()),'mean S %.2f'%v[n].mean())
    for n,j in c.items():
        g=A[A.flyer==n].set_index('seed').reindex(seg.index); L=g[f'L{W}'].where(g[f'cen{W}']!=1,np.inf); ds=g[f'ds{W}_{j}']; ok=(ds<L).to_numpy(); v[n]=np.where(ok,ds.fillna(0),0.); print('W',W,n,'lost',int((~ok).sum()),'mean S %.2f'%v[n].mean())
    ix=rng.integers(0,len(u),(4000,len(u)))
    def r(a,b,k=slice(None)):
        x,y=(np.bincount(inv[k],z[k],len(u)) for z in (a,b)); q=x[ix].sum(1)/y[ix].sum(1); return '%.3f [%.3f, %.3f]'%(x.sum()/y.sum(),*np.percentile(q,[5,95]))
    for n in c: print('   e2/%s %s | '%(n,r(v['e2cm5'],v[n]))+' '.join('%s %s'%(k,r(v['e2cm5'],v[n],cl==k)) for k in ('light','moderate','strong')))
    print('   crc5x_pool/e0cm5_pool',r(v['crc5x_pool'],v['e0cm5_pool']))
for n,g in A.groupby('flyer'): print(n,'kd<=0:',int(((g.kd1<=0)|(g.kd2<=0)).sum()),'| non-entry',F[(F.flyer==n)&(F.entered!=1)][['seed','nonentry_class','last_event']].values.tolist()[:8])
