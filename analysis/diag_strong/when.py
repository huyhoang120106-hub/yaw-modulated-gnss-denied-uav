import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw/bud.npz'); f,s,A=z['f'],z['s'],z['A']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); D={x:{k:a for k,a in zip(s[f==x],A[f==x])} for x in set(f)}
ks=sorted(set.intersection(*[set(D[x]) for x in D])); cls=g['class'].reindex(ks).to_numpy(); B={x:np.array([D[x][k] for k in ks]) for x in D}
T=list(range(1,41,2)); print('t        ',' '.join(f'{t:5d}' for t in T))
for c in ('light','strong'):
    m=cls==c
    for x in ('e2cm5','e0p_def_cm'):
        b=B[x][m]; p=b[:,:2]; v=np.hypot(*(np.diff(p,axis=2)).transpose(1,0,2)); sp=np.hypot(*(np.diff(b[:,5:7],axis=2)).transpose(1,0,2)); ti=np.degrees(b[:,4]); dv=np.hypot(*(np.diff(b[:,5:7],n=2,axis=2)).transpose(1,0,2))
        w=B['e2of5'][m][:,2:4]; vg=np.diff(b[:,5:7],axis=2); va=np.hypot(vg[:,0]-w[:,0,1:],vg[:,1]-w[:,1,1:])
        for n,q,fn in (('verr med',v,np.nanmedian),('verr p90',v,lambda a:np.nanpercentile(a,90)),('speed med',sp,np.nanmedian),('airspd med',va,np.nanmedian),('tilt med',ti[:,1:],np.nanmedian),('tilt p90',ti[:,1:],lambda a:np.nanpercentile(a,90)),('accel med',np.pad(dv,((0,0),(1,0)),constant_values=np.nan),np.nanmedian)):
            print(f'{c[:3]} {x[:5]} {n:10s}',' '.join(f'{fn(q[:,20+t-1]):5.2f}' for t in T))
m=cls=='strong'; b=B['e2cm5'][m]; v=np.hypot(*(np.diff(b[:,:2],axis=2)).transpose(1,0,2)); kk=np.array(ks)[m]
o=np.argsort(-np.nanmax(v[:,20:46],axis=1))
print('strong flights, largest velocity error in 0-25 s and its time:',[(int(kk[i]),round(float(np.nanmax(v[i,20:46])),1),int(np.nanargmax(v[i,20:46]))+1) for i in o[:14]])
np.set_printoptions(linewidth=250,precision=1,suppress=True)
for i in o[:3]:
    print('seed',kk[i]); w=B['e2of5'][m][i,2:4]
    vg=np.diff(b[i,5:7],axis=1)
    for t in range(1,45,2): print(t,'pos',b[i,5:7,20+t],'spd %.1f tilt %.0f'%(np.hypot(*vg[:,20+t-1]),np.degrees(b[i,4,20+t])),'perr',b[i,:2,20+t],'verr',np.diff(b[i,:2],axis=1)[:,20+t-1],'what',b[i,2:4,20+t],'w',w[:,20+t],'sig %.1f'%b[i,7,20+t]) if t<40 else None
