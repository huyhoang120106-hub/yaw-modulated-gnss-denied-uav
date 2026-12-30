# when does the tilt go wrong: at the cut, by a constant gyro bias, or by motion afterwards? hindsight corrections applied ONCE at the cut, real (one outage per vehicle) and simulated flights
import sys,os,glob,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S,root=sys.argv[1:3]; sys.path.insert(0,S+'/gap')
from run1 import Log
import port
from stage2 import safe
A3=lambda q: port.q2R(q)
def tl(A,B): return np.array([port.qlog(port.qmul(a[6:10],np.array([b[6],-b[7],-b[8],-b[9]]))) for a,b in zip(A,B)])
def hind(Xn,Xr):
    k=np.arange(39,len(Xn),40); k=k[k<8000]; e=tl(Xr[k],Xn[k])[:,:2]; t=(k+1)*.005; M=np.c_[np.ones(t.size),t]; b,*_=np.linalg.lstsq(M,e,rcond=None); r=e-M@b; return b[0],b[1],r,e     # th_ref - th_gyro = th0 + rate t + rest (NED tilt)
def corr(x,th,bg):
    x=x.copy(); q=port.qmul(port.qexp(np.array([th[0],th[1],0.])),x[6:10]); x[6:10]=q/np.linalg.norm(q)
    if bg is not None: x[13:16]-=port.q2R(x[6:10]).T@np.array([bg[0],bg[1],0.])      # slower gyro bias in the body axes of the cut
    return x
def fin(o,Xn,Xr,run):
    th,bg,r,e=hind(Xn,Xr); D=np.degrees; o.update(th0=D(np.hypot(*th)),rate40=D(np.hypot(*bg)*40),rest=D(np.sqrt((r**2).sum(1).mean())),tot=D(np.hypot(*e[-1])))
    o['e_base']=run(None,None); o['e_th0']=run(th,None); o['e_th0_bg']=run(th,bg); o['e_bg']=run(np.zeros(2),bg); return o
def real(r):
    T=pd.read_csv(root+'/analysis/staged/env/RF_dev_outages.csv.gz'); T=T[(T.flyer=='e2cm5')&(T.log_id==r.log_id)].sort_values('cut').reset_index(drop=True); L=Log(r.log_id); c=int(np.where(T.cut==r.cut)[0][0]); q=T.loc[c]; V=sio.loadmat(f'{S}/gap/vehp/{r.log_id}.mat',squeeze_me=True,struct_as_record=False)['V']; v=getattr(V,f'c{c+1}'); kc=L.kc(c); ke=min(kc+8040,L.n)
    f=L.flt('e2cm5',(q.law_sig,q.law_T,q.law_q)); L.cal(f,dict(ok=bool(v.ok),form=str(v.form),c=v.c,sig_rel=v.sig_rel,off=v.off)); a=safe(L.go,f,0,kc,1e9); o=dict(vehicle=r.vehicle)
    if a is None: return o
    g=dict(f); g['x'],g['P'],g['st']=a[0],np.ascontiguousarray(a[1]),a[2]; ref=safe(L.go,g,kc,ke,1e9,keep=True); nd=safe(L.go,g,kc,ke,-1.,md=1,keep=True)
    if ref is None or nd is None: return o
    def run(th,bg):
        h=dict(g); h['x']=g['x'] if th is None else corr(g['x'],th,bg); b=safe(L.go,h,kc,ke,-1.)
        if b is None: return np.nan
        e=b[3]; i=np.where((e[:,0]>=kc+8000)&np.isfinite(e[:,1]))[0]; return np.hypot(e[i[0],1],e[i[0],2]) if i.size else np.nan
    return fin(o,nd[6],ref[6],run)
if __name__=='__main__':
    d=pd.read_csv(S+'/gap/real_clean.csv'); sel=d.sort_values(['log_id','cut']).groupby('vehicle').sample(1,random_state=5)
    with Pool(4) as P: z=pd.DataFrame(P.map(real,[x for _,x in sel[['vehicle','log_id','cut']].iterrows()],chunksize=1))
    z.to_csv(S+'/gap/when_real.csv',index=False); G=lambda x: np.exp(np.log(x.clip(2,500).fillna(500)).mean()); z=z.dropna(subset=['th0']); print('real',len(z)); print(z[['th0','rate40','rest','tot']].quantile([.5,.9]).round(2).to_string()); print({c:round(G(z[c]),1) for c in ('e_base','e_th0','e_bg','e_th0_bg')})
