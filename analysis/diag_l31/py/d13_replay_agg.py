# L31 diagnosis (analysis/staged/env/L31_diag.md). env: L31_REPO, L31_FEATURES_DIR, L31_OUT (folder of the flight .mat / replay csv files; run from there).
import os
import pandas as pd, numpy as np, glob
cols=['flight','var','t','r95','lam1','lam2','err','d','nees','pv','pw','pg','emsig','emtau','emq']
TT=(10,20,30,60)
def at(g,t): return g.iloc[np.argmin(abs(g.t.values-t))]
VV=['i_all','q_all','q_sig','q_q','q_v','q_acc','q_gyro','q_ba','q_bg','q_beta','i_p','i_v','i_th','i_ba','i_bg','i_wbar','i_wg','i_beta','i_kd','nom','norw']
tab={}
fl=[]
for f in sorted(glob.glob('out/replay_e2cm3_*.csv')):
    d=pd.read_csv(f,header=None,names=cols)
    vs=d['var'].unique()
    if len(vs)<22: print('INCOMPLETE',f,len(vs)); continue
    b=d[d['var']=='base']; nm=f.split('_')[-1][:-4]; fl.append(nm)
    print('==',nm,'law sig/T/q %.2f/%.1f/%.3f'%(b.emsig.iloc[0],b.emtau.iloc[0],b.emq.iloc[0]),'| r95 base',' '.join(f'{at(b,t).r95:.1f}' for t in TT),'| err',' '.join(f'{at(b,t).err:.1f}' for t in TT),'| NEES',' '.join(f'{at(b,t).nees:.2f}' for t in TT))
    for v in VV:
        g=d[d['var']==v]; tab.setdefault(v,[]).append([at(g,t).lam1/at(b,t).lam1 for t in TT])
print('\nlambda_max(variant)/lambda_max(base), mean [min..max] over',fl,'at',TT,'s after entry')
for v in VV:
    if v not in tab: continue
    a=np.array(tab[v]); print(f'{v:7s}',' '.join(f'{a[:,j].mean():5.2f}[{a[:,j].min():.2f}..{a[:,j].max():.2f}]' for j in range(len(TT))))
a=np.array(tab['i_all'])+np.array(tab['q_all']); print('additivity i_all + q_all (1.0 = exactly additive):',' '.join(f'{x:.2f}' for x in a.mean(0)))
