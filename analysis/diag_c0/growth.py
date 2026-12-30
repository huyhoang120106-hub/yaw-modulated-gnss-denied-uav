import glob,re,numpy as np,scipy.io as io
from concurrent.futures import ProcessPoolExecutor
def one(f):
    m=re.search(r'c0d_(\w+?)_(\d{5})\.mat$',f); r=io.loadmat(f,squeeze_me=True,struct_as_record=False)['r']; e=r.env
    k=np.where(e.t+float(r.t_loss)>float(r.events.t_entry))[0][:62]
    P=np.sqrt(np.maximum((e.Pp[3]+e.Pp[5])/2,0)); 
    p=e.ev[2:4,k]; L=len(k); n=min(L,61)
    s=np.full((3,61),np.nan); s[:2,:n]=p[:,:n]; s[2,:n]=P[k][:n]
    w=np.full((2,61),np.nan); w[:,:n]=e.wind_hat[:2,k][:,:n]
    return m[1],int(m[2]),s,w,float(e.e2law.sig) if hasattr(e.e2law,'sig') else np.nan
if __name__=='__main__':
    fs=[f for f in glob.glob('all/*.mat') if re.search('e2cm5|e2oi5',f)]
    with ProcessPoolExecutor(3) as ex: rows=list(ex.map(one,fs,chunksize=10))
    D={f:{r[1]:r[2:] for r in rows if r[0]==f} for f in ('e2cm5','e2oi5')}
    T=[3,5,10,15,20,30,45,60]
    for f in D:
        s=np.array([D[f][k][0] for k in sorted(D[f])]); p=s[:,:2]; d=np.hypot(p[:,0]-p[:,0,:1],p[:,1]-p[:,1,:1]); e=np.hypot(p[:,0],p[:,1])
        print(f,'growth since entry med',np.round(np.nanmedian(d[:,T],0),2),'own sigma med',np.round(np.nanmedian(s[:,2][:,T],0),2),'rms err/sigma per axis',np.round(np.sqrt(np.nanmean((e[:,T]**2/2)/s[:,2][:,T]**2,0)),2))
