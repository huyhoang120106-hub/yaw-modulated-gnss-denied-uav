# One-axis error model of the outage on the REAL dev wind (exploratory, no flight): INS error = random-walk acceleration error fitted to the PX4 curve; drag = airspeed v - w; Kalman filter with each candidate wind law.
import sys,numpy as np,pandas as pd,scipy.io as io
from scipy.optimize import nnls
from concurrent.futures import ProcessPoolExecutor
S,root=sys.argv[1:3]; OBSN=0.15; QA=float(sys.argv[5]); SL=0.40; SA=float(sys.argv[3]) if len(sys.argv)>3 else 0.1; RF=float(sys.argv[4]) if len(sys.argv)>4 else 1.0; DT=0.05
W=io.loadmat(root+'/data/s3_wind.mat',squeeze_me=True,struct_as_record=False); fs=float(W['fs']); seg=W['segs_cms']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); x=pd.read_csv(S+'/gh_fc/results/env/fc_features.csv').merge(pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv')[['seed','flyer','t_entry']],on=['seed','flyer'])
e=x[x.flyer=='e2cm5'].set_index('seed').sort_index(); e=e[np.isfinite(e.t_entry)]; ks=e.index.to_numpy(); cls=g['class'].reindex(ks).to_numpy(); te=e.t_entry.to_numpy()
LAG=np.array([1,2,3,5,7,10,15,20,30,45,60,90,120,180,240,300]); TG=np.unique(np.r_[np.geomspace(0.5,60,25)])
def wind(i,t0,t1): 
    a=int(round((te[i]+t0)*fs)); b=int(round((te[i]+t1)*fs)); return seg[int(g.row[ks[i]])-1][:2,a:b].astype(float)/100
def fit(D,mode,sk2=0.0):          # half structure function D at LAG; mode: 'free' white noise free (E2 as flown), 'known' white part fixed to sk2, 'fast' as free, the excess over sk2 kept as a fast gust
    best=(np.inf,)
    for T in TG:
        A=np.c_[1-np.exp(-LAG[:len(D)]/T),LAG[:len(D)]/2]; b=np.ones(len(D))
        if mode!='known': A=np.c_[A,np.ones(len(D))]
        else: b=b-sk2/D
        s,r=nnls(A/D[:,None],b)
        if r<best[0]: best=(r,np.sqrt(s[0]),T,np.sqrt(s[1]),np.sqrt(s[2]) if len(s)>2 else np.sqrt(sk2))
    return best[1:]
rng=np.random.default_rng(1); laws={k:[] for k in ('free','known','fast')}
for i in range(len(ks)):
    w=wind(i,-min(te[i]-5,900),0)[:,::int(fs)]; w=w+OBSN*rng.standard_normal(w.shape); D=np.array([((w[:,l:]-w[:,:-l])**2).sum(0).mean()/4 for l in LAG if l<w.shape[1]-20]); D=np.maximum(D,1e-9)
    f=fit(D,'free'); laws['free'].append((*f[:3],0,1.0)); k=fit(D,'known',min(OBSN**2,0.9*D[0])); laws['known'].append((*k[:3],0,1.0))
    laws['fast'].append((*f[:3],np.sqrt(max(f[3]**2-OBSN**2,0)),0.5)); laws.setdefault('sn',[]).append(f[3])
sn=np.array(laws.pop('sn')); 
flown=np.c_[e.law_sig,e.law_T,e.law_q,np.zeros(len(e)),np.ones(len(e))]; laws['flown']=flown
laws['flown+fast']=np.c_[flown[:,:3],np.sqrt(np.maximum(e.law_sn**2-0.22**2,0)),0.5*np.ones(len(e))]
laws={k:np.array(v,float) for k,v in laws.items()}
BE={}
w_=np.array([wind(i,-80,60) for i in range(len(ks))])           # n x 2 x time (20 Hz)
def run(a):
    name,L=a; n=len(ks); R=6; rg=np.random.default_rng(5); N=w_.shape[2]; k0=int(80/DT)
    dt=DT; F=np.eye(7); F[0,1]=dt; F[1,2]=dt; F[1,3]=dt; F=np.repeat(F[None],n,0); sg,Tg,q,sf,Tf=L.T; ag=np.exp(-dt/Tg); af=np.exp(-dt/Tf); F[:,5,5]=ag; F[:,6,6]=af
    Q=np.zeros((n,7,7)); Q[:,2,2]=QA**2*dt; Q[:,1,1]=(0.0005**2)*dt; Q[:,3,3]=1e-4**2*dt; Q[:,4,4]=np.maximum(q,1e-3)**2*dt; Q[:,5,5]=np.maximum(sg,.05)**2*(1-ag**2); Q[:,6,6]=sf**2*(1-af**2)
    P=np.zeros((n,7,7)); P[:,range(7),range(7)]=np.c_[np.ones(n),np.ones(n)*.25,np.ones(n)*.01,np.ones(n)*.04,np.ones(n)*400,np.maximum(sg,.05)**2,sf**2]
    ex=np.zeros((n,2,R,4)); ex[...,2]=.1*rg.standard_normal((n,2,R)); ex[...,3]=.2*rg.standard_normal((n,2,R)); xh=np.zeros((n,2,R,7)); out=[]; sig=[]; eb=None
    Ha=np.array([0,SL,0,1.,SL,SL,SL]); Hp=np.array([1.,0,0,0,0,0,0]); Hv=np.array([0,1.,0,0,0,0,0]); ins=name in('INS only','no drag at all'); never=name=='no drag at all'
    def upd(P,xh,H,y,r):
        PH=P@H; s=PH@H+r; K=PH/s[:,None]; inn=y-xh@H; return P-K[:,:,None]*PH[:,None,:],xh+inn[...,None]*K[:,None,None,:]
    for k in range(N):
        ex[...,0]+=ex[...,1]*dt; ex[...,1]+=(ex[...,2]+ex[...,3])*dt+.0005*np.sqrt(dt)*rg.standard_normal((n,2,R)); ex[...,2]+=QA*np.sqrt(dt)*rg.standard_normal((n,2,R))
        P=F@P@F.transpose(0,2,1)+Q; xh=np.einsum('nij,narj->nari',F,xh)
        nz=rg.standard_normal((n,2,R)); ng=rg.standard_normal((2,n,2,R))
        if not never and (k<k0 or not ins): P,xh=upd(P,xh,Ha,SL*(ex[...,1]+w_[:,:,k][:,:,None])+ex[...,3]+SA*nz,RF*SA**2)
        if k<k0 and k%4==0: P,xh=upd(P,xh,Hp,ex[...,0]+.5*ng[0],.25); P,xh=upd(P,xh,Hv,ex[...,1]+.05*ng[1],.0025)
        if k==k0: d=ex-xh[...,:4]; eb=(np.sqrt((d[...,3]**2).mean((1,2))),np.sqrt(((d[...,2]+d[...,3])**2).mean((1,2))),np.sqrt(P[:,3,3]))
        if k>=k0 and (k-k0)%5==4: out.append(ex[...,:2]-xh[...,:2]); sig.append(np.sqrt(P[:,0,0]))
    E=np.array(out); r=np.hypot(E[:,:,0,:,0],E[:,:,1,:,0]); v=np.hypot(E[:,:,0,:,1],E[:,:,1,:,1]); t=(np.arange(len(r))+1)*.25
    first=np.where((r>10).any(0),t[(r>10).argmax(0)],t[-1])*5
    for c in ('light','moderate','strong'): m=cls==c; BE.setdefault(c,(eb[0][m].mean(),eb[2][m].mean(),eb[1][m].mean()))
    return name,first,v,r,np.array(sig),t,dict(BE)
if __name__=='__main__':
    print('emulated observed wind: white part sn median',{c:round(np.median(sn[cls==c]),2) for c in ('light','moderate','strong')},'| flown sn',{c:round(np.median(e.law_sn[cls==c]),2) for c in ('light','moderate','strong')})
    for k in laws: print(f'law {k:11s}',{c:tuple(np.median(laws[k][cls==c],0).round(3)) for c in ('light','moderate','strong')})
    with ProcessPoolExecutor(4,max_tasks_per_child=1) as ex_: res=list(ex_.map(run,[('no drag at all',laws['flown']),('INS only',laws['flown'])]+list(laws.items())))
    j=[int(q*4)-1 for q in (5,12,16,20,25,30,45)]
    for name,first,v,r,sig,t,be in res:
        print(f'{name:14s} bias err/own sigma, accel sum err: '+' '.join('%.3f/%.3f %.3f'%be[c] for c in be)); print('              ',' | '.join(f"{c[:3]}: L20 med {np.median(first[cls==c]):4.0f} p5 {np.percentile(first[cls==c],5):4.0f} v rms "+' '.join(f'{np.sqrt((v[i][cls==c]**2).mean()):.2f}' for i in j)+f" err/sig20 {np.sqrt((r[79][cls==c]**2).mean()/2/(sig[79][cls==c]**2).mean()):.2f}" for c in ('light','moderate','strong')))
