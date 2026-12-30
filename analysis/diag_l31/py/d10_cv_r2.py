# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import sys, numpy as np, pandas as pd, warnings
warnings.filterwarnings('ignore')
sys.path.insert(0,'/home/user/yaw-modulated-gnss-denied-uav/experiments/ml')
import s78_eval as E
from sklearn.linear_model import RidgeCV
from sklearn.model_selection import GroupKFold, cross_val_predict
R=os.environ.get('L31_REPO','.')
D=pd.read_pickle('/tmp/l31_D.pkl'); d=D['e2cm3'].copy()
seg=E.load_segments(R+'/data/s7/s7_segments.csv'); d['grp']=E.day_codes(seg)
d['cal_sg']=np.hypot(d.cal_sig1,d.cal_sig2); d['cal_rm']=np.hypot(d.cal_rmse1,d.cal_rmse2)
sets={'sig only':['law_sig'],'law (sig,T,q,sn)':['law_sig','law_T','law_q','law_sn'],
 'law + wind (wh_h, cal_wal, cal_wcr)':['law_sig','law_T','law_q','law_sn','wh_h','cal_wal','cal_wcr'],
 'law + wind + cal (cal_sg, cal_rm, gq, gtau)':['law_sig','law_T','law_q','law_sn','wh_h','cal_wal','cal_wcr','cal_sg','cal_rm','gq','gtau']}
print('day-grouped 5-fold CV R2 of log(L20) from entry features (ridge, standardised, log of positive law values); in-class + pooled')
for name,fs in sets.items():
    row=[]
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        z=d[m].dropna(subset=fs+['L20'])
        X=z[fs].copy()
        for c in ('law_sig','law_T','law_q','law_sn','cal_sg','cal_rm'):
            if c in X: X[c]=np.log(X[c].clip(1e-6))
        X=(X-X.mean())/X.std(); y=np.log(z.L20.values)
        p=cross_val_predict(RidgeCV(alphas=np.logspace(-2,3,20)),X,y,groups=z.grp,cv=GroupKFold(5))
        row.append(1-((y-p)**2).sum()/((y-y.mean())**2).sum())
    print(f'{name:45s}',' '.join(f'{x:6.2f}' for x in row),'   (light moderate strong all)')
