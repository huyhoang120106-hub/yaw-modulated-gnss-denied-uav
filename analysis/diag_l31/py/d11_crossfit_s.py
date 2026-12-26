# L31 diagnosis (analysis/staged/env/L31_diag.md). env: L31_REPO, L31_FEATURES_DIR, L31_OUT (folder of the flight .mat / replay csv files; run from there).
import os
import sys, json, numpy as np, pandas as pd, warnings
warnings.filterwarnings('ignore')
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
R=os.environ.get('L31_REPO','.')
G=os.environ['L31_FEATURES_DIR']+'/'
df=E.load_features([G+'s7_features.csv']); seg=E.load_segments(R+'/data/s7/s7_segments.csv')
D=pd.read_pickle('/tmp/l31_D.pkl'); codes=E.day_codes(seg)
fd=E.FlyerData(df,seg,'e2cm3'); n=len(seg)
d=D['e2cm3']; L=d.L20.to_numpy(); ent=np.isfinite(L)
rng=np.random.default_rng(31)
def folds(codes,k=5,seed=0):
    u=np.unique(codes); r=np.random.default_rng(seed); r.shuffle(u); f={c:i%k for i,c in enumerate(u)}; return np.array([f[c] for c in codes])
def S_budget(ds,L,ent,a):
    # largest scale k s.t. lost<=a ; returns k
    best=None
    for k in np.exp(np.linspace(np.log(0.05),np.log(3),200)):
        lost=(~ent)|(k*ds>L)
        if lost.sum()<=a: best=k
    return best
a_rate=15/600
res={'own':[], 'sig':[], 'sig,T,wh':[], 'const':[]}
for rep in range(20):
    fo=folds(codes,5,rep); tot={k:0.0 for k in res}; 
    for k_ in range(5):
        tr=fo!=k_; te=fo==k_; a_tr=int(round(a_rate*tr.sum()))
        # own bound: E2's ds at grid c (chosen on train to meet a_tr)
        idx,_,_=E.pick_global(fd.lost[20][tr],a_tr); s,l=E.S_at(fd,20,idx); tot['own']+=s[te].sum()
        # one-feature / few-feature OLS predictors of log L20 (fit on train entered), scaled by k to meet budget on train
        for name,fs in (('sig',['law_sig']),('sig,T,wh',['law_sig','law_T','wh_h']),('const',[])):
            if fs:
                X=np.c_[np.ones(n),np.log(d[fs].clip(1e-6).to_numpy())]
                ok=tr&ent&np.isfinite(X).all(1)
                b=np.linalg.lstsq(X[ok],np.log(L[ok]),rcond=None)[0]; pred=np.exp(np.nan_to_num(X@b,nan=np.log(np.nanmedian(L))))
            else: pred=np.ones(n)*np.nanmedian(L)
            k=S_budget(pred[tr],L[tr],ent[tr],a_tr)
            if k is None: k=0
            ds=k*pred; lost=(~ent)|(ds>L); tot[name]+=np.where(lost,0,ds)[te].sum()
    for kk in res: res[kk].append(tot[kk]/n)
print('Cross-fitted (day-grouped 5-fold x 20 partitions) mean S [m] at the same lost budget (2.5 % = 15/600), W20, e2cm3 entry features')
for kk,v in res.items(): print(f'  {kk:10s} S = {np.mean(v):.1f}  (sd over partitions {np.std(v):.1f})')
