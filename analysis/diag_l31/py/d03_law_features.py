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
fl=pd.read_csv(G+'s7_flights.csv')
fds={f:E.FlyerData(df,seg,f) for f in ('e2cm3','e0cm3','e0p_def')}
def tab(f):
    d=res[(f,20)].copy(); d['wh_h']=np.hypot(d.wh_n,d.wh_e)
    idx=cal['flyers'][f]['W20']['idx']; ds=fds[f].DS[20][np.arange(len(d)),idx]; d['ds']=ds
    d['lostf']=fds[f].lost[20][np.arange(len(d)),idx]
    d['ratio']=d.ds/d.L20
    d['u']=seg.u_mean_20m.values; d['sigu']=seg.sigma_u.values
    return d
D={f:tab(f) for f in fds}
d=D['e2cm3']
print('e2cm3 medians by class'); 
print(d.groupby('cls')[['law_sig','law_T','law_q','law_sn','wh_h','r95_0','L20','cs20','ds','ratio','nees60','u','sigu']].median().round(3).T)
print('\ne2cm3 mean ds, lost n by class', d.groupby('cls').agg(ds=('ds','mean'),lost=('lostf','sum')).round(1).to_dict())
print('\nSpearman with log-c* and with L20 and with ds (e2cm3), per class')
for tgt in ('cs20','L20','ds'):
    print(tgt)
    for cl in ('light','moderate','strong','all'):
        m=(d.cls==cl) if cl!='all' else np.ones(len(d),bool)
        row=f'  {cl[:3]}: '
        for ft in ('law_sig','law_T','law_q','law_sn','wh_h','r95_0','u','sigu'):
            x=d.loc[m,[ft,tgt]].dropna(); row+=f'{ft} {spearmanr(x[ft],x[tgt])[0]:+.2f}  '
        print(row)
print('\nsame for e0cm3 (law not applied; features are its own identified law)')
d0=D['e0cm3']
for tgt in ('L20','ds'):
    for cl in ('light','strong','all'):
        m=(d0.cls==cl) if cl!='all' else np.ones(len(d0),bool)
        row=f'  {tgt} {cl[:3]}: '
        for ft in ('law_sig','law_T','law_q','wh_h','r95_0'):
            x=d0.loc[m,[ft,tgt]].dropna(); row+=f'{ft} {spearmanr(x[ft],x[tgt])[0]:+.2f}  '
        print(row)
# applied law vs nominal: from flights
a=fl[(fl.flyer=='e2cm3')].set_index('seed'); b=fl[(fl.flyer=='e0cm3')].set_index('seed')
print('\nem (applied) vs build em0 for e2cm3 (medians): sig %.2f vs %.2f, tau %.1f vs %.1f, q %.4f vs %.4f'%(a.em_sig_h.median(),a.em0_sig_h.median(),a.em_tau_h.median(),a.em0_tau_h.median(),a.em_q_wbar.median(),a.em0_q_wbar.median()))
print('e0cm3 em (should be build): sig %.2f tau %.1f q %.4f'%(b.em_sig_h.median(),b.em_tau_h.median(),b.em_q_wbar.median()))
# short-L tail: what do segments with L20 < q5 have
for cl in ('light','moderate','strong'):
    m=d.cls==cl; q5=np.percentile(d.L20[m].dropna(),10)
    t=d[m&(d.L20<=q5)]; r=d[m&(d.L20>q5)]
    print(f'{cl} short-L20 decile (n{len(t)}): law_q med {t.law_q.median():.3f} vs rest {r.law_q.median():.3f}; sig {t.law_sig.median():.2f} vs {r.law_sig.median():.2f}; T {t.law_T.median():.1f} vs {r.law_T.median():.1f}; wh_h {t.wh_h.median():.2f} vs {r.wh_h.median():.2f}; r95_0 {t.r95_0.median():.2f} vs {r.r95_0.median():.2f}; nees60 {t.nees60.median():.2f} vs {r.nees60.median():.2f}')
pd.to_pickle(D,'/tmp/l31_D.pkl')
