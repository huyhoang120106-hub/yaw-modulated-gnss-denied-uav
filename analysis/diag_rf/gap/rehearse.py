# dev vehicles only, exploratory (2026-12-30): does a drone that has already "rehearsed" outages in the same flight know better when to stop?
# needed scale of an outage = smallest scale of the filter's own bound with which it would have stopped in time. Rehearsal = the outages of the same flight that ended before this cut.
import sys,numpy as np,pandas as pd
R=sys.argv[1]; C=np.round(np.arange(1,101)*.1,1)
rd=lambda n:pd.read_csv(R+f'/analysis/staged/env/{n}',dtype={'vehicle':str})
def clean(d):
    bad=d.assign(b=~(d.pre95<=3)).groupby(['log_id','cut']).b.transform('any'); return d[(d.mag_sd<=20)&~bad]
D=pd.concat([clean(rd('RF_dev_outages.csv.gz')),clean(rd('SS_dev_outages.csv.gz'))],ignore_index=True)
def prep(f,W):
    q=D[D.flyer==f].sort_values(['log_id','cut']).reset_index(drop=True); G=.2*np.array([[float(x) for x in s.split()] for s in q['g'+W]]); t=q['tout'+W].to_numpy(float); ok=G<t[:,None]-1e-9
    j=np.array([-1 if k.all() else np.where(~k)[0][-1] for k in ok]); need=np.where(j<0,.1,np.minimum(C[np.minimum(j+1,99)],10.))
    prev=[[need[a] for a in np.where((q.log_id==q.log_id[i])&(q.cut<=q.cut[i]-60))[0]] for i in range(len(q))]; s=np.array([len(p)>0 for p in prev])
    return q.vehicle.to_numpy()[s],G[s],ok[s],t[s],need[s],np.array([np.mean(np.log(p)) for p,k in zip(prev,s) if k]),np.array([len(p) for p,k in zip(prev,s) if k])
def best(G,ok,z,lim):
    # smallest common factor c so that at most lim are lost; mean safe time
    i=np.arange(len(z))
    for c in np.arange(.2,8,.05):
        j=np.clip(np.ceil(np.round(c*np.exp(z)*10,6)).astype(int)-1,0,99); o=ok[i,j]
        if (~o).mean()<=lim: return np.where(o,np.minimum(G[i,j],60),0).mean()
    return np.nan
w=.75; rng=np.random.default_rng(11)
for W in ('20','50'):
    print(f'== +-{int(W)//2} m, outages with at least one earlier one in the same flight')
    for f,n in (('e2cm5','E2'),('e0cm5_dev','E2, constant law'),('iaer1005','IAE'),('vb5_q05','VB'),('crc5x_pool','Crocoll'),('e0p_def','PX4')):
        v,G,ok,t,need,z,m=prep(f,W); U=np.unique(v); rows={u:np.where(v==u)[0] for u in U}; r=[]
        for _ in range(150):
            i=np.concatenate([rows[u] for u in rng.choice(U,len(U))]); r.append(best(G[i],ok[i],w*z[i],.04)/best(G[i],ok[i],0*z[i],.04))
        a,b=best(G,ok,0*z,.04),best(G,ok,w*z,.04)
        print(f'{n:17s} n {len(v)} of {len(U)} vehicles | at most 4 % lost: one scale {a:.1f} s, rehearsed {b:.1f} s, ratio {b/a:.2f} [{np.nanquantile(r,.05):.2f}, {np.nanquantile(r,.95):.2f}] | rank corr {pd.Series(need).corr(pd.Series(z),method="spearman"):.2f} | time really inside {np.minimum(t,60).mean():.1f} s')
