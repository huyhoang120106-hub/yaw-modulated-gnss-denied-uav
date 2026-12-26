"""Diagnosis on DEV logs only: how far does plain integration of the IMU drift in 20/40 s when it starts from the vehicle's own attitude and GNSS velocity, with the accelerometer offset of the 60 s before the cut?"""
import glob,sys,numpy as np
from scipy.io import loadmat
def rot(q):
    w,x,y,z=q; return np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
def ex(v):
    a=np.linalg.norm(v); K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K if a<1e-9 else np.eye(3)+np.sin(a)/a*K+(1-np.cos(a))/a**2*K@K
dt=.005; out=[]
for f in sorted(glob.glob(sys.argv[1]+'/*.mat'))[int(sys.argv[2])::int(sys.argv[3])]:
    d=loadmat(f); kg=d['kg'].ravel().astype(int); q=d['q'].T; q=q/np.linalg.norm(q,axis=1,keepdims=True); v=d['zv']; p=d['zg']; g=float(d['g'].ravel()[0]); acc=d['acc']; gy=d['gyro']; tl=d['t_last'].ravel(); c=float(d['cut'].ravel()[0])
    i0=np.where(tl<=c)[0][-1]; W=300; A=max(1,i0-W)
    # gyro offset: mean rotation-vector mismatch between gyro integration and the vehicle attitude over the last 60 s, by steps of 0.2 s
    bg=[];ba=[]
    Rk=[rot(x) for x in q[A:i0+1]]
    for n in range(len(Rk)-1):
        i=A+n; R=np.eye(3)
        for k in range(kg[i],kg[i+1]): R=R@ex(gy[:,k]*dt)
        E=(Rk[n].T@Rk[n+1])@R.T; bg.append(-np.array([E[2,1]-E[1,2],E[0,2]-E[2,0],E[1,0]-E[0,1]])/2/(dt*(kg[i+1]-kg[i])))
    bg=np.median(bg,0)
    for i in range(A+1,i0-1):
        a=(v[:,i+1]-v[:,i-1])/((kg[i+1]-kg[i-1])*dt); m=acc[:,kg[i]-40:kg[i]+40].mean(1); ba.append(m-Rk[i-A].T@(a-np.array([0,0,g])))
    ba=np.array(ba); b=np.nanmedian(ba,0); r=[]
    for use in (0,1):
        R=Rk[-1].copy(); V=v[:,i0].copy(); P=p[:,i0].copy(); e=[]; tilt=[]; j=i0
        for k in range(kg[i0],min(kg[i0]+8000,gy.shape[1])):
            fN=R@(acc[:,k]-b)+np.array([0,0,g]); P=P+V*dt+.5*fN*dt*dt; V=V+fN*dt; R=R@ex((gy[:,k]-bg*use)*dt)
            if j+1<kg.size and k+1==kg[j+1]:
                j+=1; e.append(np.hypot(*(P-p[:,j])[:2])); T=rot(q[j]); tilt.append(np.degrees(np.arccos(np.clip(R[:,2]@T[:,2],-1,1))))
        r+= [e[99] if len(e)>99 else np.nan,e[198] if len(e)>198 else np.nan,tilt[198] if len(tilt)>198 else np.nan]
    out.append(r); s=np.nanmedian(np.abs(ba-b),0)*1.48
    print(f.split('/')[-1][:8],'err20 err40 tilt40 raw gyro',np.round(r[:3],1),'| gyro offset removed',np.round(r[3:],1),'| bg deg/s',np.degrees(bg).round(2),'ba',b.round(2),'spread',s.round(2),flush=True)
