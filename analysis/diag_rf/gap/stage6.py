# does learning the wind law pay once the tilt error is out of the way? learned law against its constant twin, each with its own reference run
import sys,os,glob,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S,root=sys.argv[1:3]; sys.path.insert(0,S+'/gap')
from run1 import Log
from stage2 import safe
T=pd.read_csv(root+'/analysis/staged/env/RF_dev_outages.csv.gz'); T=T[T.flyer=='e2cm5']
def one(r):
    L=Log(r.log_id); t=T[T.log_id==r.log_id].sort_values('cut').reset_index(drop=True); c=int(np.where(t.cut==r.cut)[0][0]); q=t.loc[c]; V=sio.loadmat(f'{S}/gap/vehp/{r.log_id}.mat',squeeze_me=True,struct_as_record=False)['V']; v=getattr(V,f'c{c+1}'); cal=dict(ok=bool(v.ok),form=str(v.form),c=v.c,sig_rel=v.sig_rel,off=v.off); kc=L.kc(c); ke=min(kc+8040,L.n); o=dict(vehicle=r.vehicle,log_id=r.log_id,cut=r.cut,law_sig=q.law_sig)
    for nm,law in (('learn',(q.law_sig,q.law_T,q.law_q)),('const',(.912,9.9592,.06727))):
        f=L.flt('e2cm5',law); L.cal(f,cal); a=safe(L.go,f,0,kc,1e9)
        if a is None: continue
        g=dict(f); g['x'],g['P'],g['st']=a[0],np.ascontiguousarray(a[1]),a[2]; ref=safe(L.go,g,kc,ke,1e9,keep=True)
        if ref is None: continue
        for k,sw in (('base',(0,)*5),('tilt',(1,0,0,0,0)),('att',(1,1,0,0,0)),('attbias',(1,1,1,0,1))):
            b=safe(L.go,g,kc,ke,-1.,sw=sw,Xr=ref[6])
            if b is None: continue
            e=b[3]; i=np.where((e[:,0]>=kc+8000)&np.isfinite(e[:,1]))[0]
            if i.size: z=e[i[0]]; C=np.array([[z[3],z[4]],[z[4],z[5]]]); p=z[1:3]; o[f'{nm}_{k}_e']=np.hypot(*p); o[f'{nm}_{k}_n']=p@np.linalg.solve(C,p); o[f'{nm}_{k}_l']=np.log(np.linalg.det(C))
    pd.DataFrame([o]).to_csv(f"{S}/gap/s6/{r.log_id}_{r.cut:.0f}.csv",index=False)
if __name__=='__main__':
    d=pd.read_csv(S+'/gap/real_clean.csv'); sel=d.sort_values(['log_id','cut']).groupby('vehicle').sample(1,random_state=5)
    with Pool(4) as P: P.map(one,[x for _,x in sel[['vehicle','log_id','cut']].iterrows()],chunksize=1)
    z=pd.concat([pd.read_csv(f) for f in glob.glob(S+'/gap/s6/*.csv')]); rng=np.random.default_rng(6); L=lambda x: np.log(x.clip(1,500).fillna(500)); print(len(z))
    for k in ('base','tilt','att','attbias'):
        r=(L(z[f'const_{k}_e'])-L(z[f'learn_{k}_e'])).to_numpy(); s=(-.5*(z[f'learn_{k}_n']+z[f'learn_{k}_l'])+.5*(z[f'const_{k}_n']+z[f'const_{k}_l'])).clip(-20,20).fillna(0).to_numpy(); B=[rng.integers(0,len(r),len(r)) for _ in range(3000)]; ci=lambda v: np.percentile([v[b].mean() for b in B],[5,95])
        print(f"{k:8s} learned {np.exp(L(z[f'learn_{k}_e']).mean()):.1f} m, constant {np.exp(L(z[f'const_{k}_e']).mean()):.1f} m, constant / learned {np.exp(r.mean()):.3f} {np.exp(ci(r)).round(3)} | score learned - constant {s.mean():+.2f} {ci(s).round(2)} | inside own 95 %: learned {100*(z[f'learn_{k}_n']<=5.991).mean():.0f}, constant {100*(z[f'const_{k}_n']<=5.991).mean():.0f}")
