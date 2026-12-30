"""DEV logs, before the cut: how noisy are the real barometer and GNSS, against each other and against the integrated IMU."""
import glob,sys,numpy as np
from scipy.io import loadmat
B=[]
for f in sorted(glob.glob(sys.argv[1]+'/*.mat')):
    d=loadmat(f); kb=d['kb'].ravel().astype(int); zb=d['zb'].ravel(); kg=d['kg'].ravel().astype(int); h=-d['zg'][2]; vz=-d['zv'][2]; c=float(d['cut'].ravel()[0]); q=d['q'].T; q=q/np.linalg.norm(q,axis=1,keepdims=True); acc=d['acc']; v=d['zv']; g=float(d['g'].ravel()[0]); n=acc.shape[1]; good=np.isfinite(h)&np.isfinite(vz)&np.isfinite(v).all(0); h=np.interp(kg,kg[good],h[good]); vz=np.interp(kg,kg[good],vz[good])
    m=kb*.005<=c; kb=kb[m]; zb=zb[m]; hi=np.interp(kb,kg,h); r=zb-hi; r-=np.nanmedian(r); i=np.cumsum(np.r_[0,np.diff(kg)*.005*(vz[1:]+vz[:-1])/2]); hv=np.interp(kb,kg,i)
    step=np.diff(zb)-np.diff(hv)                                   # one baro interval minus the climb from the GNSS vertical speed
    L=25; e=zb-hv; hf=e[L:-L]-np.array([np.median(e[k-L:k+L+1]) for k in range(L,e.size-L)]) # about a 10 s running median
    ok=(kg*.005<=c); j=np.where(ok[:-1])[0]; j=j[(kg[j]>=1)&(kg[j]+40<n)&(np.diff(kg)[j]==40)]
    C=np.cumsum(np.hstack([np.zeros((3,1)),acc]),1); w,x,y,z=((q[j]+q[j+1])/2).T; R=np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
    dv=np.einsum('ijk,jk->ik',R,(C[:,kg[j]+40]-C[:,kg[j]])*.005)+np.array([[0],[0],[g*.2]]); ev=v[:,j+1]-v[:,j]-dv; ev=ev[:,np.isfinite(ev).all(0)]; ev-=np.median(ev,1,keepdims=True); sv=1.4826*np.median(np.abs(ev),1)/np.sqrt(2)
    B.append((f.split('/')[-1][:8],step.std(),np.abs(step).max(),hf.std(),np.abs(hf).max(),r.std(),sv[0],sv[1],sv[2]))
X=np.array([b[1:] for b in B]); print(len(B),'logs; quantiles 10 25 50 75 90 100')
for i,t in enumerate(['baro step std m','baro step max m','baro about 10 s median, std m','same, max m','baro - GNSS height std m','GNSS dv noise n m/s','e','d']): print('%-32s'%t,np.nanpercentile(X[:,i],[10,25,50,75,90,100]).round(3))
