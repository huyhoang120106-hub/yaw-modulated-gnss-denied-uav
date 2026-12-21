# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import sys, numpy as np, pandas as pd, warnings
warnings.filterwarnings('ignore')
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
R=os.environ.get('L31_REPO','.')
G=os.environ['L31_FEATURES_DIR']+'/'   # dir of s7_features.csv (artifact of run 50616642830, not in the repo)
df=E.load_features([G+'s7_features.csv']); seg=E.load_segments(R+'/data/s7/s7_segments.csv'); CF=E.CF
fl=pd.read_csv(G+'s7_flights.csv')
# W50 curve covers r95 from 25/4=6.25 to 625?; W20: 2.5..100 ; combine both: points (ds20_c,10/c) and (ds50_c,25/c)
def r95_at(row,dq):
    xs=[];ys=[]
    for W in (20,50):
        ds=np.array([row[f'ds{W}_{i+1}'] for i in range(40)],float); ys+=list(W/2/CF); xs+=list(ds)
    xs=np.array(xs);ys=np.array(ys); ok=np.isfinite(xs); xs=xs[ok];ys=ys[ok]
    o=np.argsort(xs,kind='stable'); xs=xs[o];ys=ys[o]
    return np.exp(np.interp(np.log(dq),np.log(np.maximum(xs,1e-9)),np.log(ys)))
dq=np.array([10,20,30,45,60,90,120])
print('median own r95 [m] at true distance flown d since the entry (d in',dq.tolist(),')')
for f in ('e2cm3','e0cm3','e0p_def'):
    d=df[df.flyer==f].set_index('seed').reindex(seg.seed); d['cls']=seg['class'].values
    M=np.array([r95_at(d.iloc[i],dq) if np.isfinite(d.iloc[i]['ds20_1']) else np.full(len(dq),np.nan) for i in range(len(d))])
    for cl in ('light','moderate','strong'):
        m=(d.cls==cl).to_numpy()
        print(f'{f:8s} {cl[:3]}', ' '.join(f'{np.nanmedian(M[m][:,j]):6.1f}' for j in range(len(dq))), ' | q90', ' '.join(f'{np.nanpercentile(M[m][:,j],90):6.1f}' for j in range(len(dq))))
# speed: distance vs time
r=fl[fl.flyer=='e2cm3']; print('t_entry-t_loss median',(r.t_entry-r.t_loss).median())
