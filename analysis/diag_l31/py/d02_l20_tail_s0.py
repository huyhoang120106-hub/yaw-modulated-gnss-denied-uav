# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import sys, json, numpy as np, pandas as pd, warnings
warnings.filterwarnings('ignore')
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
from scipy.stats import spearmanr
R=os.environ.get('L31_REPO','.')
res=pd.read_pickle('/tmp/l31_res.pkl'); cal=json.load(open(R+'/analysis/staged/env/S7_calib.json'))
G=os.environ['L31_FEATURES_DIR']+'/'   # dir of s7_features.csv (artifact of run 50616642830, not in the repo)
df=E.load_features([G+'s7_features.csv']); seg=E.load_segments(R+'/data/s7/s7_segments.csv')
fds={f:E.FlyerData(df,seg,f) for f in ('e2cm3','e0cm3','e0p_def','vb2','iaer1002')}
print('L20 quantiles [m] (true first exit >10 m), n=entered; censored count in brackets')
for f in fds:
    d=res[(f,20)]
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        x=d['L20'][m].to_numpy(); x=x[np.isfinite(x)]
        print(f'{f:9s} {cl[:3]} n{len(x)} cen{int((d.cen20[m]==1).sum())} mean {x.mean():.0f} q2.5 {np.percentile(x,2.5):.0f} q5 {np.percentile(x,5):.0f} q10 {np.percentile(x,10):.0f} q25 {np.percentile(x,25):.0f} med {np.median(x):.0f} q75 {np.percentile(x,75):.0f} q90 {np.percentile(x,90):.0f} max {x.max():.0f}')
print('\nInformation value of the own bound: S_actual vs S0 = best CONSTANT stop distance at the same lost budget a (segment-blind), W20')
for f in fds:
    fd=fds[f]; idx=cal['flyers'][f]['W20']['idx']; a=cal['flyers'][f]['W20']['lost_n']
    s,l=E.S_at(fd,20,idx); d=res[(f,20)]
    L=d['L20'].to_numpy(); ent=fd.entered
    best=0;bd=0
    for d0 in np.arange(5,300,1.0):
        lost=(~ent)|(L<d0)|(~np.isfinite(L)); n=lost.sum()
        if n<=a:
            S0=d0*(~lost).sum()/len(L)
            if S0>best: best=S0;bd=d0
    print(f'{f:9s} a={a}: S_actual {s.mean():.1f}  S0 const {best:.1f} (d0={bd:.0f} m)  info gain {s.mean()-best:+.1f} m ({100*(s.mean()/best-1):+.0f} %)')
print('\nSpearman rho( ds_at_frozen_c , L20 ) per class [informativeness of the own bound]; and rho(ds, law params)')
for f in fds:
    fd=fds[f]; idx=cal['flyers'][f]['W20']['idx']; s,l=E.S_at(fd,20,idx); d=res[(f,20)]; ds=fd.DS[20][np.arange(len(d)),idx]
    row=f'{f:9s}'
    for cl in ('light','moderate','strong','all'):
        m=((d.cls==cl).to_numpy() if cl!="all" else np.ones(len(d),bool))&np.isfinite(ds)&np.isfinite(d.L20.to_numpy())
        row+=f' {cl[:3]} {spearmanr(ds[m],d.L20.to_numpy()[m])[0]:.2f}'
    print(row)
