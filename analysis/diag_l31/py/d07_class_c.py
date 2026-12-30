# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import sys, json, numpy as np, pandas as pd, warnings
warnings.filterwarnings('ignore')
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
R=os.environ.get('L31_REPO','.')
G=os.environ['L31_FEATURES_DIR']+'/'   # dir of s7_features.csv (artifact of run 50616642830, not in the repo)
df=E.load_features([G+'s7_features.csv']); seg=E.load_segments(R+'/data/s7/s7_segments.csv'); cal=json.load(open(R+'/analysis/staged/env/S7_calib.json'))
fds={f:E.FlyerData(df,seg,f) for f in ('e2cm3','e0cm3','e0p_def')}
cls=seg['class'].values
print('POOLED frozen c: per class lost / mean S (m)')
for f in fds:
    idx=cal['flyers'][f]['W20']['idx']; s,l=E.S_at(fds[f],20,idx)
    print(f, {c:(int(l[cls==c].sum()), round(s[cls==c].mean(),1)) for c in ('light','moderate','strong')}, 'c',E.CF[idx])
print('\nPER-CLASS c with the same lost RATE as the pooled run (2.8 %: 5.6/200 -> allow 5 of 200 lost; also 6), W20: c, mean S')
for allow in (5,6):
    out={}
    for f in fds:
        out[f]={}
        for c in ('light','moderate','strong'):
            m=cls==c; L=fds[f].lost[20][m]
            idx,_,inf=E.pick_global(L,allow); S=fds[f].S[20][m][:,idx]
            out[f][c]=(round(E.CF[idx],1),round(S.mean(),1))
    print('allow',allow, out)
    for c in ('light','moderate','strong'):
        print('   ',c,'R e2cm3/e0p_def = %.3f'%(out['e2cm3'][c][1]/out['e0p_def'][c][1]))
