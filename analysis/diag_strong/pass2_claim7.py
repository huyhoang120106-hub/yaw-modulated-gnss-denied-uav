# S7 calibration flights (597 per flyer): per axis error, claimed sigma, and reaction to the change of the true wind. Exploratory.
import sys,glob,re,numpy as np,pandas as pd,scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S,root=sys.argv[1:3]; g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); CL=('light','moderate','strong')
def one(f):
    m=re.search(r's7_(\w+)_(\d{5})\.mat$',f); r=io.loadmat(f,squeeze_me=True,struct_as_record=False,variable_names=['r'])['r']; e=r.env; te=float(r.events.t_entry); s=int(m[2])
    if not np.isfinite(te): return None
    t=e.t+float(r.t_loss); k=np.where(t>te)[0][:31]
    if len(k)<31: return None
    D=np.diag(np.atleast_2d(e.dm_entry.D1))[:2] if hasattr(e.dm_entry,'D1') else [np.nan]*2
    return m[1],s,te,t[k],np.vstack([e.ev[2:4,k],np.atleast_2d(e.Pp)[[3,5]][:,k],e.tilt[None,k],e.wind_hat[:2,k],e.pt[:,k]])
if __name__=='__main__':
    fs_=glob.glob(S+'/s7bparts/all/*.mat')+glob.glob(S+'/sw/s7/*e0p_def_cm*.mat')
    with ProcessPoolExecutor(4) as ex: R=[x for x in ex.map(one,fs_,chunksize=20) if x]
    WM={c:io.loadmat(f'{root}/data/s7/s7_wind_{c}.mat',squeeze_me=True)['segs_cms'] for c in CL}; rows=g.groupby('class').cumcount(); f=np.array([x[0] for x in R]); s=np.array([x[1] for x in R]); A=np.array([x[4] for x in R]); c=g['class'].reindex(s).to_numpy()
    print('row equals the position in its class file:', bool(((g.row-1)==rows).all()) or g.groupby('class').row.agg(['min','max']).to_dict())
    WT=[]
    for x in R:
        i=int(g.row[x[1]])-1; cc=g['class'][x[1]]; w=WM[cc][i if WM[cc].shape[0]>i else i%200]/100.; WT.append(np.c_[w[:,int((x[2]-2)*20):int(x[2]*20)].mean(1),np.array([w[:,int((t-.5)*20):int((t+.5)*20)].mean(1) for t in x[3]]).T])
    WT=np.array(WT); np.savez(S+'/sw6/claim7.npz',f=f,s=s,A=A,W=WT); T=[1,5,9,12,15,20,25]; rs=lambda x: np.sqrt((x**2).mean(0))
    for x in ('e2cm5','e0cm5','e0p_def_cm'):
        for k in CL:
            q=(f==x)&(c==k); a=A[q]; w=WT[q]; o=f'{x:11s}{k:9s}{q.sum()} '
            for ax,nm in ((0,'N'),(1,'E')):
                o+=f'| {nm} err {np.round(rs(a[:,ax][:,T]),2)} own {np.round(np.sqrt(a[:,2+ax][:,T].mean(0)),2)} '
                for t1 in (9,15):
                    d=a[:,ax,t1]-a[:,ax,0]; dw=w[:,ax,1:t1+2].mean(1)-w[:,ax,0]; o+=f'slope{t1} {(d*dw).sum()/(dw**2).sum():+.2f} r {np.corrcoef(d,dw)[0,1]:+.2f} '
            print(o)
