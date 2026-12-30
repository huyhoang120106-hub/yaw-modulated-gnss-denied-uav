import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw/bud.npz'); f,s,A=z['f'],z['s'],z['A']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); D={x:{k:a for k,a in zip(s[f==x],A[f==x])} for x in set(f)}
ks=sorted(set.intersection(*[set(D[x]) for x in D])); cls=g['class'].reindex(ks).to_numpy(); B={x:np.array([D[x][k] for k in ks]) for x in D}
rs=lambda a: np.sqrt((a[np.isfinite(a)]**2).mean()); r=np.random.default_rng(0); n=len(ks); I=r.integers(0,n,(2000,n))
F=['e2cm5','e0cm5_pool','vb5_q05','iaer1005','e0p_def','e0p_def_cm']; F=[x for x in F if x in B]
for t0,t1 in ((1,9),(1,15)):
    print(f'growth of the position error {t0}-{t1} s after the entry, rms per axis [m] (90 %); North = in the plane of the magnetic field, East = across it')
    G={x:B[x][:,:2,20+t1]-B[x][:,:2,20+t0] for x in F}
    for x in F:
        print(f'{x:11s}',' | '.join('%s N %.2f E %.2f'%(c[:3],rs(G[x][cls==c][:,0]),rs(G[x][cls==c][:,1])) for c in ('light','moderate','strong')),'| all N %.2f [%.2f, %.2f] E %.2f [%.2f, %.2f]'%(rs(G[x][:,0]),*np.percentile([rs(G[x][i,0]) for i in I[:800]],[5,95]),rs(G[x][:,1]),*np.percentile([rs(G[x][i,1]) for i in I[:800]],[5,95])))
    for ax,nm in ((0,'North'),(1,'East')):
        for y in ('e0p_def','e2cm5'):
            q=[rs(G[y][i,ax])/rs(G['e0p_def_cm'][i,ax]) for i in I]; print(f'  {nm}: {y} / clean 3-axis PX4 = {rs(G[y][:,ax])/rs(G["e0p_def_cm"][:,ax]):.2f} [%.2f, %.2f]'%tuple(np.percentile(q,[5,95])))
