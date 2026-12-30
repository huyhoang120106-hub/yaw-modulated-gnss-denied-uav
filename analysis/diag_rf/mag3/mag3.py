# Development half only, exploratory. Does a three-axis magnetometer, calibrated by the drone itself on the flight BEFORE the cut, keep the tilt right AFTER it?
# mag3.py <scratch> <repo> [n | all]: one outage per vehicle, or all; writes <scratch>/mag3/out/<log>_<cut>.npz (error series of every case)
import sys,os,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S,root=sys.argv[1:3]; sys.path[:0]=[os.path.dirname(os.path.abspath(__file__)),S+'/gap']
import port3 as port
from run1 import Log
BIG=np.full(3,np.nan); Z3=np.zeros(3); I3=np.eye(3)
def lowpass(a):
    from scipy.signal import lfilter
    c=.005/.5; return lfilter([c],[1,-(1-c)],a,zi=[(1-c)*a[:400].mean()])[0]
def rot(L,k0,k1,R): 
    for k in range(k0,k1): R=R@port.q2R(port.qexp(L.gyro[:,k]*.005))
    return R
def samples(L,z,s,hi):
    """body field samples up to step hi with the attitude of the GNSS-aided alignment pass z (keys k+s, R+s) carried to the sample by the gyro"""
    ks=z['k'+s].ravel().astype(int); R=z['R'+s].reshape(3,3,-1,order='F'); km=np.where(L.im>=0)[0]; km=km[(km>=6000)&(km<=hi)]; j=np.searchsorted(ks,km,side='right')-1; ok=(j>=0)&(km-ks[np.maximum(j,0)]<=40); km,j=km[ok],j[ok]
    return km,np.array([rot(L,ks[a],b,R[:,:,a]) for a,b in zip(j,km)]),L.zm[:,L.im[km]].T
def calibrate(L,z,kc,B,tz,T=600.):
    km,R,m=samples(L,z,'',kc); q=km>=kc-T*200; km,R,m=km[q],R[q],m[q]; u=np.einsum('nji,j->ni',R,B); n=len(km)
    if n<100: return None
    X=np.column_stack([u,np.ones(n)*10,tz[km-1]-tz[km-1].mean()]); p0=np.zeros((5,3)); p0[:3]=I3; sd=np.array([.1,.1,.1,2.,.5]); w=np.ones(n); s=1.                # m = A u + b + c thrust; prior: 10 %, 20 uT, 0.5 uT per m/s^2
    for it in range(8):
        H=(X*(w/s**2)[:,None]).T@X+np.diag(1/sd**2); p=np.linalg.solve(H,(X*(w/s**2)[:,None]).T@m+np.diag(1/sd**2)@p0); r=m-X@p; d=np.sqrt((r**2).mean(1)); s=max(np.median(d)*1.0,.1); w=1/np.maximum(1,d/(2*s))
    A=p[:3].T; c=p[4]; b=p[3]*10-c*tz[km-1].mean(); C=np.cov(r.T); f=1.; e=r-r.mean(0); v=(e**2).sum(1).mean(); lag=[(e[l:]*e[:-l]).sum(1).mean()/v for l in range(1,min(n//4,200))]; l0=next((i for i,x in enumerate(lag) if x<.05),len(lag)); f=1+2*sum(lag[:l0])
    return dict(A=A,b=b,c=c,C=C+.01*I3,f=f,sd=np.sqrt(np.diag(C)),n=n)
def go(L,f,k0,k1,cut,tz,m=None,mul=1.,B=Z3,Xr=np.zeros((1,40)),keep=False):
    on=m is not None; A,b,c,R=(m['A'],m['b'],m['c'],m['C']*m['f']*mul) if on else (I3,Z3,Z3,I3)
    try: return port.fly(f['x'].copy(),f['P'].copy(),k0,k1,cut,L.gyro,L.acc,L.ig,L.ib,L.im,L.zg,L.zv,L.zb,L.zm,L.tl,f['par'],f['D1'],f['D2'],f['d0'],f['Rg'],f['Rv'],f['R0'],f['s2'],f['an'],f['Rh'],float(L.M.decl),f['st'].copy(),np.zeros(5,bool),Xr,0,1.,keep,on,np.ascontiguousarray(A),b,c,np.ascontiguousarray(R),B,tz)
    except np.linalg.LinAlgError: return None
def tilt(X,Y): return np.degrees(np.array([port.qlog(port.qmul(a[6:10],np.array([b[6],-b[7],-b[8],-b[9]]))) for a,b in zip(X,Y)]))
def one(r):
    fn=f'{S}/mag3/out/{r.log_id}_{r.cut:.0f}.npz'
    if os.path.exists(fn): return
    L=Log(r.log_id); T=TAB[TAB.log_id==r.log_id].sort_values('cut').reset_index(drop=True); c=int(np.where(T.cut==r.cut)[0][0]); q=T.loc[c]; V=sio.loadmat(f'{S}/gap/vehp/{r.log_id}.mat',squeeze_me=True,struct_as_record=False)['V']; v=getattr(V,f'c{c+1}'); kc=L.kc(c); ke=min(kc+12040,L.n)
    B=sio.loadmat(f'{S}/rfdev/all/{r.log_id}.mat',variable_names=['B'])['B'].ravel().astype(float); z=sio.loadmat(f'{S}/gap/al/{r.log_id}.mat'); tz=lowpass(L.acc[2]); cal=calibrate(L,z,kc,B,tz); o=dict(tab=q.e40,f=np.nan,sd=np.full(3,np.nan),B=B)
    f=L.flt('e2cm5',(q.law_sig,q.law_T,q.law_q)); L.cal(f,dict(ok=bool(v.ok),form=str(v.form),c=v.c,sig_rel=v.sig_rel,off=v.off)); a=go(L,f,0,kc,1e9,tz[0]); 
    if a is None: np.savez(fn,**o); return
    g=dict(f); g['x'],g['P'],g['st']=a[0],np.ascontiguousarray(a[1]),a[2]; ref=go(L,g,kc,ke,1e9,a[7],keep=True); K=[k for k in (1999,3999,7999) if k<ke-kc]
    if cal is not None:
        o.update(f=cal['f'],sd=cal['sd']); km,R,m=samples(L,z,'x',int(z['kx'].ravel()[-1])); h=(km>kc)&(km<=kc+8000)            # what the calibrated field says after the cut, against the GNSS-aided attitude
        if h.any(): e=m[h]-np.einsum('ij,njk,k->ni',cal['A'],np.swapaxes(R[h],1,2),B)-cal['b']-np.outer(tz[km[h]-1],cal['c']); o['res']=np.column_stack([km[h]-kc,np.einsum('nij,nj->ni',R[h],e@np.linalg.inv(cal['A']).T)])
    for nm,k in (('head',{}),('m3',dict(m=cal)),('m3_w',dict(m=cal,mul=4.)),('m3_s',dict(m=cal,mul=.25))):
        if k and cal is None: continue
        b=go(L,g,kc,ke,-1.,a[7],B=B,keep=True,**k)
        if b is None: continue
        o['E_'+nm]=b[3]
        if ref is not None and K: o['t_'+nm]=tilt(b[6][K],ref[6][K])
    np.savez(fn,**o)
TAB=pd.read_csv(root+'/analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); TAB=TAB[TAB.flyer=='e2cm5']
if __name__=='__main__':
    d=pd.read_csv(S+'/gap/real_clean.csv').merge(TAB[['log_id','cut','vehicle']] if 'vehicle' not in pd.read_csv(S+'/gap/real_clean.csv',nrows=1) else TAB[['log_id','cut']],on=['log_id','cut']); sel=d.sort_values(['log_id','cut']).groupby('vehicle').sample(1,random_state=5)
    if len(sys.argv)>3: sel=d if sys.argv[3]=='all' else sel.head(int(sys.argv[3]))
    with Pool(4) as P:
        for i,_ in enumerate(P.imap_unordered(one,[x for _,x in sel[['vehicle','log_id','cut']].iterrows()])): print(i,end=' ',flush=True) if i%10==0 else None
    print('done',len(sel))
