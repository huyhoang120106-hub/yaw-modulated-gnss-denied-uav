# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import sys, json, numpy as np, pandas as pd
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
R=os.environ.get('L31_REPO','.')
G=os.environ['L31_FEATURES_DIR']+'/'   # dir of s7_features.csv (artifact of run 50616642830, not in the repo)
df=E.load_features([G+'s7_features.csv']); seg=E.load_segments(R+'/data/s7/s7_segments.csv')
cal=json.load(open(R+'/analysis/staged/env/S7_calib.json'))
CF=E.CF
def curve(row,W):
    ds=np.array([row[f'ds{W}_{i+1}'] for i in range(40)],float); return ds
out=[]
for f in ('e2cm3','e0cm3','e0p_def','iaer1002','vb2'):
    d=df[df.flyer==f].set_index('seed').reindex(seg.seed)
    d['cls']=seg['class'].values
    for W in (20,50):
        DS=d[[f'ds{W}_{i+1}' for i in range(40)]].to_numpy(float)
        DG=d[[f'dg{W}_{i+1}' for i in range(40)]].to_numpy(float)
        L=d[f'L{W}'].to_numpy(float); cen=d[f'cen{W}'].to_numpy(float)
        h=W/2
        cs=np.full(len(d),np.nan)   # continuous c*: h / r95(L) with r95 curve interpolated in log-log: r95 at distance DS[:,c] is h/CF[c]
        r95L=np.full(len(d),np.nan)
        for i in range(len(d)):
            ds=DS[i]; ok=np.isfinite(ds)
            if not ok.any() or not np.isfinite(L[i]): continue
            x=ds[ok]; y=h/CF[ok]
            # x non-increasing in c, y decreasing in c: sort by x ascending
            o=np.argsort(x,kind='stable'); x=x[o]; y=y[o]
            # unique x: keep max y (r95 is first reached at that distance => y is lower bound)
            r95L[i]=np.interp(np.log(max(L[i],1e-9)),np.log(np.maximum(x,1e-9)),np.log(y)) if len(x)>1 else np.nan
        r95L=np.exp(r95L); cs=h/r95L
        d[f'cs{W}']=cs; d[f'r95L{W}']=r95L; d[f'DS{W}']=list(DS) if False else 0
        out.append((f,W,d,DS))
    pass
res={}
for f,W,d,DS in out:
    res[(f,W)]=d
def q(x,p): return np.nanpercentile(x,p)
print('c* (continuous, h/r95(L_exit)); cen excluded; per class quantiles; frozen c in brackets')
for W in (20,50):
  for f in ('e2cm3','e0cm3','e0p_def','vb2','iaer1002'):
    d=res[(f,W)]; cfz=cal['flyers'][f][f'W{W}']['c']
    s=f'W{W} {f:9s} c_frozen {cfz:.1f}: '
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        m&=(d[f'cen{W}']==0).to_numpy()
        x=d[f'cs{W}'][m].to_numpy(); x=x[np.isfinite(x)]
        s+=f'| {cl[:3]} n{len(x)} med {np.median(x):.2f} q90 {q(x,90):.2f} q97.5 {q(x,97.5):.2f} sdlog {np.std(np.log(x)):.2f} '
    print(s)
pd.to_pickle(res,'/tmp/l31_res.pkl')
