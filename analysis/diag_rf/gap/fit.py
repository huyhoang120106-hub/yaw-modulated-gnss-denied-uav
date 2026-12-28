# port of rf_vehicle + e3_dragfit_sm (normal equations built sample by sample)
import sys,os,numpy as np,numba as nb,scipy.io as sio
from multiprocessing import Pool
S=sys.argv[1]
@nb.njit(cache=True)
def cost(th,U,R,A,blk,K,form,sw,use,sa,ep,want):
    nc=4 if form==2 else 2; n=blk.size; p=th.size; H=np.zeros((p,p)) if want else np.zeros((1,1)); g=np.zeros(p); f=0.; h=0.; Ji=np.zeros(6); id=np.zeros(6,np.int64)
    for j in range(n):
        kw=nc+2+2*blk[j]; u0=U[0,j]-th[kw]; u1=U[1,j]-th[kw+1]; u2=U[2,j]; v=np.empty(3)
        for i in range(3): v[i]=R[0,i,j]*u0+R[1,i,j]*u1+R[2,i,j]*u2
        s=np.sqrt(v[0]**2+v[1]**2+v[2]**2)+ep
        for i in range(2):
            c1=np.exp(th[i]); 
            if form==0: pr=-c1*v[i]
            elif form==1: pr=-c1*s*v[i]
            else: c2=np.exp(th[2+i]); pr=-(c1*v[i]+c2*s*v[i])
            e=(A[i,j]-pr-th[nc+i])/sa[i]
            if not use[j]: h+=(e*sa[i])**2; continue
            f+=e*e
            if not want: continue
            # d e / d w_a = (dpdv . Rt - ...) : pred depends on v through w ; dv_i/dw_a = -R[a,i]
            m=0
            if form==0: Ji[0]=c1*v[i]/sa[i]; id[0]=i; m=1; L,Q=c1,0.
            elif form==1: Ji[0]=c1*s*v[i]/sa[i]; id[0]=i; m=1; L,Q=0.,c1
            else: Ji[0]=c1*v[i]/sa[i]; Ji[1]=c2*s*v[i]/sa[i]; id[0]=i; id[1]=2+i; m=2; L,Q=c1,c2
            Ji[m]=-1/sa[i]; id[m]=nc+i; m+=1
            for a in range(2):
                dv=-R[a,i,j]; ds=-(v[0]*R[a,0,j]+v[1]*R[a,1,j]+v[2]*R[a,2,j])/s; dp=-(L*dv+Q*(s*dv+ds*v[i])); Ji[m]=-dp/sa[i]; id[m]=kw+a; m+=1
            for a in range(m):
                g[id[a]]+=Ji[a]*e
                for b in range(m): H[id[a],id[b]]+=Ji[a]*Ji[b]
    for k in range(K-1):
        for a in range(2):
            i=nc+2+2*k+a; d=(th[i+2]-th[i])/sw; f+=d*d
            if want: w=1/sw; g[i]-=w*d; g[i+2]+=w*d; H[i,i]+=w*w; H[i+2,i+2]+=w*w; H[i,i+2]-=w*w; H[i+2,i]-=w*w
    return f,H,g,h
def lm(th,*a):
    lam=1e-2; f,H,g,h=cost(th,*a,True); I=np.arange(th.size)
    for it in range(25):
        ok=False
        while lam<1e8:
            M=H.copy(); M[I,I]+=lam*(H[I,I]+1e-9); t=th-np.linalg.solve(M,g); f2=cost(t,*a,False)[0]
            if f2<f: th=t; lam/=3; ok=True; break
            lam*=4
        if not ok: return th
        f1,H,g,h=cost(th,*a,True)
        if abs(f-f1)<1e-8*f: return th
        f=f1
    return th
def fit(U,R,A,t,law,sa):
    n=t.size; bad=dict(ok=False,form='',c=np.full(2,np.nan),b=np.zeros(2),sig_rel=np.full(2,np.nan))
    if n<100: return bad
    tt=t-t[0]; blk=np.minimum(np.floor(tt/2),np.floor(tt[-1]/2)).astype(np.int64); K=blk.max()+1; sw=max(np.sqrt(2*law[0]**2*(1-np.exp(-2/law[1]))+law[2]**2*2),.05); ia=(np.arange(n)//25)%2==0; c0=[[.35,.35],[.04,.04],[.35,.35,.04,.04]]; eff=lambda th,q: np.exp(th[:2]) if q==0 else np.exp(th[:2])*5 if q==1 else np.exp(th[:2])+np.exp(th[2:4])*5
    rh=[]; ce=[]
    for q in range(3):
        s=np.concatenate([np.log(c0[q]),np.zeros(2+2*K)]); r=[]; c=[]
        for use in (ia,~ia):
            th=lm(s,U,R,A,blk,K,q,sw,use,sa,1e-9); r.append(np.sqrt(cost(th,U,R,A,blk,K,q,1.,use,np.ones(2),1e-9,False)[3]/2/(~use).sum())); c.append(eff(th,q))
        rh.append(np.mean(r)); ce.append(c)
    q=int(np.argmin(rh)); 
    if not np.isfinite(rh[q]): return bad
    th=lm(np.concatenate([np.log(c0[q]),np.zeros(2+2*K)]),U,R,A,blk,K,q,sw,np.ones(n,bool),sa,1e-9); nc=4 if q==2 else 2; c=np.exp(th[:nc])
    return dict(ok=True,form='LQM'[q],c=c if q<2 else np.array([[c[0],c[2]],[c[1],c[3]]]),b=th[nc:nc+2],sig_rel=np.maximum(np.abs(ce[q][0]-ce[q][1])/2/eff(th,q),.02))
def one(l):
    from run1 import Log
    L=Log(l); a=sio.loadmat(f'{S}/gap/al/{l}.mat'); V={}; nd=np.max(L.M.e2cm5.acc_nd)
    for c in range(len(L.cut)):
        for s,cut,ke in (('',L.cut[c],a['kc'].ravel()[c]+40),('x',L.cut[c]+40,a['kc'].ravel()[c]+8040)):
            k=a['k'+s].ravel(); m=k<=ke; k=k[m].astype(int); Ra=a['R'+s][:,m]; ba=a['ba'+s][:,m]; dn=a['dn'+s][:,m]; n=k.size-1; i=L.ig[k[:n]]
            A=np.array([L.acc[:2,20+40*z:60+40*z].mean(1) for z in range(n)]).T; U=L.zv[:,i]; t=k[:n]*.005; ok=(L.tl[i]+.1<=cut)&np.isfinite(U).all(0)&np.isfinite(Ra[:,:n]).all(0)&(t>=max(30,cut-600)); j=np.where(ok)[0]; b=ba[:,j[-1]]; sa=np.sqrt(np.maximum(dn[:,j[-1]],nd**2/.005)/40)
            z=fit(np.ascontiguousarray(U[:,ok]),np.ascontiguousarray(Ra[:,:n][:,ok].reshape(3,3,-1,order='F')),np.ascontiguousarray(A[:,ok]-b[:,None]),t[ok],(.7495,7.4598,.05831),sa); g=z['ok'] and np.isfinite(np.concatenate([z['c'].ravel(),z['sig_rel'],z['b']])).all()
            V[('x' if s else 'c')+str(c+1)]=dict(ok=g,form=z['form'],c=z['c'],sig_rel=z['sig_rel'],off=z['b'] if g else np.zeros(2),ba=b)
    sio.savemat(f'{S}/gap/vehp/{l}.mat',dict(V=V)); return l
if __name__=='__main__':
    sys.path.insert(0,S+'/gap'); ls=sorted(x[:-4] for x in os.listdir(S+'/gap/veh')) if sys.argv[2]=='check' else sorted(x[:-4] for x in os.listdir(S+'/gap/al')); ls=[l for l in ls if not os.path.exists(f'{S}/gap/vehp/{l}.mat')]
    with Pool(4) as P:
        for i,l in enumerate(P.imap_unordered(one,ls)):
            if sys.argv[2]=='check' or i%30==0: print(i,l[:8],flush=True)
    if sys.argv[2]=='check':
        for f in os.listdir(S+'/gap/veh'):
            p=[sio.loadmat(f'{S}/gap/{d}/{f}',squeeze_me=True,struct_as_record=False)['V'] for d in ('veh','vehp')]
            for k in p[0]._fieldnames: a,b=getattr(p[0],k),getattr(p[1],k); print(f[:6],k,a.form,b.form,np.round(np.ravel(a.c),4),np.round(np.ravel(b.c),4),'off',np.round(a.off,3),np.round(b.off,3),'sig',np.round(a.sig_rel,3),np.round(b.sig_rel,3))
