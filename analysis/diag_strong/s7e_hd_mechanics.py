import sys,glob,numpy as np,scipy.io as io
S=sys.argv[1]; L=[]
for f in sorted(glob.glob(S+'/s7e/m/s7_e0p_def_hd_*.mat')):
    r=io.loadmat(f,squeeze_me=True,struct_as_record=False,variable_names=['r'])['r']; e=r.events
    if np.size(r.env.t)<5 or not r.entered: print('odd:',r.seed,'t_loss %.1f entered %s regained %s fallback %s resets %d, log samples %d, out %s'%(r.t_loss,r.entered,r.regained,e.fallback,r.hd.n_reset,np.size(r.env.t),r.out)); continue
    t=r.env.t+r.t_loss; ee=np.hypot(*r.env.ev[2:4]); ti=np.degrees(r.env.tilt)
    out=(t>r.t_loss)&(t<e.t_regain+3); g=(t>e.t_regain+20)&(t<e.t_entry-1); p=t>=e.t_entry; far=np.flatnonzero(p&(ee>25)); k=far[0] if len(far) else len(t)-1
    L.append((r.seed,r.hd.n_reset,e.fallback,e.t_regain-e.t_loss,ee[out].max(),ee[g].max(),ti[t<e.t_entry].max(),ti[p][:max(k-np.argmax(p),1)].max(),ti[p].max(),t[-1]-e.t_entry))
L=np.array(L,float); np.set_printoptions(suppress=True,linewidth=170,precision=2); print(len(L),'flights | with a yaw reset',int((L[:,1]>0).sum()),'| fallback',int(L[:,2].sum()))
for i,n in ((4,'max error in the short first outage, m'),(5,'max error with GNSS after it, m'),(6,'max tilt before the second loss, deg'),(7,'max tilt after it while the error is < 25 m'),(8,'max tilt in all')): print('  %-46s median %.2f, 95 %% %.2f, max %.2f'%((n,)+tuple(np.percentile(L[:,i],[50,95,100]))))
z=L[:,1]==0; print('max tilt in all: flights without a reset median %.1f max %.1f, with %.1f max %.1f'%(np.median(L[z,8]),L[z,8].max(),np.median(L[~z,8]),L[~z,8].max())); print('largest errors with GNSS:'); print(L[np.argsort(-L[:,5])[:4]])
