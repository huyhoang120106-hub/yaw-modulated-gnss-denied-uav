# L31 diagnosis (analysis/staged/env/L31_diag.md). env: L31_REPO, L31_FEATURES_DIR, L31_OUT (folder of the flight .mat / replay csv files; run from there).
import os
import scipy.io as sio, numpy as np, glob, sys
rows=[]
def load(f):
    r=sio.loadmat(f,squeeze_me=True,struct_as_record=False,variable_names=['r'])['r']; e=r.env
    te=float(r.events.t_entry)-float(r.t_loss)
    t=np.asarray(e.t); k=np.where(t>te)[0]
    Pp=np.asarray(e.Pp)[3:6,k]; ev=np.asarray(e.ev)[2:4,k]; d=np.asarray(e.d)[k]
    lam=np.array([np.linalg.eigvalsh([[p[0],p[1]],[p[1],p[2]]]).max() for p in Pp.T])
    return t[k]-te, d-d[0], np.linalg.norm(ev,axis=0), np.sqrt(5.991*lam), lam, ev, Pp
if __name__=='__main__':
    for f in sorted(glob.glob('out/l31_*.mat')):
        t,d,err,r95,lam,ev,Pp=load(f); nm=f.split('l31_')[1][:-4]
        print(nm, 'n',len(t))
        for T in (5,10,15,20,25,30,40,60,90):
            i=np.argmin(abs(t-T)); 
            P=np.array([[Pp[0,i],Pp[1,i]],[Pp[1,i],Pp[2,i]]]); nees=ev[:,i]@np.linalg.solve(P,ev[:,i])
            print(f'   t{T:3d} d {d[i]:6.1f} err {err[i]:5.1f} r95 {r95[i]:5.1f} nees {nees:6.2f}')
        ex=np.where(err>10)[0]; print('   first exit 10 m: t %.0f d %.0f r95 there %.1f c* %.2f'%((t[ex[0]],d[ex[0]],r95[ex[0]],10/r95[ex[0]]) if len(ex) else (np.nan,)*4))
