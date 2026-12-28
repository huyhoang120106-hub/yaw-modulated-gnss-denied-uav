# recorded simulated flights (dev block, 40): the same swaps; the reference run gets the true position and velocity as its GNSS after the entry
import sys,os,glob,numpy as np,pandas as pd,scipy.io as sio
S,root=sys.argv[1:3]; sys.path.insert(0,S+'/gap')
import port, numba as nb
from stage2 import CASES
@nb.njit(cache=True)
def flys(x,P,M,g,dn,ap,par,D1,D2,d0,Rg,Rv,Racc0,s2,an,Rh,sw,Xr,md,rs):
    n=M.shape[1]; X=np.zeros((n,40)); nan3=np.full(3,np.nan); PP=np.zeros((n,3))
    for k in range(n):
        ac=M[4:7,k]
        for a in range(2): dn[a]=an*dn[a]+(1-an)*(ac[a]-ap[a])**2/2
        ap[0]=ac[0]; ap[1]=ac[1]; ex=np.maximum(dn-s2,0.)
        if md==1: Ra=np.full(2,1e8)
        elif md==2: Ra=Racc0.copy()
        elif md==3: Ra=(Racc0+ex)*rs
        else: Ra=Racc0+ex
        x,P=port.step(x,P,M[1:4,k].copy(),ac.copy(),M[7,k],Rh,Ra,M[8,k],g[:3,k].copy(),g[3:,k].copy(),Rg,Rv,par,D1,D2,d0,True)
        if sw.any():
            z=Xr[k]
            if sw[0] or sw[1]:
                e=port.qlog(port.qmul(z[6:10],np.array([x[6],-x[7],-x[8],-x[9]])))
                if not sw[0]: e[0]=0.; e[1]=0.
                if not sw[1]: e[2]=0.
                qq=port.qmul(port.qexp(e),x[6:10]); x[6:10]=qq/np.sqrt((qq**2).sum())
                if sw[0]: P[6:8,:]=0.; P[:,6:8]=0.
                if sw[1]: P[8,:]=0.; P[:,8]=0.
            if sw[2]: x[10:13]=z[10:13]; P[9:12,:]=0.; P[:,9:12]=0.
            if sw[4]: x[13:16]=z[13:16]; P[12:15,:]=0.; P[:,12:15]=0.
            if sw[3]: x[18]=z[16]+z[18]-x[16]; x[19]=z[17]+z[19]-x[17]; P[15:20,:]=0.; P[:,15:20]=0.
        X[k]=x; PP[k,0]=P[0,0]; PP[k,1]=P[0,1]; PP[k,2]=P[1,1]
    return x,P,dn,ap,X,PP
def one(f):
    m=sio.loadmat(f,squeeze_me=True,struct_as_record=False); q=m['rec']; F=q.F0; e=F.em; M=np.ascontiguousarray(q.M.astype(float)); X=q.X.astype(float); A=lambda z,*s: np.ascontiguousarray(np.array(z,float)).reshape(*s)
    i=np.where(M[0]==q.k_entry)[0][0]+1; ge=int(e.gnss_every); G=np.vstack([M[9:12],M[12:15]]); T=np.full_like(G,np.nan); ts=lambda k: (lambda j: np.concatenate([X[1:4,j]+X[4:7,j]*(k-X[0,j])*e.dt,X[4:7,j]]))(np.where(X[0]<=k)[0][-1])
    for k in range(i,M.shape[1]):
        if M[0,k]%ge==0: T[:,k]=ts(M[0,k])
    dm=e.dm; par=np.concatenate([[e.g,e.dt,e.m,e.tau_h,e.tau_v,e.sig_h,e.sig_v,e.beta_tau],np.ones(3)*A(e.beta_sig,-1),[e.q_v,np.max(e.gyro_nd)],np.ones(3)*e.q_ba,np.ones(3)*e.q_bg,[e.q_wbar,e.q_wz,np.max(e.acc_nd),e.R_baro,e.jac_floor]])
    a=(par,A(dm.D1,3,3),A(dm.D2,3,3),A(dm.d0,3),np.diag(e.R_gnss).copy(),A(e.R_vel,3),np.ones(2)*A(e.R_acc0,-1),float(F.post.g.s_nom2),float(F.post.g.a_n),float(e.R_head)); z5=np.zeros(5,bool); Z=np.zeros((1,40))
    r=flys(A(F.x,40),A(F.P,39,39),M[:,:i],G[:,:i],A(F.post.dn,2).copy(),A(F.post.ap,2).copy(),*a,z5,Z,0,1.); M2=M[:,i:]; N=np.full((6,M2.shape[1]),np.nan)
    ref=flys(r[0].copy(),r[1].copy(),M2,T[:,i:],r[2].copy(),r[3].copy(),*a,z5,Z,0,1.); k40=8000-1; p=ts(M2[0,k40]); o=dict(file=os.path.basename(f),law_sig=e.sig_h,dnx=r[2][0],dny=r[2][1],R0=a[6][0],gnss_after=int(np.isfinite(G[0,i:]).sum())); p0=ts(M2[0,0]); o['e_cut']=np.hypot(*(r[0][:2]-p0[:2])); o['v_cut']=np.hypot(*(r[0][3:5]-p0[3:5]))
    tl=lambda A,B: np.array([port.qlog(port.qmul(x[6:10],np.array([y[6],-y[7],-y[8],-y[9]]))) for x,y in zip(A,B)])
    qt=lambda k: np.concatenate([np.zeros(6),X[7:11,np.where(X[0]<=k)[0][-1]]])
    for m in (1.,3.,10.,30.):
        p2=par.copy(); p2[12]*=m; aa=(p2,)+a[1:]
        r=flys(A(F.x,40),A(F.P,39,39),M[:,:i],G[:,:i],A(F.post.dn,2).copy(),A(F.post.ap,2).copy(),*aa,z5,Z,0,1.) if m!=1 else r
        q=flys(r[0].copy(),r[1].copy(),M2,N,r[2].copy(),r[3].copy(),*aa,z5,Z,0,1.); e=q[4][k40,:2]-p[:2]; c=q[5][k40]; C=np.array([[c[0],c[1]],[c[1],c[2]]]); o[f'e{m:.0f}']=np.hypot(*e); o[f'n{m:.0f}']=e@np.linalg.solve(C,e); o[f'l{m:.0f}']=np.log(np.linalg.det(C))
        if m==1:
            nd=flys(r[0].copy(),r[1].copy(),M2,N,r[2].copy(),r[3].copy(),*aa,z5,Z,1,1.)
            for sec in (10,20,40):
                k=sec*200-1; e2=tl([q[4][k]],[ref[4][k]])[0]; en=tl([nd[4][k]],[ref[4][k]])[0]; et=tl([q[4][k]],[qt(M2[0,k])])[0]; o[f'tilt{sec}']=np.degrees(np.hypot(*e2[:2])); o[f'gy{sec}']=np.degrees(np.hypot(*en[:2])); o[f'true{sec}']=np.degrees(np.hypot(*et[:2]))
            w=M2[1:4,:8000]; lp=w.reshape(3,-1,40).mean(2); o['rot']=np.degrees(np.abs(w[:2]).sum()*.005); o['rotlp']=np.degrees(np.abs(lp[:2]).sum()*.2); o['rotz']=np.degrees(np.abs(w[2]).sum()*.005); o['gyvib']=np.degrees(np.std(np.diff(w[:2],axis=1))/np.sqrt(2)); o['dbg']=np.degrees(np.hypot(*(ref[4][k40,13:15]-r[0][13:15]))); o['sth']=np.degrees(np.sqrt(r[1][6,6]+r[1][7,7])); o['sbg']=np.degrees(np.sqrt(r[1][12,12]+r[1][13,13]))
    return o
if __name__=='__main__':
    from multiprocessing import Pool
    fs=sorted(glob.glob(S+'/rec5/m/*.mat'))
    with Pool(int(sys.argv[3])) as P: d=pd.DataFrame(P.map(one,fs))
    d.to_csv(S+'/gap/tilt_sim.csv',index=False); print(len(d),'gnss after entry',d.gnss_after.max()); print(d.drop(columns='file').median(numeric_only=True).round(2).to_string())
