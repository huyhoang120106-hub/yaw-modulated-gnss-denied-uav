"""DEV logs: is there a drag signal at all? body x,y specific force minus the vehicle's own bias, against airspeed. a = off - k (v - w)_body, w constant per 60 s; heading/tilt/velocity from the vehicle, last 300 s before the cut."""
import glob,sys,numpy as np
from scipy.io import loadmat
O=[]
for f in sorted(glob.glob(sys.argv[1]+'/*.mat')):
    d=loadmat(f); kg=d['kg'].ravel().astype(int); q=d['q'].T; q=q/np.linalg.norm(q,axis=1,keepdims=True); v=d['zv']; acc=d['acc']; tl=d['t_last'].ravel(); c=float(d['cut'].ravel()[0]); n=acc.shape[1]
    j=np.where((tl<=c)&(kg>20)&(kg<n-21)&(tl>c-300)&np.isfinite(v).all(0))[0]
    w,x,y,z=q[j].T; R=np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
    C=np.cumsum(np.hstack([np.zeros((3,1)),acc]),1); A=(C[:,kg[j]+20]-C[:,kg[j]-20])/40; vb=np.einsum('jik,jk->ik',R,v[:,j]); seg=((tl[j]-tl[j[0]])//60).astype(int); r=[]
    for a in (0,1):                 # y = off - k vb + k w_b : w_b = R' w, linear in (off, k, k*w per 60 s)
        M=[np.ones(j.size),-vb[a]]
        for s in np.unique(seg): M+=[(seg==s)*R[0,a],(seg==s)*R[1,a]]
        M=np.array(M).T; b,*_=np.linalg.lstsq(M,A[a],rcond=None); e=A[a]-M@b; r+=[b[0],b[1],e.std(),A[a].std()]
    O.append((f.split('/')[-1][:8],r,np.hypot(*v[:2,j]).mean()))
for o in O:
    if o[0] in ('124abdd6','188ec1ea','24d76f77','40d06109','7d89126e','a6efa539'): print(o[0],'x: off %.2f k %.3f resid %.2f of std %.2f | y: off %.2f k %.3f resid %.2f of std %.2f'%tuple(o[1]),'| mean speed %.1f'%o[2])
X=np.array([o[1] for o in O]); print('all logs, quantiles 10 25 50 75 90'); 
for i,t in enumerate(['off x','k x','resid x','std x','off y','k y','resid y','std y']): print(t,np.percentile(X[:,i],[10,25,50,75,90]).round(3))
