# real dev recordings: reproduce the table, then the swaps. sw order: tilt, heading, acc bias, horizontal wind, gyro bias
import sys,os,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S,root=sys.argv[1:3]; sys.path.insert(0,S+'/gap')
from run1 import Log
T=pd.read_csv(root+'/analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); E=T[T.flyer=='e2cm5']
SUB=set(sorted(x[:-4] for x in os.listdir(S+'/gap/vehp'))[::4])
CASES=dict(base={},tilt=dict(sw=(1,0,0,0,0)),heading=dict(sw=(0,1,0,0,0)),bias=dict(sw=(0,0,1,0,0)),wind=dict(sw=(0,0,0,1,0)),gyro=dict(sw=(0,0,0,0,1)),attitude=dict(sw=(1,1,0,0,0)),att_bias=dict(sw=(1,1,1,0,1)),wind_head=dict(sw=(0,1,0,1,0)),nodrag=dict(md=1),R0=dict(md=2),R10=dict(md=3,rs=.1),R01=dict(md=3,rs=10.))
def err(r,kc,s):
    e=r[3]; i=np.where((e[:,0]>=kc+s*200)&np.isfinite(e[:,1]))[0]; return (np.hypot(e[i[0],1],e[i[0],2]),e[i[0]]) if i.size and e[i[0],0]<=kc+s*200+400 else (np.nan,None)
def safe(fn,*a,**k):
    try: return fn(*a,**k)
    except np.linalg.LinAlgError: return None                 # diverged: counted as lost, as the replay does
def one(l):
    if os.path.exists(f'{S}/gap/sr/{l}.csv'): return []
    L=Log(l); V=sio.loadmat(f'{S}/gap/vehp/{l}.mat',squeeze_me=True,struct_as_record=False)['V']; out=[]
    for c,r in enumerate(E[E.log_id==l].sort_values('cut').itertuples()):
        kc=L.kc(c); ke=min(kc+8040,L.n); o=dict(log_id=l,cut=r.cut,tab=r.e40,law_sig=r.law_sig)
        for fl in (('e2cm5','e0cm5_pool','x') if l in SUB else ('e2cm5',)):
            v=getattr(V,('x%d' if fl=='x' else 'c%d')%(c+1)); cal=dict(ok=bool(v.ok),form=str(v.form),c=v.c,sig_rel=v.sig_rel,off=v.off)
            f=L.flt('e0cm5_pool' if fl=='e0cm5_pool' else 'e2cm5',None if fl=='e0cm5_pool' else (r.law_sig,r.law_T,r.law_q)); L.cal(f,cal)
            a=safe(L.go,f,0,kc,1e9)
            if a is None: o['diverged_before']=1; continue
            g=dict(f); g['x'],g['P'],g['st']=a[0],np.ascontiguousarray(a[1]),a[2]
            if fl!='e2cm5': q=safe(L.go,g,kc,ke,-1.); o['base_'+fl]=np.nan if q is None else err(q,kc,40)[0]; continue
            ref=safe(L.go,g,kc,ke,1e9,keep=True)
            if ref is None: o['diverged_ref']=1; continue
            Xr=ref[6]; e0=a[3][-1]; o['e_cut']=np.hypot(e0[1],e0[2]); o['v_cut']=np.hypot(e0[6],e0[7]); o['dnx'],o['dny']=a[2][1:3]; o['R0']=f['R0'][0]
            w=ref[5][:,4:6]; o['w_move']=np.hypot(*((w[:200]-w[0]).sum(0)*.2))            # drift that the change of the observed wind after the cut would give by itself
            for nm,k in CASES.items():
                q=safe(L.go,g,kc,ke,-1.,Xr=Xr,**k)
                if q is None: o[nm]=np.nan; o['div_'+nm]=1; continue
                x,z=err(q,kc,40); o[nm]=x; o[nm+'20']=err(q,kc,20)[0]
                if z is not None and np.isfinite(x): o[nm+'_s']=np.sqrt(np.sqrt(max(z[3]*z[5]-z[4]**2,0)))
        out.append(o)
    pd.DataFrame(out).to_csv(f'{S}/gap/sr/{l}.csv',index=False); return out
if __name__=='__main__':
    ls=sorted(x[:-4] for x in os.listdir(S+'/gap/vehp')); res=[]
    if len(sys.argv)>3: ls=ls[:int(sys.argv[3])]
    with Pool(4) as P:
        for i,r in enumerate(P.imap_unordered(one,ls)): res+=r; print(i,flush=True) if i%20==0 else None
    import glob; d=pd.concat([pd.read_csv(f) for f in sorted(glob.glob(S+'/gap/sr/*.csv'))]); d.to_csv(S+'/gap/swap_real.csv',index=False); print('done',len(d))
