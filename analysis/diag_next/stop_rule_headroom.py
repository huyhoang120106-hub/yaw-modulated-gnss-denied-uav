# EXPLORATION on S7 (calibration) flights only. How far could a better stop rule go on the same filter? Rules fitted on 4 of 5 day folds, scored on the fifth, 6 splits.
import pandas as pd,numpy as np,sys
B=sys.argv[1]; W=int(sys.argv[2]); ft=pd.read_csv(B+'/reh/ft.csv'); ws=pd.read_csv(B+'/reh/wstd.csv'); sg=pd.read_csv(B+'/reh/sg.csv')
sc=[c for c in ws.columns if c not in('seed','flyer')][0]; ft=ft.merge(ws[['seed','flyer',sc]],on=['seed','flyer'],how='left')
sg['d']=sg.source.astype(str)+sg.day.astype(str); days=sg.d.unique(); A=17/600
def tab(fl): return sg[['seed','class','d']].merge(ft[ft.flyer==fl],on='seed',how='left')
def kfit(base,L,a):   # largest k with at most floor(a n) lost
    r=np.where(np.isfinite(L)&np.isfinite(base),L/base,0); r=np.sort(r); m=int(np.floor(a*len(r))); return r[m]*0.999999
def sc_(k,base,L): D=k*base; ok=np.isfinite(L)&np.isfinite(base)&(D<L); return np.where(ok,D,0),~ok
def run(fl,mk,reps=6):
    t=tab(fl); L=t['L%d'%W].to_numpy(float); tot=[];lo=[]; cl=[]
    for s in range(reps):
        rg=np.random.default_rng(s); p=rg.permutation(len(days)); f=dict(zip(days[p],np.arange(len(days))%5)); fo=t.d.map(f).to_numpy(); out=np.zeros(len(t)); l=np.zeros(len(t),bool)
        for q in range(5):
            tr=fo!=q; te=~tr; b=mk(t,L,tr); k=kfit(b[tr],L[tr],A); out[te],l[te]=sc_(k,b[te],L[te])
        tot.append(out.mean()); lo.append(l.sum()); cl.append([out[(t['class']==c).to_numpy()].mean() for c in('light','moderate','strong')])
    return np.mean(tot),np.mean(lo),np.mean(cl,0)
col='ds%d_9'%W
def own(t,L,tr): return t[col].to_numpy(float)
def fixed(t,L,tr): return np.ones(len(t))
def grid(t,L,tr,aa,bb):
    o=t[col].to_numpy(float); s=t[sc].to_numpy(float); best=(-1,None)
    for a in aa:
        for b in bb:
            x=o**a*s**(-b); k=kfit(x[tr],L[tr],A); v=sc_(k,x[tr],L[tr])[0].mean()
            if v>best[0]: best=(v,x)
    return best[1]
wstd=lambda t,L,tr: grid(t,L,tr,[0],np.arange(0,1.01,.1))
comb=lambda t,L,tr: grid(t,L,tr,np.arange(0,1.51,.25),np.arange(0,1.01,.1))
def reg(t,L,tr):
    c=[col,sc,'r95_0','L']; X=[np.log(np.maximum(t[k].to_numpy(float),1e-3)) for k in (col,sc,'r95_0')]
    for k in('law_sig','law_T','law_q'):
        v=t[k].to_numpy(float)
        if np.isfinite(v).any(): X.append(np.log(np.maximum(v,1e-3)))
    X=np.column_stack(X); X=np.where(np.isfinite(X),X,np.nanmean(X,0)); m,s=X.mean(0),X.std(0)+1e-9; X=np.column_stack([np.ones(len(X)),(X-m)/s]); y=np.log(np.maximum(L,1)); g=tr&np.isfinite(y)
    H=X[g].T@X[g]+3*np.diag([0]+[1]*(X.shape[1]-1)); w=np.linalg.solve(H,X[g].T@y[g]); return np.exp(X@w)
print('W',W); e=None
for fl in ('e2cm5','e0cm5_pool','iaer1005','vb5','e0p_def_cm','e0p_def_hd'):
    t=tab(fl); L=t['L%d'%W].to_numpy(float); print('%-11s true run mean %.0f median %.0f'%(fl,np.nanmean(L),np.nanmedian(L)))
    for n,m in (('own',own),('fixed',fixed),('wstd',wstd),('own+wstd',comb),('regress',reg)):
        if n in('wstd','own+wstd','regress') and t[sc].isna().mean()>.5: continue
        r=run(fl,m); print('   %-9s mean S %.1f lost %.1f  l/m/s %s'%(n,r[0],r[1],np.round(r[2],1)))
