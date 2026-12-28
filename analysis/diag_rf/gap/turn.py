# does the anomaly of the observed wind stay fixed to the ground (real wind) or turn with the airframe (false wind)? pairs 3-8 s apart, by how far the drone yawed between them
import sys,glob,os,numpy as np,pandas as pd,scipy.io as sio
S=sys.argv[1]; P=[]
for f in sorted(glob.glob(S+'/gap/vehp/*.mat')):
    l=os.path.basename(f)[:-4]; V=sio.loadmat(f,squeeze_me=True,struct_as_record=False)['V']; c=len([x for x in V._fieldnames if x[0]=='c']); v=getattr(V,f'c{c}'); 
    if not v.ok: continue
    m=sio.loadmat(f'{S}/rfdev/all/{l}.mat',variable_names=['kg','zv','acc']); a=sio.loadmat(f'{S}/gap/al/{l}.mat'); kg=m['kg'].ravel().astype(int); pos={k:i for i,k in enumerate(kg)}; k=a['k'].ravel(); g=k>6000; g&=k<=a['kc'].ravel()[-1]; k=k[g].astype(int); R=a['R'][:,g].reshape(3,3,-1,order='F'); U=m['zv'][:,[pos[x] for x in k]]
    C=np.cumsum(np.hstack([np.zeros((2,1)),m['acc'][:2].astype(float)]),1); A=(C[:,k+20]-C[:,k-20])/40-a['ba'][:,g]-np.array(v.off)[:,None]; cc=np.array(v.c,float); sp=np.full(A.shape[1],5.)
    for it in range(8): den=(cc[:,None] if v.form=='L' else cc[:,None]*sp if v.form=='Q' else cc[:,:1]+cc[:,1:]*sp); va=-A/np.maximum(den,.03); vz=(U[2]-R[2,0]*va[0]-R[2,1]*va[1])/R[2,2]; sp=np.sqrt((va**2).sum(0)+vz**2)
    w=U[:2]-np.einsum('ijk,jk->ik',R[:2],np.vstack([va,vz])); w=pd.DataFrame(w.T).rolling(5,center=True).mean().to_numpy().T; w=w-pd.DataFrame(w.T).rolling(601,center=True,min_periods=150).median().to_numpy().T; y=np.unwrap(np.arctan2(R[1,0],R[0,0])); z=w[0]+1j*w[1]; b=z*np.exp(-1j*y); s=np.hypot(*U[:2]); s2=np.nanmedian(np.abs(z)**2)
    for h in range(15,41,5):
        i=np.arange(0,z.size-h); i=i[k[i+h]-k[i]==40*h]; dy=np.abs((y[i+h]-y[i]+np.pi)%(2*np.pi)-np.pi); ok=np.isfinite(z[i])&np.isfinite(z[i+h])&(np.abs(z[i])**2<20*s2)&(np.abs(z[i+h])**2<20*s2); mv=(s[i]>1)|(s[i+h]>1)
        for nm,q in (('straight',dy<.17),('turned 60-120',(dy>1.05)&(dy<2.09)),('turned > 120',dy>2.09)):
            for mm,qq in (('hover',~mv),('moving',mv)):
                u=ok&q&qq
                if u.sum()>=10: P.append((l,nm,mm,u.sum(),(z[i][u]*np.conj(z[i+h][u])).real.mean()/s2,(b[i][u]*np.conj(b[i+h][u])).real.mean()/s2,.5*((np.abs(z[i][u])**2).mean()+(np.abs(z[i+h][u])**2).mean())/s2,np.cos(dy[u]).mean()))
d=pd.DataFrame(P,columns=['log','turn','mode','n','N','B','v','c']); g=d.groupby(['log','turn','mode']).mean().reset_index()
rng=np.random.default_rng(0)
for mm in ('hover','moving'):
    for nm in ('straight','turned 60-120','turned > 120'):
        x=g[(g.turn==nm)&(g['mode']==mm)]; 
        if len(x)<8: print(mm,nm,'too few logs',len(x)); continue
        q=lambda c,x: x[c].sum()/x['v'].sum(); B=[x.sample(len(x),replace=True,random_state=int(rng.integers(1e9))) for _ in range(500)]
        print(f"{mm:7s}{nm:15s} logs {len(x):3d} | correlation fixed to the ground {q('N',x):+.2f} [{np.percentile([q('N',b) for b in B],5):+.2f},{np.percentile([q('N',b) for b in B],95):+.2f}] | fixed to the airframe {q('B',x):+.2f} [{np.percentile([q('B',b) for b in B],5):+.2f},{np.percentile([q('B',b) for b in B],95):+.2f}] | mean cos {x.c.mean():+.2f}")
