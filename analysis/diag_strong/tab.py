import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw/bud.npz'); f,s,A=z['f'],z['s'],z['A']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); D={x:{k:a for k,a in zip(s[f==x],A[f==x])} for x in set(f)}
ks=sorted(set.intersection(*[set(D[x]) for x in D])); cls=g['class'].reindex(ks).to_numpy(); print(len(ks),pd.Series(cls).value_counts().to_dict())
F=['e2cm5','e0cm5_pool','vb5_q05','e0p_def','e0p_def_cm']; B={x:np.array([D[x][k] for k in ks]) for x in D}   # i=20 is the first sample after the entry
T=[1,3,5,8,12,16,20,25,30,40,50]
for c in ('light','moderate','strong'):
    m=cls==c; print('==',c)
    for x in F:
        p=B[x][m][:,:2]; v=np.hypot(*(np.diff(p,axis=2)).transpose(1,0,2)); e=np.hypot(p[:,0],p[:,1])
        print(f'{x:11s} |v err| rms',' '.join(f'{np.sqrt(np.nanmean(v[:,20+t-1]**2)):5.2f}' for t in T),' | pos err med',' '.join(f'{np.nanmedian(e[:,20+t]):5.1f}' for t in T))
print('t',T)
