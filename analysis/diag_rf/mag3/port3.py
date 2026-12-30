# numba port of the replay chain for E2 v5 / its constant-law twin (rf_fly + rf_step + e3g_pre + e5x_step), for diagnosis only; error states 0-based: p0:3 v3:6 th6:9 ba9:12 bg12:15 wbar15:17 wg17:20 beta20:23 bb23 s24 c25:27 kd27:30 Sa30:34 Sg34:38 wz38
import numpy as np, numba as nb
N=39
@nb.njit(cache=True)
def q2R(q):
    w,x,y,z=q; return np.array([[w*w+x*x-y*y-z*z,2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),w*w-x*x+y*y-z*z,2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),w*w-x*x-y*y+z*z]])
@nb.njit(cache=True)
def qmul(a,b): return np.array([a[0]*b[0]-a[1]*b[1]-a[2]*b[2]-a[3]*b[3],a[0]*b[1]+b[0]*a[1]+a[2]*b[3]-a[3]*b[2],a[0]*b[2]+b[0]*a[2]+a[3]*b[1]-a[1]*b[3],a[0]*b[3]+b[0]*a[3]+a[1]*b[2]-a[2]*b[1]])
@nb.njit(cache=True)
def qexp(t):
    a=np.sqrt(t[0]**2+t[1]**2+t[2]**2)
    if a<1e-12: return np.array([1.,t[0]/2,t[1]/2,t[2]/2])
    s=np.sin(a/2)/a; return np.array([np.cos(a/2),s*t[0],s*t[1],s*t[2]])
@nb.njit(cache=True)
def qlog(q):
    if q[0]<0: q=-q
    n=np.sqrt(q[1]**2+q[2]**2+q[3]**2)
    if n<1e-12: return 2*q[1:].copy()
    return 2*np.arctan2(n,q[0])/n*q[1:]
@nb.njit(cache=True)
def skew(a): return np.array([[0,-a[2],a[1]],[a[2],0,-a[0]],[-a[1],a[0],0.]])
# par: 0 g,1 dt,2 m,3 tau_h,4 tau_v,5 sig_h,6 sig_v,7 beta_tau,8-10 beta_sig,11 q_v,12 gyro_nd,13-15 q_ba,16-18 q_bg,19 q_wbar,20 q_wz,21 acc_nd,22 R_baro,23 jf
@nb.njit(cache=True)
def step(x,P,gyro,acc,head,Rhead,Racc,zb,zg,zv,Rg,Rv,par,D1,D2,d0,useh,m3,mA,mb,mR,Bn):
    g,dt,m=par[0],par[1],par[2]; q=x[6:10]; r=x[10:40]; R=q2R(q); ba=r[0:3]; bg=r[3:6]; s=r[15]; cc=r[16:18]; Sa=r[21:25]; Sg=r[25:29]
    wz=(gyro[2]-bg[2])/(1+s); u0=gyro[0]-bg[0]-cc[0]*wz; u1=gyro[1]-bg[1]-cc[1]*wz
    om=np.array([u0-(Sg[0]*u0+Sg[1]*u1),u1-(Sg[2]*u0+Sg[3]*u1),wz]); a0=acc[0]-ba[0]; a1=acc[1]-ba[1]
    fb=np.array([a0-(Sa[0]*a0+Sa[1]*a1),a1-(Sa[2]*a0+Sa[3]*a1),acc[2]-ba[2]]); Rf=R@fb
    F=np.zeros((N,N))
    for i in range(3): F[i,3+i]=1.
    F[3:6,6:9]=-skew(Rf); M=np.array([[-(1-Sa[0]),Sa[1],0.],[Sa[2],-(1-Sa[3]),0.],[0.,0.,-1.]]); F[3:6,9:12]=R@M
    F[3:6,30:34]=R@np.array([[-a0,-a1,0.,0.],[0.,0.,-a0,-a1],[0.,0.,0.,0.]])
    Ms=np.array([[1-Sg[0],-Sg[1]],[-Sg[2],1-Sg[3]]]); k1=1/(1+s); Mc=Ms@cc
    B=np.zeros((3,3)); B[:2,:2]=-Ms; B[0,2]=Mc[0]*k1; B[1,2]=Mc[1]*k1; B[2,2]=-k1; F[6:9,12:15]=R@B
    F[6:9,24]=R@np.array([Mc[0]*wz*k1,Mc[1]*wz*k1,-wz*k1]); C=np.zeros((3,2)); C[:2,:]=-Ms*wz; F[6:9,25:27]=R@C
    F[6:9,34:38]=R@np.array([[-u0,-u1,0.,0.],[0.,0.,-u0,-u1],[0.,0.,0.,0.]])
    tw=np.array([par[3],par[3],par[4]]); sw=np.array([par[5],par[5],par[6]])
    for i in range(3): F[17+i,17+i]=-1/tw[i]; F[20+i,20+i]=-1/par[7]
    a=Rf.copy(); a[2]+=g; ag=np.exp(-dt/tw); ab=np.exp(-dt/par[7]); Phi=F*dt
    for i in range(N): Phi[i,i]+=1.
    x=x.copy(); x[0:3]+=x[3:6]*dt+.5*a*dt*dt; x[3:6]+=a*dt; x[6:10]=qmul(q,qexp(om*dt)); x[18:21]=ag*x[18:21]; x[21:24]=ab*x[21:24]
    P=Phi@P@Phi.T
    for i in range(3):
        P[3+i,3+i]+=par[11]**2*dt+par[21]**2*dt; P[6+i,6+i]+=par[12]**2*dt; P[9+i,9+i]+=par[13+i]**2*dt; P[12+i,12+i]+=par[16+i]**2*dt
        P[17+i,17+i]+=sw[i]**2*(1-ag[i]**2); P[20+i,20+i]+=par[8+i]**2*(1-ab**2)
    for i in range(2): P[15+i,15+i]+=par[19]**2*dt
    P[38,38]+=par[20]**2*dt
    # measurements
    r=x[10:40]; R=q2R(x[6:10]); kd=r[18:21]; w3=np.array([r[6]+r[8],r[7]+r[9],x[39]+r[10]]); vr=x[3:6]-w3; vb=R.T@vr; nv=np.sqrt(vb@vb); K=np.diag(kd); D1k=D1@K; D2k=D2@K
    fd=-(d0+D1k@vb+nv*(D2k@vb))
    if nv>par[23]: Ab=-(D1k+D2k@(nv*np.eye(3)+np.outer(vb,vb)/nv))
    else: Ab=-D1k
    Fkd=-(D1+nv*D2)@np.diag(vb); f2=fd[:2]/m; Sa=r[21:25]; Msa=np.array([[1+Sa[0],Sa[1]],[Sa[2],1+Sa[3]]]); Ga=Msa@Ab[:2,:].copy()@R.T/m
    use3=np.isfinite(m3[0]); nz=2+(1 if useh else 0)+(3 if use3 else 0)+(1 if np.isfinite(zb) else 0)+(6 if np.isfinite(zg[0]) else 0); H=np.zeros((nz,N)); nu=np.zeros(nz); Rm=np.zeros((nz,nz))
    H[:2,3:6]=Ga; H[:2,6:9]=Ga@skew(vr); H[:2,15:17]=-Ga[:,:2]; H[:2,38]=-Ga[:,2]; H[:2,17:20]=-Ga; H[0,9]=1.; H[1,10]=1.; H[0,30]=f2[0]; H[0,31]=f2[1]; H[1,32]=f2[0]; H[1,33]=f2[1]
    h=Msa@f2; nu[0]=acc[0]-h[0]-r[0]; nu[1]=acc[1]-h[1]-r[1]; Hk=Msa@Fkd[:2,:].copy()/m; Rm[:2,:2]=Hk@P[27:30,27:30].copy()@Hk.T; Rm[0,0]+=Racc[0]; Rm[1,1]+=Racc[1]; i=2
    if useh:
        u=R[:,0]; dn=u[0]**2+u[1]**2; H[i,6]=-u[0]*u[2]/dn; H[i,7]=-u[1]*u[2]/dn; H[i,8]=1.; d=head-np.arctan2(u[1],u[0]); nu[i]=(d+np.pi)%(2*np.pi)-np.pi; Rm[i,i]=Rhead; i+=1
    if use3:                                               # field in the body frame: mA R' B + mb; d/dtheta = mA R' [B]x (global attitude error)
        Hm=mA@R.T@skew(Bn); z3=mA@(R.T@Bn)+mb
        for j in range(3):
            H[i+j,6:9]=Hm[j]; nu[i+j]=m3[j]-z3[j]
            for l in range(3): Rm[i+j,i+l]=mR[j,l]
        i+=3
    if np.isfinite(zb): H[i,2]=-1.; H[i,23]=1.; nu[i]=zb-(-x[2]+r[14]); Rm[i,i]=par[22]; i+=1
    if np.isfinite(zg[0]):
        for j in range(3): H[i+j,j]=1.; H[i+j,20+j]=1.; nu[i+j]=zg[j]-x[j]-r[11+j]; Rm[i+j,i+j]=Rg[j]; H[i+3+j,3+j]=1.; nu[i+3+j]=zv[j]-x[3+j]; Rm[i+3+j,i+3+j]=Rv[j]
    PH=P@H.T; Kg=np.linalg.solve((H@PH+Rm).T,PH.T).T; Kg=np.ascontiguousarray(Kg); Kg[27:38,:]=0.
    dx=Kg@nu; I=-Kg@H
    for i in range(N): I[i,i]+=1.
    P=I@P@I.T+Kg@Rm@Kg.T; P=(P+P.T)/2
    x[0:6]+=dx[0:6]; qq=qmul(qexp(dx[6:9]),x[6:10]); x[6:10]=qq/np.sqrt((qq**2).sum()); x[10:39]+=dx[9:38]; x[39]+=dx[38]; return x,P
@nb.njit(cache=True)
def yawrate(R,w): b=R@w; return b[2]-R[2,0]*(R[0,0]*b[0]+R[1,0]*b[1])/(R[0,0]**2+R[1,0]**2)
# sw (oracle swaps after the cut, from the reference run Xr at each step): 0 tilt, 1 heading, 2 accelerometer bias, 3 horizontal wind, 4 gyro bias; mode of the drag measurement md: 0 as flown, 1 no weight, 2 R_acc0 only, 3 scaled by rs
@nb.njit(cache=True)
def fly(x,P,k0,k1,cut,gyro,acc,ig,ib,im,zg,zv,zb,zm,tl,par,D1,D2,d0,Rg,Rv,Racc0,s2,an,Rh,decl,st,sw,Xr,md,rs,keepx,on3,mA,mb,mc,mR,Bn,tz):
    dt=par[1]; head,dn,ap=st[0],st[1:3].copy(),st[3:5].copy(); n=(k1-k0)//40+2; E=np.full((n,8),np.nan); RR=np.full((n,9),np.nan); KK=np.full((n,6),np.nan); X=np.zeros((k1-k0 if keepx else 1,40)); nan3=np.full(3,np.nan); j=0
    for k in range(k0+1,k1+1):
        gy=gyro[:,k-1]; ac=acc[:,k-1]; R=q2R(x[6:10]); head+=dt*yawrate(R,gy-x[13:16]); fresh=im[k]>=0
        if fresh:
            y=np.arctan2(R[1,0],R[0,0]); T=np.array([[np.cos(y),np.sin(y),0.],[-np.sin(y),np.cos(y),0.],[0.,0.,1.]])@R; mm=T@zm[:,im[k]].copy(); head=np.arctan2(-mm[1],mm[0])+decl
        b=zb[ib[k]] if ib[k]>=0 else np.nan; i=ig[k]; g_=nan3; v_=nan3
        if i>=0 and tl[i]<=cut and np.isfinite(zg[:,i]).all(): g_=zg[:,i].copy(); v_=zv[:,i].copy()
        if np.isfinite(ap[0]):
            for a in range(2): dn[a]=an*dn[a]+(1-an)*(ac[a]-ap[a])**2/2
        ap[0]=ac[0]; ap[1]=ac[1]; ex=np.maximum(dn-s2,0.)
        if md==1: Ra=np.full(2,1e8)
        elif md==2: Ra=Racc0.copy()
        elif md==3: Ra=(Racc0+ex)*rs
        else: Ra=Racc0+ex
        tz=tz+(ac[2]-tz)*dt/.5; m3=zm[:,im[k]]-mc*tz if (on3 and fresh) else nan3
        x,P=step(x,P,gy,ac,head,Rh,Ra,b,g_,v_,Rg,Rv,par,D1,D2,d0,fresh and not on3,m3,mA,mb,mR,Bn)
        if sw.any():
            z=Xr[k-k0-1]
            if sw[0] or sw[1]:
                e=qlog(qmul(z[6:10],np.array([x[6],-x[7],-x[8],-x[9]])))
                if not sw[0]: e[0]=0.; e[1]=0.
                if not sw[1]: e[2]=0.
                qq=qmul(qexp(e),x[6:10]); x[6:10]=qq/np.sqrt((qq**2).sum())
                if sw[0]: P[6:8,:]=0.; P[:,6:8]=0.
                if sw[1]: P[8,:]=0.; P[:,8]=0.
            if sw[2]: x[10:13]=z[10:13]; P[9:12,:]=0.; P[:,9:12]=0.
            if sw[4]: x[13:16]=z[13:16]; P[12:15,:]=0.; P[:,12:15]=0.
            if sw[3]:
                x[18]=z[16]+z[18]-x[16]; x[19]=z[17]+z[19]-x[17]; P[15:20,:]=0.; P[:,15:20]=0.
        if keepx: X[k-k0-1]=x
        if i>=0 and k%40==0:
            E[j,0]=k; E[j,1]=x[0]-zg[0,i]; E[j,2]=x[1]-zg[1,i]; E[j,3]=P[0,0]; E[j,4]=P[0,1]; E[j,5]=P[1,1]; E[j,6]=x[3]-zv[0,i]; E[j,7]=x[4]-zv[1,i]
            RR[j]=q2R(x[6:10]).T.copy().reshape(9); KK[j,0]=x[10]; KK[j,1]=x[11]; KK[j,2:4]=dn; KK[j,4]=x[16]+x[18]; KK[j,5]=x[17]+x[19]; j+=1
    st2=np.array([head,dn[0],dn[1],ap[0],ap[1]]); return x,P,st2,E[:j],RR[:j],KK[:j],X,tz
