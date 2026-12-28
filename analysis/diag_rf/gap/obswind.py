# dev half only: is the "wind" seen by the drag model real wind? observed wind = GNSS velocity - R [va; vbz], linear drag fitted on the whole log (offset, k per axis, slow wind per 60 s); then: does it move with the drone's own motion?
import sys,glob,os,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S=sys.argv[1]
def rot(q):
    q=q/np.linalg.norm(q,axis=0); w,x,y,z=q; return np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
def one(f):
    m=sio.loadmat(f); kg=m['kg'].ravel().astype(int); v=m['zv']; q=m['q']; acc=m['acc']; n=acc.shape[1]; R=rot(q); t=kg*.005
    ok=(kg>20)&(kg<n-21)&np.isfinite(v).all(0)&(t>60); j=np.where(ok)[0]
    if j.size<800: return None
    C=np.cumsum(np.hstack([np.zeros((3,1)),acc]),1); A=(C[:,kg[j]+20]-C[:,kg[j]-20])/40; R=R[:,:,j]; v=v[:,j]; t=t[j]; vb=np.einsum('jik,jk->ik',R,v)
    seg=((t-t[0])//60).astype(int); ns=seg.max()+1
    k=np.zeros(2); off=np.zeros(2)
    for a in (0,1):
        M=[np.ones(j.size),-vb[a]]
        for s in range(ns): M+=[(seg==s)*R[0,a],(seg==s)*R[1,a]]
        b,*_=np.linalg.lstsq(np.array(M).T,A[a],rcond=None); off[a],k[a]=b[0],b[1]
    if (k<.03).any(): return dict(log=os.path.basename(f)[:-4],bad=1)
    va=-(A[:2]-off[:,None])/k[:,None]; vbz=(v[2]-R[2,0]*va[0]-R[2,1]*va[1])/R[2,2]
    w=v[:2]-np.einsum('ijk,jk->ik',R[:2],np.vstack([va,vbz])); sp=np.hypot(*v[:2])
    # increments over 2 s and 10 s: total, and in quiet moments (velocity change < 0.5 m/s, heading change < 10 deg) against moving moments
    yaw=np.unwrap(np.arctan2(R[1,0],R[0,0])); o=dict(log=os.path.basename(f)[:-4],bad=0,k=k.mean(),n=j.size)
    for L,h in ((2,10),(10,50)):
        i=np.arange(0,j.size-h); i=i[(t[i+h]-t[i])<L+.3]; dw=w[:,i+h]-w[:,i]; dv=np.hypot(*(v[:2,i+h]-v[:2,i])); dy=np.abs(yaw[i+h]-yaw[i]); r=(dw**2).mean(0)
        qz=(dv<.5)&(dy<.17); mv=(dv>2)|(dy>.5); o[f's{L}']=np.sqrt(np.median(r)*1.0/.693) ; o[f'q{L}']=np.sqrt(np.median(r[qz])/.693) if qz.sum()>50 else np.nan; o[f'm{L}']=np.sqrt(np.median(r[mv])/.693) if mv.sum()>50 else np.nan; o[f'nq{L}']=qz.mean()
    # share of the observed wind's variance (60 s means removed) that the drone's own motion explains out of sample: predictors = NED velocity, body x axis dir, body velocity rotated (scale errors), odd/even 60 s blocks
    y=w.copy(); X=[]
    B=np.einsum('ijk,jk->ik',R[:2,:2],vb[:2]*np.array([[1],[0]])); B2=np.einsum('ijk,jk->ik',R[:2,:2],vb[:2]*np.array([[0],[1]])); Q=np.einsum('ijk,jk->ik',R[:2,:2],vb[:2]*np.abs(vb[:2]))
    cx=R[:2,0]; cy=R[:2,1]; vz=R[:2,2]*v[2]; T=R[:2,2]*(-A[2]-9.81)
    P=np.stack([B,B2,Q,cx,cy,vz,T,R[:2,2]])                          # (8, 2, n): one coefficient each for both components
    def dm(z): 
        z=z.copy()
        for s in range(ns): z[...,seg==s]-=z[...,seg==s].mean(-1,keepdims=True)
        return z
    y=dm(y); P=dm(P); res=np.zeros_like(y)
    for h in (0,1):
        tr=seg%2==h; te=~tr; M=P[:,:,tr].reshape(len(P),-1).T; b,*_=np.linalg.lstsq(M,y[:,tr].ravel(),rcond=None); res[:,te]=y[:,te]-np.tensordot(b,P[:,:,te],1)
    o['sdw']=y.std(); o['sdr']=res.std(); o['expl']=1-(res**2).mean()/(y**2).mean(); return o
if __name__=='__main__':
    with Pool(2) as P: r=[x for x in P.map(one,sorted(glob.glob(S+'/rfdev/all/*.mat'))) if x]
    d=pd.DataFrame(r); d.to_csv(S+'/gap/obswind.csv',index=False); print(len(d),'logs, unusable drag',int(d.bad.sum())); d=d[d.bad==0]
    print(d.drop(columns=['log','bad']).describe(percentiles=[.25,.5,.75]).round(2).loc[['25%','50%','75%']].to_string())
    for L in (2,10): z=d.dropna(subset=[f'q{L}',f'm{L}']); print(f'change over {L} s: moving / quiet, same log: median ratio {(z[f"m{L}"]/z[f"q{L}"]).median():.2f}, logs {len(z)}, share > 1: {(z[f"m{L}"]>z[f"q{L}"]).mean():.2f}')
