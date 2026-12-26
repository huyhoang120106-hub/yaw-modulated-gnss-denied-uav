# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import numpy as np, pandas as pd, json
from scipy.stats import spearmanr
D=pd.read_pickle('/tmp/l31_D.pkl')
rng=np.random.default_rng(31)
def run(L,ent,a,s,nrep=200):
    out=[];rh=[]
    n=len(L)
    for _ in range(nrep):
        eps=rng.standard_normal(n); z=np.log(L)+s*eps
        best=0
        # choose multiplier k: smallest ds scale k with lost<=a  (lost if ds>L or non-entry); maximise S over k
        ks=np.exp(np.linspace(np.log(0.05),np.log(1.5),120))
        bestS=0
        for k in ks:
            ds=k*np.exp(z-z.mean())*np.median(L)
            lost=(~ent)|(ds>L)
            if lost.sum()<=a:
                S=np.where(lost,0,ds).mean(); bestS=max(bestS,S)
        out.append(bestS); rh.append(spearmanr(np.exp(z),L)[0])
    return np.mean(out),np.mean(rh)
for f,a in (('e2cm3',15),('e0p_def',16)):
    d=D[f]; ent=d.L20.notna().to_numpy(); L=np.nan_to_num(d.L20.to_numpy(),nan=1.0)
    print(f,'actual S: ',d.ds.where(~d.lostf,0).mean().round(1),' a=',a)
    for s in (3.0,1.5,1.0,0.7,0.5,0.35,0.25,0.15,0.0):
        S,rho=run(L,ent,a,s,40 if s>0 else 1)
        print(f'   noise sd(log) {s:4.2f}: Spearman(ds,L20) {rho:.2f} -> S {S:.1f} m')
