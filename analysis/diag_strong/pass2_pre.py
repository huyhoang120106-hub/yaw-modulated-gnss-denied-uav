# Is E2's early drift in strong wind made before the loss? Position error of the first 10 s = e0 + v0 t + a0 t^2/2 per axis; a0 = acceleration error (tilt, bias) at the entry. Exploratory, S7 calibration flights.
import sys,glob,re,numpy as np,pandas as pd,scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S,root=sys.argv[1:3]; g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); CL=('light','moderate','strong')
def one(f):
    m=re.search(r's7_(\w+)_(\d{5})\.mat$',f); r=io.loadmat(f,squeeze_me=True,struct_as_record=False,variable_names=['r'])['r']; e=r.env; te=float(r.events.t_entry)
    if not np.isfinite(te): return None
    t=e.t+float(r.t_loss); i=np.where(t>te)[0][0]
    if i<60 or len(t)<i+12: return None
    return m[1],int(m[2]),te,t[i-60:i+12],e.ev[2:4,i-60:i+12]
if __name__=='__main__':
    fs_=glob.glob(S+'/s7bparts/all/*.mat')+glob.glob(S+'/sw/s7/*e0p_def_cm*.mat')
    with ProcessPoolExecutor(4) as ex: R=[x for x in ex.map(one,fs_,chunksize=20) if x]
    WM={c:io.loadmat(f'{root}/data/s7/s7_wind_{c}.mat',squeeze_me=True)['segs_cms'] for c in CL}; o=[]
    for f,s,te,t,ev in R:
        c=g['class'][s]; w=WM[c][(int(g.row[s])-1)%200]/100.; mean=lambda a,b: w[:2,int((te+a)*20):int((te+b)*20)].mean(1)
        k=np.arange(60,71); T=t[k]-te; X=np.c_[np.ones(len(T)),T,T**2/2]; b=np.linalg.lstsq(X,ev[:,k].T,rcond=None)[0]
        n2,n5,n60=mean(-2,0),mean(-5,0),mean(-60,0); d=[ev[ax,40:60].std() for ax in (0,1)]
        for ax,nm in ((0,'N'),(1,'E')): o.append((f,s,c,nm,b[1,ax],b[2,ax],n2[ax]-n60[ax],n5[ax]-n60[ax],w[ax,int((te-60)*20):int(te*20)].std(),ev[ax,68]-ev[ax,59]))
    D=pd.DataFrame(o,columns='f s c ax v0 a0 dw2 dw5 sdw g9'.split()); D.to_csv(S+'/sw6/pre.csv',index=False); r=lambda x: np.sqrt((x**2).mean())
    for f in ('e2cm5','e0cm5','e0p_def_cm'):
        for ax in 'NE':
            for c in CL:
                q=D[(D.f==f)&(D.ax==ax)&(D.c==c)]; print(f'{f:11s}{ax} {c:9s} n {len(q)} v0 rms {r(q.v0):.3f} m/s  a0 rms {r(q.a0):.4f} m/s2  corr(a0; wind last 2 s, last 5 s vs 60 s) {q.a0.corr(q.dw2):+.2f} {q.a0.corr(q.dw5):+.2f}  corr(v0; same) {q.v0.corr(q.dw2):+.2f} {q.v0.corr(q.dw5):+.2f}  corr(|a0|, wind std 60 s) {q.a0.abs().corr(q.sdw):+.2f}')
