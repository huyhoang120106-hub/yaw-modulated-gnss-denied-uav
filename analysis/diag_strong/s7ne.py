import sys,glob,re,numpy as np,pandas as pd,scipy.io as io
from concurrent.futures import ProcessPoolExecutor
S,root=sys.argv[1:3]
def one(f):
    m=re.search(r's7_(\w+)_(\d{5})\.mat$',f); r=io.loadmat(f,squeeze_me=True,struct_as_record=False,variable_names=['r'])['r']; e=r.env; te=float(r.events.t_entry)
    if not np.isfinite(te): return None
    t=e.t+float(r.t_loss); k=np.where(t>te)[0][:62]; o=np.full((4,62),np.nan); o[:2,:len(k)]=e.ev[2:4,k]; o[2:,:len(k)]=e.pt[:,k]; return m[1],int(m[2]),o
if __name__=='__main__':
    fs=glob.glob(S+'/sw/s7/*e0p_def_cm*.mat')+glob.glob(S+'/s7bparts/all/*e2cm5*.mat')
    with ProcessPoolExecutor(4) as ex: rows=[x for x in ex.map(one,fs,chunksize=20) if x]
    D={}; [D.setdefault(a,{}).__setitem__(b,o) for a,b,o in rows]; ks=sorted(set(D['e2cm5'])&set(D['e0p_def_cm'])); g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed')['class'].reindex(ks).to_numpy()
    B={f:np.array([D[f][k] for k in ks]) for f in D}; n=len(ks); print('S7 flights in both',n); rg=np.random.default_rng(0); I=rg.integers(0,n,(1000,n)); rs=lambda a: np.sqrt(np.nanmean(a**2))
    for t1 in (8,14):
        G={f:B[f][:,:2,t1]-B[f][:,:2,0] for f in B}
        for ax,nm in ((0,'North'),(1,'East')):
            q=[rs(G['e2cm5'][i,ax])/rs(G['e0p_def_cm'][i,ax]) for i in I]; print(f'{t1+1} s {nm}: E2 {rs(G["e2cm5"][:,ax]):.2f} PX4 clean {rs(G["e0p_def_cm"][:,ax]):.2f} ratio {rs(G["e2cm5"][:,ax])/rs(G["e0p_def_cm"][:,ax]):.2f} [%.2f, %.2f]'%tuple(np.percentile(q,[5,95])),{c[:3]:round(rs(G['e2cm5'][g==c][:,ax])/rs(G['e0p_def_cm'][g==c][:,ax]),2) for c in ('light','moderate','strong')})
    # rough counterfactual: with a heading only, PX4 knows nothing about the tilt about East either, so its North drift is taken as the East drift of another flight of the same class
    def L20(P): r=np.hypot(P[:,0],P[:,1]); b=r>10; return np.where(b.any(1),b.argmax(1)+1,62)*5.0
    P=B['e0p_def_cm'][:,:2].copy()
    for c in ('light','moderate','strong'):
        j=np.where(g==c)[0]; base=np.median(L20(P[j])); cf=[]
        for _ in range(200):
            h=rg.permutation(j); X=P[j].copy(); X[:,0]=P[j][:,0,:1]+(P[h][:,1]-P[h][:,1,:1])*rg.choice([-1,1],len(j))[:,None]; cf.append(np.median(L20(np.nan_to_num(X,nan=99))))
        print(f'{c:9s} median distance to 10 m error (5 m/s x time): E2 {np.median(L20(B["e2cm5"][j][:,:2])):.0f}  PX4 clean 3-axis {base:.0f}  PX4 heading only (rough estimate) {np.mean(cf):.0f}')
