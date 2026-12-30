# L31 diagnosis (analysis/staged/env/L31_diag.md), IN-SAMPLE S7 calibration tables only. Run order d01, d03, d02 ... (d01 writes /tmp/l31_res.pkl, d03 writes /tmp/l31_D.pkl).
# env: L31_REPO (repo root), L31_FEATURES_DIR (folder with s7_features.csv, s7_flights.csv).
import os
import numpy as np, pandas as pd, warnings
warnings.filterwarnings('ignore')
from scipy.stats import spearmanr
D=pd.read_pickle('/tmp/l31_D.pkl'); d=D['e2cm3'].copy()
d['vib_dn']=np.hypot(d.dn1,d.dn2); d['ram']=np.hypot(d.ram1,d.ram2); d['cal_rm']=np.hypot(d.cal_rmse1,d.cal_rmse2); d['kdm']=(d.kd1+d.kd2)/2
d['cal_sg']=np.hypot(d.cal_sig1,d.cal_sig2); d['gust0']=d.gq
feats=['law_sig','law_T','law_q','law_sn','wh_h','r95_0','u','sigu','vib_dn','ram','cal_rm','cal_sg','kdm','cal_wal','cal_wcr','gq','gtau','alt_err']
print('Spearman( feature , true L20 ) in-class for e2cm3, features known to the flyer at the entry (+ u, sigu = segment table, NOT known to the flyer)')
print('feature    light  moder  strong  all')
for f in feats:
    row=[]
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        z=d.loc[m,[f,'L20']].dropna()
        row.append(spearmanr(z[f],z.L20)[0] if len(z)>20 and z[f].std()>0 else np.nan)
    print(f'{f:9s}',' '.join(f'{x:+.2f}' for x in row))
