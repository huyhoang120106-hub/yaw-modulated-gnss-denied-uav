# velocity error (1 s differences of the logged position error) and wind-estimate error after the last loss, by wind class; dev flights
import sys,glob,re,numpy as np,pandas as pd,scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S,root=sys.argv[1:3]
def one(f):
    m=re.search(r'(c0d|fc)_(\w+)_(\d{5})\.mat$',f); r=io.loadmat(f,squeeze_me=True,struct_as_record=False)['r']; e=r.env; te=float(r.events.t_entry)
    if not np.isfinite(te): return None
    t=e.t+float(r.t_loss); t=t if abs(t[0])>1e-9 or True else t
    k=np.where(t>te-21)[0][:86]; k0=np.where(t[k]>te)[0][0]; out=np.full((9,86),np.nan)
    if k0!=21 and k0!=20: return ('odd',m[2],int(m[3]),k0)
    s=20-k0+0
    A=np.vstack([e.ev[2:4,k],e.wind_hat[:2,k],e.tilt[k][None],e.pt[:,k],np.sqrt((e.Pp[3,k]+e.Pp[5,k])/2)[None],e.d[k][None]])
    if s<0: A=A[:,-s:]; s=0
    n=min(A.shape[1],86-s); out[:,s:s+n]=A[:,:n]
    return m[2],int(m[3]),out
if __name__=='__main__':
    fs=[f for f in glob.glob(S+'/sw/all/*.mat')]+[f for f in glob.glob(S+'/c0parts/all/*.mat') if re.search('e0p_def_|e2of5',f)]
    with ProcessPoolExecutor(4) as ex: rows=[x for x in ex.map(one,fs,chunksize=16) if x]
    odd=[x for x in rows if x[0]=='odd']; print('odd',len(odd),odd[:3]); rows=[x for x in rows if x[0]!='odd']
    np.savez(S+'/sw/bud.npz',f=np.array([x[0] for x in rows]),s=np.array([x[1] for x in rows]),A=np.array([x[2] for x in rows]))
    print(len(rows))
