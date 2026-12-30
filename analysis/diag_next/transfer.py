# EXPLORATION on S7 only: does a safety scale found in ONE kind of wind stay safe in another? k = largest factor on the flyer's own c=1 stop distance with at most 17/600 lost on the calibration part.
import pandas as pd,numpy as np,sys
B=sys.argv[1]; ft=pd.read_csv(B+'/reh/ft.csv'); sg=pd.read_csv(B+'/reh/sg.csv'); sg['src']=sg.source.str.split('_').str[0]; A=17/600
FL=('e2cm5','e0cm5_pool','e0cm5','iaer1005','vb5','e0p_def_cm','e0p_def_hd')
def tab(fl): return sg[['seed','class','src','day','u_mean_20m','sigma_u']].merge(ft[ft.flyer==fl],on='seed',how='left')
def ratio(t,W): L=t['L%d'%W].to_numpy(float); d=t['ds%d_9'%W].to_numpy(float); return np.where(np.isfinite(L)&np.isfinite(d),L/d,0),d,L
def k_(r,a=A): r=np.sort(r); return r[int(np.floor(a*len(r)))]*.999999
def go(name,groups):
    for W in (20,50):
        print('\n',name,'W',W,'| rows: calibrated on -> flown on: lost %% (mean safe m)')
        for fl in FL:
            t=tab(fl); r,d,L=ratio(t,W); out=[]
            for a in groups:
                k=k_(r[groups[a](t)]); 
                for b in groups:
                    if a==b: continue
                    m=groups[b](t); l=r[m]<=k; out.append('%s>%s %4.1f (%3.0f)'%(a[:4],b[:4],100*l.mean(),np.where(l,0,k*np.nan_to_num(d[m])).mean()))
            print('  %-11s'%fl,' | '.join(out))
go('CLASS',{c:(lambda t,c=c:(t['class']==c).to_numpy()) for c in ('light','moderate','strong')})
go('SITE',{c:(lambda t,c=c:(t['src']==c).to_numpy()) for c in ('wfip2','asit','motus')})
print('\nCOLLAPSE: quantiles 3/10/50 %% of true distance / own c=1 stop distance by class; spread = max/min over classes')
for W in (20,50):
    for fl in FL:
        t=tab(fl); r,d,L=ratio(t,W); q=np.array([[np.quantile(r[(t['class']==c).to_numpy()],p) for p in (.03,.1,.5)] for c in('light','moderate','strong')]); print(W,'%-11s'%fl,np.round(q,2).tolist(),'spread',np.round(q.max(0)/q.min(0),2), 'corr(logr,log sigma_u) %.2f'%np.corrcoef(np.log(np.maximum(r,.05)),np.log(t.sigma_u))[0,1])
