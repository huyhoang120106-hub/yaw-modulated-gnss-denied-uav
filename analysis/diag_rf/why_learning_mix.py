# exploratory, DEV half only: two filters side by side (E2 = learned law, and its twin with a constant law); at the cut take E2 only if the learned sigma is at least s0, else the twin
import numpy as np,pandas as pd
d=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); K=['vehicle','log_id','cut']
d=d[d.mag_sd<=20]; bad=d.assign(b=~(d.pre95<=3)).groupby(K).b.any(); d=d.set_index(K); d=d[~bad.reindex(d.index).to_numpy()].reset_index()
F={f:g.sort_values(K).reset_index(drop=True) for f,g in d.groupby('flyer')}; veh=F['e2cm5'].vehicle.to_numpy(); u,vi=np.unique(veh,return_inverse=True); n=len(veh)
G={f:{W:(np.array([list(map(int,x.split())) for x in g[f'g{W}']],float)*.2,g[f'tout{W}'].to_numpy()) for W in (20,50)} for f,g in F.items()}
sg=F['e2cm5'].law_sig.to_numpy()
def mix(a,b,m): return {'e':np.where(m,F[a].e40,F[b].e40),'n':np.where(m,F[a].nees40,F[b].nees40),'l':np.where(m,F[a].logdet40,F[b].logdet40),'g':{W:(np.where(m[:,None],G[a][W][0],G[b][W][0]),np.where(m,G[a][W][1],G[b][W][1])) for W in (20,50)}}
A=np.ones(n,bool); R={'E2 (learned)':mix('e2cm5','e2cm5',A),'constant, S7':mix('e0cm5_pool','e0cm5_pool',A),'constant, dev':mix('e0cm5_dev','e0cm5_dev',A)}
for s0 in (.6,.75,.9): R[f'E2 if sigma>={s0}, else S7']=mix('e2cm5','e0cm5_pool',sg>=s0)
vm=lambda v:(np.bincount(vi,v)/np.bincount(vi))
def cal(g,idx,a):
    s,t=g; l=(t[idx,None]<=s[idx]+1e-9).sum(0); ok=np.where(l<=a)[0]; return ok[0] if ok.size else 99
rng=np.random.default_rng(4); folds=rng.permutation(len(u))%5
base=R['constant, dev']
for k,r in R.items():
    e=np.nan_to_num(np.clip(r['e'],2,500),nan=500); sc=np.nan_to_num(np.clip(-.5*(r['n']+r['l'])+.5*(base['n']+base['l']),-20,20),nan=-20); cov=vm((r['n']<=5.991).astype(float)).mean(); v=vm(sc); b=[v[rng.integers(0,len(u),len(u))].mean() for _ in range(2000)]
    out=[]
    for W,a in ((20,4),(50,3)):
        s=l=0                                            # scale chosen on 4 folds of vehicles, applied to the fifth
        for q in range(5):
            tr=folds[vi]!=q; te=~tr; c=cal(r['g'][W],tr,round(a*.8)); st,t=r['g'][W][0][te,c],r['g'][W][1][te]; lo=t<=st+1e-9; l+=lo.sum(); s+=np.where(lo,0,st).sum()
        out.append(f'+-{W//2}: safe {s/n:5.2f} s lost {100*l/n:.1f} %')
    print(f'{k:28s} geo err {np.exp(vm(np.log(e)).mean()):.1f} m | inside {100*cov:.0f} % | score vs dev law {v.mean():+.2f} [{np.percentile(b,5):+.2f},{np.percentile(b,95):+.2f}] | '+' | '.join(out))
print('share of outages with sigma >= .75:',round((sg>=.75).mean(),2))
