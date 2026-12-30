# dev half only: which motion terms explain the observed wind? each group added alone to the static one, out of sample over alternate 60 s blocks; predictors are high-passed like the target (30 s block means removed)
import sys,glob,os,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S=sys.argv[1]; sys.path.insert(0,S+'/gap')
def rot(q):
    q=q/np.linalg.norm(q,axis=0); w,x,y,z=q; return np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
def one(f):
    m=sio.loadmat(f); kg=m['kg'].ravel().astype(int); v=m['zv']; acc=m['acc']; gy=m['gyro']; n=acc.shape[1]; R=rot(m['q']); t=kg*.005
    ok=(kg>40)&(kg<n-41)&np.isfinite(v).all(0)&(t>60); j=np.where(ok)[0]; j=j[(j>1)&(j<len(kg)-2)]
    if j.size<800: return None
    C=np.cumsum(np.hstack([np.zeros((3,1)),acc]),1); G=np.cumsum(np.hstack([np.zeros((3,1)),gy]),1); A=(C[:,kg[j]+20]-C[:,kg[j]-20])/40; om=(G[:,kg[j]+20]-G[:,kg[j]-20])/40
    av=(v[:,j+1]-v[:,j-1])/.4; R=R[:,:,j]; v=v[:,j]; t=t[j]; vb=np.einsum('jik,jk->ik',R,v); seg=((t-t[0])//30).astype(int); ns=seg.max()+1; ha=(seg//2)%2
    if not np.isfinite(av).all(): g=np.isfinite(av).all(0); av=np.where(np.isfinite(av),av,0)
    k=np.zeros(2)
    for a in (0,1):
        M=[np.ones(j.size),-vb[a]]
        for s in range(ns): M+=[(seg==s)*R[0,a],(seg==s)*R[1,a]]
        b,*_=np.linalg.lstsq(np.array(M).T,A[a],rcond=None); k[a]=b[1]
    if (k<.03).any(): return None
    # work in the measurement: y = accelerometer x,y ; base = offset + drag on ground velocity + 30 s wind ; what is left = gusts/k or model error
    abar=np.einsum('jik,jk->ik',R,av); T=-A[2]; z=np.zeros_like(T); vz=v[2]; vn=np.sqrt((vb**2).sum(0)); vbz=vb[2]
    out=dict(log=os.path.basename(f)[:-4],k=k.mean())
    groups=dict(static=lambda a:[vb[a]*vn,vb[1-a]],thrust=lambda a:[(T-T.mean()),vb[a]*(T-T.mean())],delay=lambda a:[abar[a]],rates=lambda a:[om[0],om[1],om[2],om[2]**2],vertical=lambda a:[vbz,vz])
    def fit(names):
        ss=s0=0
        for a in (0,1):
            X=[np.ones(j.size),vb[a]]+[c for nm in names for c in groups[nm](a)]; X=np.array(X); W=np.array([R[0,a],R[1,a]])
            for h in (0,1):
                # wind per 30 s block projected out inside each block (both halves), coefficients from one half
                def proj(Z,s): i=seg==s; Q,_=np.linalg.qr(W[:,i].T); return Z[...,i]-(Z[...,i]@Q)@Q.T
                tr=[s for s in range(ns) if (s//2)%2==h and (seg==s).sum()>20]; te=[s for s in range(ns) if (s//2)%2!=h and (seg==s).sum()>20]
                if not tr or not te: return np.nan
                Xt=np.hstack([proj(X,s) for s in tr]); yt=np.hstack([proj(A[a],s) for s in tr]); b,*_=np.linalg.lstsq(Xt.T,yt,rcond=1e-8)
                e=np.hstack([proj(A[a]-b@X,s) for s in te]); ss+=(e**2).sum()
        return ss
    b0=fit([])
    for nm in groups: out[nm]=1-fit([nm])/b0
    out['all']=1-fit(list(groups))/b0; out['rms_w']=np.sqrt(b0/2/j.size)/k.mean(); return out
if __name__=='__main__':
    with Pool(4) as P: d=pd.DataFrame([x for x in P.map(one,sorted(glob.glob(S+'/rfdev/all/*.mat'))) if x])
    d.to_csv(S+'/gap/motion.csv',index=False); print(len(d)); print((100*d.drop(columns=['log','k','rms_w'])).describe(percentiles=[.25,.5,.75]).round(0).loc[['25%','50%','75%']].to_string()); print('left in the wind, m/s rms',d.rms_w.median().round(2))
