# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import numpy as np, pandas as pd
from scipy.stats import chi2
D=pd.read_pickle('/tmp/l31_D.pkl')
print('NEES at 60 s after the entry (oc_nees, 2 DoF assumed; chi2_2 quantiles: med %.2f q90 %.2f q95 %.2f q97.5 %.2f)'%tuple(chi2.ppf([.5,.9,.95,.975],2)))
for f in ('e2cm3','e0cm3','e0p_def'):
    d=D[f]
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        x=d.nees60[m].dropna().to_numpy()
        print(f'{f:8s} {cl[:3]} n{len(x)} mean {x.mean():.2f} med {np.median(x):.2f} q90 {np.percentile(x,90):.2f} q95 {np.percentile(x,95):.2f} q97.5 {np.percentile(x,97.5):.2f} frac>5.99 {(x>5.991).mean():.3f}')
print('3-DoF NEES (nees3_60; chi2_3 med %.2f q95 %.2f)'%tuple(chi2.ppf([.5,.95],3)))
for f in ('e2cm3','e0cm3','e0p_def'):
    d=D[f]
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        x=d.nees3_60[m].dropna().to_numpy()
        print(f'{f:8s} {cl[:3]} mean {x.mean():.2f} med {np.median(x):.2f} q95 {np.percentile(x,95):.2f} frac>7.81 {(x>7.815).mean():.3f}')
