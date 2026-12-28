# Exploratory, development half only (never the test half). Run from the repo root: python3 -I analysis/diag_rf/why_learning_split.py
import sys,numpy as np,pandas as pd
d=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); K=['vehicle','log_id','cut']      # DEV half only
d=d[d.mag_sd<=20]; bad=d.assign(b=~(d.pre95<=3)).groupby(K).b.any(); d=d.set_index(K); d=d[~bad.reindex(d.index).to_numpy()].reset_index()
P=lambda c:d.pivot(index=K,columns='flyer',values=c)
e=P('e40').clip(2,500).fillna(500); x=d[d.flyer=='e2cm5'].set_index(K).reindex(e.index); veh=e.index.get_level_values(0)
print(len(e),veh.nunique()); print(x[['law_sig','law_T','law_q','v_std','t_pre','k5x','sigx','sigy']].describe(percentiles=[.1,.25,.5,.75,.9]).round(3).to_string())
n=P('nees40'); l=P('logdet40'); ls=-.5*(n+l)
rng=np.random.default_rng(3)
def boot(v,g):
    u,i=np.unique(g,return_inverse=True); s=np.bincount(i,v)/np.bincount(i); b=[s[rng.integers(0,len(u),len(u))].mean() for _ in range(2000)]; return s.mean(),*np.percentile(b,[5,95]),len(u)
def show(name,m):
    m=np.asarray(m); g=veh[m].to_numpy()
    out=[]
    for c in ('e0cm5_pool','e0cm5_dev'):
        a=boot(np.log(e[c]/e['e2cm5'])[m].to_numpy(),g); out.append(f'{c[6:]:4s} error/E2 {np.exp(a[0]):.2f} [{np.exp(a[1]):.2f},{np.exp(a[2]):.2f}]')
    q=np.nan_to_num((ls['e2cm5']-ls['e0cm5_dev'])[m].clip(-20,20).to_numpy(),nan=-20); b=boot(q,g); r=boot(np.log(e['iaer1005']/e['e2cm5'])[m].to_numpy(),g)
    cov=boot((n['e2cm5'][m]<=5.991).to_numpy(float),g)[0]
    print(f'{name:34s} n {m.sum():3d} veh {a[3]:3d} | '+' | '.join(out)+f' | score E2-dev {b[0]:+.2f} [{b[1]:+.2f},{b[2]:+.2f}] | IAE/E2 {np.exp(r[0]):.2f} | inside {100*cov:.0f} | median e40 {np.median(e["e2cm5"][m]):.0f}')
show('all',np.ones(len(e),bool))
for c in ('law_sig','law_T','law_q','v_std','t_pre'):
    q=x[c].quantile([1/3,2/3]).to_numpy(); v=x[c].to_numpy()
    for i,(a,b) in enumerate(((-9,q[0]),(q[0],q[1]),(q[1],1e9))): show(f'{c} {"low mid high".split()[i]} ({max(a,0):.2f}-{min(b,np.nanmax(v)):.2f})',(v>a)&(v<=b))
print('learned sigma spread: sd of log',np.log(x.law_sig.clip(.05)).std().round(2),'within vehicle',np.log(x.law_sig.clip(.05)).groupby(veh).std().mean().round(2))
