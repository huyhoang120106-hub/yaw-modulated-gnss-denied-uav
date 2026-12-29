# dev half only. Can a drone learn its own gyro errors (bias, scale and cross-axis, sensitivity to acceleration) from the flight BEFORE the cut and so keep its tilt right AFTER it?
# error of a gyro-only attitude over a window, against the GNSS-aided attitude, is linear in the parameters; fitted by ridge on windows before the cut, judged on the 40 s after it
import sys,os,glob,numpy as np,pandas as pd,scipy.io as sio,numba as nb
from multiprocessing import Pool
S=sys.argv[1]; sys.path.insert(0,S+'/gap'); import port
WIN=20.
@nb.njit(cache=True)
def win(g,a,k0,k1,R0,b):
    # gyro-only attitude from R0 and, for every parameter, the NED rotation error it would cause: 3 bias, 9 scale/cross, 9 acceleration, 3 |w|
    R=R0.copy(); F=np.zeros((3,24)); dt=.005
    for k in range(k0,k1):
        w=g[:,k]-b; q=port.qexp(w*dt); R=R@port.q2R(q); f=a[:,k]
        for i in range(3):
            c=R[:,i]*dt; F[:,i]+=c
            for j in range(3): F[:,3+3*i+j]+=c*w[j]; F[:,12+3*i+j]+=c*f[j]
            F[:,21+i]+=c*np.sqrt((w*w).sum())
    return R,F
def lg(R):                                            # rotation vector of a small rotation
    return .5*np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]])
MOD=dict(bias=list(range(3)),scale=list(range(12)),scale_acc=list(range(21)),all=list(range(24)))
PRI=np.r_[np.full(3,np.radians(.05)),np.full(9,.01),np.full(9,np.radians(.1)/9.81),np.full(3,.01)]      # prior sd: bias 0.05 deg/s, scale 1 %, 0.1 deg/s per g, 1 %
def one(l):
    m=sio.loadmat(f'{S}/rfdev/all/{l}.mat',variable_names=['gyro','acc']); g=np.ascontiguousarray(m['gyro'].astype(float)); a=np.ascontiguousarray(m['acc'].astype(float)); z=sio.loadmat(f'{S}/gap/al/{l}.mat'); k=z['kx'].ravel(); ok=np.isfinite(k); k=k[ok].astype(int); R=z['Rx'][:,ok].reshape(3,3,-1,order='F'); at={x:i for i,x in enumerate(k)}; out=[]
    b0=g[:,2000:].mean(1)*0; W=int(WIN*200)
    for c,kc in enumerate(z['kc'].ravel().astype(int)):
        if kc+8000 not in at: continue
        rows=[]
        for s in range(kc-W,6000,-W):                  # windows before the cut only
            if s not in at or s+W not in at: continue
            Rg,F=win(g,a,s,s+W,np.ascontiguousarray(R[:,:,at[s]]),b0); e=lg(R[:,:,at[s+W]]@Rg.T); rows.append((e,F)) if np.linalg.norm(e)<.6 else None
        if len(rows)<8: continue
        y=np.concatenate([e[:2] for e,_ in rows]); X=np.concatenate([F[:2] for _,F in rows]); sg=np.radians(.3); o=dict(log_id=l,c=c,nw=len(rows)); Rg,F=win(g,a,kc,kc+8000,np.ascontiguousarray(R[:,:,at[kc]]),b0); e=lg(R[:,:,at[kc+8000]]@Rg.T); Rg2,F2=win(g,a,kc,kc+4000,np.ascontiguousarray(R[:,:,at[kc]]),b0); e2=lg(R[:,:,at[kc+4000]]@Rg2.T)
        for nm,q in MOD.items():
            A=X[:,q]/sg; H=A.T@A+np.diag(1/PRI[q]**2); th=np.linalg.solve(H,A.T@(y/sg))
            for it in range(5):                        # robust weights
                r=(y-X[:,q]@th)/sg; w=1/np.maximum(1,np.abs(r)/2); H=(A*w[:,None]).T@A+np.diag(1/PRI[q]**2); th=np.linalg.solve(H,(A*w[:,None]).T@(y/sg))
            o[nm]=np.degrees(np.hypot(*(e[:2]-F[:2][:,q]@th))); o[nm+'20']=np.degrees(np.hypot(*(e2[:2]-F2[:2][:,q]@th)))
            A=np.vstack([X[:,q],F[:2][:,q],F2[:2][:,q]])/sg; yy=np.r_[y,e[:2],e2[:2]]/sg; th=np.linalg.solve(A.T@A+np.diag(1/PRI[q]**2),A.T@yy); o['h_'+nm]=np.degrees(np.hypot(*(e[:2]-F[:2][:,q]@th)))      # fit that also saw the outage: how much the model could explain at best
        out.append(o)
    return out
if __name__=='__main__':
    ls=sorted(x[:-4] for x in os.listdir(S+'/gap/al'))
    with Pool(4) as P: d=pd.DataFrame([x for y in P.imap_unordered(one,ls) for x in y])
    c=pd.read_csv(S+'/gap/real_clean.csv'); c['c']=c.sort_values('cut').groupby('log_id').cumcount(); d.to_csv(S+'/gap/learnimu.csv',index=False); print(len(d),'outages',d.log_id.nunique(),'logs')
    for nm in MOD: print(f"{nm:10s} tilt error of the gyro alone, deg: 20 s median {d[nm+'20'].median():.2f}, 90 % {d[nm+'20'].quantile(.9):.2f} | 40 s median {d[nm].median():.2f}, 90 % {d[nm].quantile(.9):.2f} | better than bias only in {100*(d[nm]<d.bias).mean():.0f} % | fit that also saw the outage: median {d['h_'+nm].median():.2f}")
