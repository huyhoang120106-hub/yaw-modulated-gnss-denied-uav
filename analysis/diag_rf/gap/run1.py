import sys,os,time,subprocess,numpy as np,pandas as pd,scipy.io as sio
S=sys.argv[1]; sys.path.insert(0,S+"/gap")
import port
A=lambda z,*s: np.ascontiguousarray(np.array(z,float)).reshape(*s) if s else float(z)
class Log:
    def __init__(o,l):
        m=sio.loadmat(f'{S}/rfdev/all/{l}.mat'); o.l=l; o.n=int(m['n'].squeeze()); o.cut=m['cut'].ravel().astype(float); o.tl=m['t_last'].ravel().astype(float); o.kg=m['kg'].ravel().astype(int); o.acc=np.ascontiguousarray(m['acc'].astype(float)); o.gyro=np.ascontiguousarray(m['gyro'].astype(float)); o.zg=np.ascontiguousarray(m['zg'].astype(float)); o.zv=np.ascontiguousarray(m['zv'].astype(float)); o.zb=m['zb'].ravel().astype(float); o.zm=np.ascontiguousarray(m['zm'].astype(float))
        def idx(k): z=np.full(o.n+2,-1); k=k.ravel().astype(int); i=np.where((k>=1)&(k<=o.n))[0]; z[k[i]]=i; return z
        o.ig,o.ib,o.im=idx(o.kg),idx(m['kb']),idx(m['km']); o.M=sio.loadmat(f'{S}/gap/em/{l}.mat',squeeze_me=True,struct_as_record=False)['M']
    def flt(o,name,law=None):
        e=getattr(o.M,name); f=dict(x=np.array(e.x,float),P=np.ascontiguousarray(np.array(e.P,float)),D1=A(e.D1,3,3),D2=A(e.D2,3,3),d0=A(e.d0,3).copy(),m=e.m,Rg=np.diag(e.R_gnss).copy(),Rv=A(e.R_vel,3),R0=A(e.R_acc0,2),s2=e.s_nom2,an=e.a_n,Rh=e.Rh)
        f['par']=np.concatenate([[e.g,e.dt,e.m,e.tau_h,e.tau_v,e.sig_h,e.sig_v,e.beta_tau],A(e.beta_sig,3),[e.q_v,np.max(e.gyro_nd)],np.ones(3)*e.q_ba,np.ones(3)*e.q_bg,[e.q_wbar,e.q_wz,np.max(e.acc_nd),e.R_baro,e.jf]])
        if law is not None: f['par'][5]=max(law[0],e.sig_floor); f['par'][3]=law[1]; f['par'][19]=max(law[2],e.qfloor)
        R=port.q2R(f['x'][6:10]); f['st']=np.array([np.arctan2(R[1,0],R[0,0]),0,0,np.nan,np.nan]); return f
    def cal(o,f,c):
        # e3g_cal_apply + offset
        if c['ok']:
            D1=np.zeros((2,2)); D2=np.zeros((2,2)); z=np.array(c['c'],float); m=f['m']
            if c['form']=='Q': D2=np.diag(z.ravel()*m)
            elif c['form']=='M': z=z.reshape(2,2); D1=np.diag(z[:,0]*m); D2=np.diag(z[:,1]*m)
            else: D1=np.diag(z.ravel()*m)
            f['D1'][:2,:2]=D1; f['D2'][:2,:2]=D2; f['x'][28:30]=1; P=f['P']; P[27:29,:]=0; P[:,27:29]=0; P[27,27],P[28,28]=np.array(c['sig_rel'],float)**2
        f['d0'][:2]=-f['m']*np.array(c['off'],float)
    def go(o,f,k0,k1,cut,sw=(0,)*5,Xr=np.zeros((1,40)),md=0,rs=1.,keep=False):
        r=port.fly(f['x'].copy(),f['P'].copy(),k0,k1,cut,o.gyro,o.acc,o.ig,o.ib,o.im,o.zg,o.zv,o.zb,o.zm,o.tl,f['par'],f['D1'],f['D2'],f['d0'],f['Rg'],f['Rv'],f['R0'],f['s2'],f['an'],f['Rh'],float(o.M.decl),f['st'].copy(),np.array(sw,bool),Xr,md,rs,keep); return r
    def kc(o,c): return int(o.kg[np.where(o.tl<=o.cut[c])[0][-1]])
if __name__=='__main__':
    L=Log(sys.argv[2]); t=time.time(); f=L.flt('e0cm5_pool'); L.go(f,0,400,1e9,md=1); print('compile',round(time.time()-t,1)); t=time.time(); kc=[L.kc(c) for c in range(len(L.cut))]; r=L.go(f,0,max(kc)+40,L.cut.max(),md=1); print('alignment pass s',round(time.time()-t,1),'steps',max(kc)); print(r[3][-1],r[5][-1])
