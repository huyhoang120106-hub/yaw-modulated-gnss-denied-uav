# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import sys, numpy as np, pandas as pd, warnings, itertools
warnings.filterwarnings('ignore')
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
R=os.environ.get('L31_REPO','.')
G=os.environ['L31_FEATURES_DIR']+'/'   # dir of s7_features.csv (artifact of run 50616642830, not in the repo)
df=E.load_features([G+'s7_features.csv']); seg=E.load_segments(R+'/data/s7/s7_segments.csv'); CF=E.CF
def r95_at(row,dq):
    xs=[];ys=[]
    for W in (20,50):
        ds=np.array([row[f'ds{W}_{i+1}'] for i in range(40)],float); ys+=list(W/2/CF); xs+=list(ds)
    xs=np.array(xs);ys=np.array(ys); ok=np.isfinite(xs); xs=xs[ok];ys=ys[ok]
    if len(xs)<2: return np.full(len(dq),np.nan)
    o=np.argsort(xs,kind='stable'); xs=xs[o];ys=ys[o]
    return np.exp(np.interp(np.log(dq),np.log(np.maximum(xs,1e-9)),np.log(ys)))
d=df[df.flyer=='e2cm3'].set_index('seed').reindex(seg.seed); d['cls']=seg['class'].values
dq=np.array([30,60,90])
M=np.array([r95_at(d.iloc[i],dq) for i in range(len(d))])
for j,x in enumerate(dq): d[f'r{x}']=M[:,j]
d['wh_h']=np.hypot(d.wh_n,d.wh_e)
def lr2(y,X):
    X1=np.c_[np.ones(len(y)),X]; b,*_=np.linalg.lstsq(X1,y,rcond=None); r=y-X1@b; return 1-r.var()/y.var(), b[1:]
def shap(y,X,names):
    n=X.shape[1]; out=np.zeros(n)
    import math
    for i in range(n):
        for k in range(n):
            for S_ in itertools.combinations([j for j in range(n) if j!=i],k):
                S_=list(S_); w=math.factorial(k)*math.factorial(n-k-1)/math.factorial(n)
                a=lr2(y,X[:,S_])[0] if S_ else 0.0; b=lr2(y,X[:,S_+[i]])[0]; out[i]+=w*(b-a)
    return out
feat=['law_sig','law_T','law_q']
for cl in ('light','moderate','strong','all'):
    m=(d.cls==cl).to_numpy() if cl!='all' else np.ones(len(d),bool)
    z=d[m].dropna(subset=feat+['r60','L20'])
    X=np.log(z[feat].to_numpy().clip(1e-6)); 
    print(f'--- {cl} n{len(z)}: log-linear fits on log(law_sig, law_T, law_q); R2 and Shapley share of R2 ; slopes')
    for tgt in ('r30','r60','r90','L20'):
        y=np.log(z[tgt].to_numpy()); r2,b=lr2(y,X); sh=shap(y,X,feat)
        print(f'  {tgt}: R2 {r2:.2f}  Shapley sig {sh[0]:.2f} T {sh[1]:.2f} q {sh[2]:.2f} | slope sig {b[0]:+.2f} T {b[1]:+.2f} q {b[2]:+.2f}')
