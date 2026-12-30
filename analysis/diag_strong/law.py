# learned law against the true wind of the same flight (dev): structure function D(lag) = E|w(t+lag)-w(t)|^2 / 2 per axis
import sys,glob,re,numpy as np,pandas as pd,scipy.io as io
S,root=sys.argv[1:3]; W=io.loadmat(root+'/data/s3_wind.mat',squeeze_me=True,struct_as_record=False); fs=float(W['fs']); seg=W['segs_cms']; print('fs',fs,W['components'])
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); x=pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv'); e=x[x.flyer=='e2cm5'].set_index('seed')
L=np.array([0.2,0.5,1,2,3,5,8,12,20,30,45]); rows=[]
for sd,r in e.iterrows():
    w=seg[int(g.row[sd])-1].astype(float)[:2]/100 if g.row[sd]>=1 else None
    te=r.t_entry
    if not np.isfinite(te): continue
    i1=int(te*fs); 
    def D(a): return [np.nanmean((a[:,int(round(l*fs)):]-a[:,:a.shape[1]-int(round(l*fs))])**2) for l in L]
    pre=D(w[:,max(0,i1-int(300*fs)):i1]); post=D(w[:,i1:i1+int(90*fs)])
    law=[2*r.law_sig**2*(1-np.exp(-l/r.law_T))+r.law_q**2*l for l in L]
    rows.append([g['class'][sd],*pre,*post,*law])
R=pd.DataFrame(rows); n=len(L); print(len(R))
print('rms change [m/s] per axis at lag',L)
for c in ('light','moderate','strong'):
    q=R[R[0]==c].iloc[:,1:].to_numpy(float); a=np.sqrt(np.median(q,0)); print(f'{c:9s} true, before entry',a[:n].round(2)); print(f'{"":9s} true, after entry ',a[n:2*n].round(2)); print(f'{"":9s} learned law       ',a[2*n:].round(2)); print(f'{"":9s} variance ratio true-after / law (median of flights)',np.median(q[:,n:2*n]/q[:,2*n:],0).round(2))
