# E2's observed wind against the true wind of the same instants, all drag forms (calibration window, 5 Hz, 139 dev flights)
import sys,glob,re,numpy as np,pandas as pd,scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S,root=sys.argv[1:3]
W=io.loadmat(root+'/data/s3_wind.mat',squeeze_me=True,struct_as_record=False); seg=W['segs_cms']; fs=float(W['fs'])
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); LAG=[1,2,5,10,15,25,50,100]
def inv(form,c,f,vz):      # air velocity from specific force f (2 x n), body z airspeed vz: f = -(c1 v + c2 |v| v)
    c1,c2=(c,0*c) if form=='L' else (0*c,c) if form=='Q' else (c[:,0],c[:,1]); c1=c1[:,None]; c2=c2[:,None]
    v=np.where(c2>0,np.sign(-f)*(-c1+np.sqrt(c1**2+4*np.maximum(c2,1e-9)*np.abs(f)))/(2*np.maximum(c2,1e-9)),-f/np.maximum(c1,1e-9))
    for _ in range(12):
        n=np.sqrt((v**2).sum(0)+vz**2).clip(1e-3); G=c1*v+n*c2*v+f; J=np.zeros((v.shape[1],2,2))
        for i in range(2):
            for j in range(2): J[:,i,j]=(c1[i,0]+c2[i,0]*n if i==j else 0)+c2[i,0]*v[i]*v[j]/n
        v=v-np.linalg.solve(J,G.T[:,:,None])[:,:,0].T
    return v,J
def one(f):
    s=int(re.search(r'(\d{5})\.mat$',f)[1]); r=io.loadmat(f,squeeze_me=True,struct_as_record=False,variable_names=['r'])['r']; c=r.env.e1cal
    if not hasattr(c,'dat') or not int(c.ok): return None
    d=c.dat; U,R,A,T=d.U,d.R,d.A,d.Tc; b=np.asarray(c.b).reshape(-1)[:2]; vz=np.einsum('in,in->n',R[:,2],U)
    for _ in range(6):
        v,J=inv(str(c.form),np.asarray(c.c,float),A-b[:,None],vz); wo=U[:2]-(R[:2,0]*v[0]+R[:2,1]*v[1]+R[:2,2]*vz); vz=np.einsum('in,in->n',R[:,2],U-np.vstack([wo,0*vz]))
    w=seg[int(g.row[s])-1]/100.; i=np.round(T*fs).astype(int); wt=np.array([w[:2,j-2:j+3].mean(1) for j in i]).T
    e=wo-wt; Ji=np.linalg.inv(J); sa2=np.asarray(d.sa)**2; rn=np.einsum('nij,j->n',Ji**2,sa2)          # variance summed over the two axes
    def sf(x,l):
        good=np.abs((T[l:]-T[:-l])-.2*l)<.03; q=((x[:,l:]-x[:,:-l])**2).sum(0)[good]; return q.mean()/4 if good.sum()>20 else np.nan
    return s,g['class'][s],[sf(wo,l) for l in LAG],[sf(wt,l) for l in LAG],[sf(e,l) for l in LAG],rn.mean()/2,np.median(rn)/2,float(d.law.sn)**2 if hasattr(d.law,'sn') else np.nan,np.sqrt(sa2).mean(),np.median(np.hypot(*v)),np.median(np.abs(e).mean(0))
if __name__=='__main__':
    with ProcessPoolExecutor(4) as ex: R=[x for x in ex.map(one,sorted(glob.glob(S+'/sw/all/*e2cm5*.mat')),chunksize=8) if x]
    c=np.array([x[1] for x in R]); print(len(R),'flights; half structure function per axis, median [m^2/s^2] at lags 0.2 0.4 1 2 3 5 10 20 s')
    for k in ('light','moderate','strong'):
        m=c==k; f=lambda j: np.round(np.nanmedian(np.array([x[j] for x in R])[m],0),3)
        print(k,m.sum(),'\n  obs   ',f(2),'\n  true  ',f(3),'\n  error ',f(4),'\n  accelerometer noise through the drag law, mean / median over samples',f(5),f(6),' law s_n^2',f(7),' block sa',f(8),' airspeed',f(9),'mean |err|',f(10))
    np.save(S+'/sw/obsnoise3.npy',np.array(R,dtype=object),allow_pickle=True)
