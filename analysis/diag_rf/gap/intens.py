import sys,glob,os,numpy as np,pandas as pd,scipy.io as sio
S=sys.argv[1]
E=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz'); E=E[E.flyer=='e2cm5']; o=[]
for f in sorted(glob.glob(S+'/gap/vehp/*.mat')):
    l=os.path.basename(f)[:-4]; V=sio.loadmat(f,squeeze_me=True,struct_as_record=False)['V']; m=sio.loadmat(f'{S}/rfdev/all/{l}.mat',variable_names=['kg','zv','zg','acc','cut','t_last']); a=sio.loadmat(f'{S}/gap/al/{l}.mat'); kg=m['kg'].ravel().astype(int); pos={k:i for i,k in enumerate(kg)}
    for c,r in enumerate(E[E.log_id==l].sort_values('cut').itertuples()):
        v=getattr(V,f'c{c+1}'); kc=a['kc'].ravel()[c]; k=a['k'].ravel(); g=(k<=kc)&(k>max(6000,kc-60000)); k=k[g].astype(int); R=a['R'][:,g].reshape(3,3,-1,order='F'); i=np.array([pos[x] for x in k]); U=m['zv'][:,i]; h=-m['zg'][2,i]; A=np.array([m['acc'][:2,x-20:x+20].mean(1) for x in k]).T-np.array(v.ba)[:,None]-np.array(v.off)[:,None]
        if not v.ok: continue
        cc=np.array(v.c,float); va=np.zeros_like(A); sp=np.full(A.shape[1],5.)
        for it in range(8):
            q=cc if v.form=='L' else None; den=(cc[:,None] if v.form=='L' else cc[:,None]*sp if v.form=='Q' else cc[:,:1]+cc[:,1:]*sp); va=-A/np.maximum(den,.02); vz=(U[2]-R[2,0]*va[0]-R[2,1]*va[1])/R[2,2]; sp=np.sqrt((va**2).sum(0)+vz**2)
        w=U[:2]-np.einsum('ijk,jk->ik',R[:2],np.vstack([va,vz])); ok=np.isfinite(w).all(0); w=w[:,ok]; W=np.hypot(*np.median(w,1)); hov=np.hypot(*U[:2,ok])<1; fast=np.hypot(*U[:2,ok])>4
        o.append(dict(log=l,cut=r.cut,U=W,sig=r.law_sig,T=r.law_T,e40=r.e40,h=np.nanmedian(h),hov=hov.mean(),sh=(w[:,hov].std(1).mean() if hov.sum()>150 else np.nan),sf=(w[:,fast].std(1).mean() if fast.sum()>150 else np.nan)))
d=pd.DataFrame(o); d.to_csv(S+'/gap/intens.csv',index=False); print(len(d)); print(d.drop(columns=['log','cut']).describe(percentiles=[.25,.5,.75]).round(2).loc[['25%','50%','75%']].to_string())
s=pd.read_csv('data/s7/s7_segments.csv'); L=pd.read_csv('analysis/staged/env/S7_e2_laws.csv').merge(s[['seed','u_mean_20m']],on='seed')
for a,b in ((0,2),(2,4),(4,6),(6,9),(9,20)):
    x=d[(d.U>=a)&(d.U<b)]; y=L[(L.u_mean_20m>=a)&(L.u_mean_20m<b)]; print(f'mean wind {a}-{b} m/s: real n {len(x)} learned sigma {x.sig.median():.2f}, e40 {x.e40.median():.1f} | S7 simulation n {len(y)} learned sigma {y.law_sig.median():.2f}')
z=d.dropna(subset=['sh','sf']); print('same log, hover vs fast: std of observed wind',z.sh.median().round(2),z.sf.median().round(2),len(z),'fast larger in',(z.sf>z.sh).mean().round(2))
