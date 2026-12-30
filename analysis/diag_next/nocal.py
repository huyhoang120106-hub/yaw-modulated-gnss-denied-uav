# No calibration at all: every filter stops where its OWN 95 % radius reaches the tolerance (c = 1). S7 and S8, +-10 and +-25 m. S8 at W 20 = pre-registered secondary S2; the rest descriptive.
import pandas as pd,numpy as np,sys,json
B,root=sys.argv[1:3]; cf=json.load(open(root+'/analysis/staged/env/S7_calib_v5d.json'))['cf']; i=min(range(len(cf)),key=lambda j:abs(cf[j]-1))+1
FL=('e2cm5','e0cm5_pool','e0cm5','iaer1005','iaer1005_q10','vb5','vb5_q05','e0p_def_cm','e0p_def','e0p_def_hd')
for nm,f,g in (('S7',B+'/reh/ft.csv',B+'/reh/sg.csv'),('S8',B+'/s8run/tables/s8_features.csv',root+'/data/s8/s8_segments.csv')):
    ft=pd.read_csv(f); sg=pd.read_csv(g); sg['k']=sg.source+sg.day.astype(str); K=sg.k.unique(); ix=[np.flatnonzero(sg.k.to_numpy()==k) for k in K]; rg=np.random.default_rng(1); dr=rg.integers(0,len(K),(3000,len(K)))
    for W in (20,50):
        R={}
        for fl in FL:
            t=sg[['seed','class']].merge(ft[ft.flyer==fl],on='seed',how='left'); d=t['ds%d_%d'%(W,i)].to_numpy(float); L=t['L%d'%W].to_numpy(float); c=t['cen%d'%W].to_numpy(float)
            lost=~(np.isfinite(d)&np.isfinite(L))|((d>=L-1e-6)&(c!=1)); R[fl]=(np.where(lost,0,d),lost,t['class'].to_numpy())
        print('\n%s +-%d m, own 95 %% bound (c = %.2f): lost %% | light/mod/strong | mean safe m | E2 / it [90 %%]'%(nm,W/2,cf[i-1]))
        a=np.array([R['e2cm5'][0][x].sum() for x in ix])
        for fl in FL:
            s,l,c=R[fl]; b=np.array([s[x].sum() for x in ix]); q=a[dr].sum(1)/b[dr].sum(1); lb=np.array([l[x].sum() for x in ix])[dr].sum(1)/np.array([len(x) for x in ix])[dr].sum(1)
            print('  %-13s %5.1f [%4.1f, %4.1f] | %s | %5.1f | %.2f [%.2f, %.2f]'%(fl,100*l.mean(),*100*np.quantile(lb,(.05,.95)),'/'.join('%4.1f'%(100*l[c==k].mean()) for k in('light','moderate','strong')),s.mean(),a.sum()/b.sum(),*np.quantile(q,(.05,.95))))
