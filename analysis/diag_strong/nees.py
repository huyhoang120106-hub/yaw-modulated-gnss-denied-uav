import sys,numpy as np,pandas as pd,glob,re,scipy.io as io
S,root=sys.argv[1:3]; z=np.load(S+'/sw/bud.npz'); f,s,A=z['f'],z['s'],z['A']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); D={x:{k:a for k,a in zip(s[f==x],A[f==x])} for x in set(f)}
ks=sorted(set.intersection(*[set(D[x]) for x in D])); cls=g['class'].reindex(ks).to_numpy(); B={x:np.array([D[x][k] for k in ks]) for x in D}
T=[5,8,12,16,20,25,30,40,50]
print('own position sigma per axis (rms) and rms error per axis: ratio err/sigma; 1 = honest, <1 cautious; and own velocity sigma proxy = d sigma/dt')
for c in ('light','moderate','strong'):
    m=cls==c
    for x in ('e2cm5','e0cm5_pool','vb5_q05','e0p_def_cm'):
        p=B[x][m][:,:2]; sg=B[x][m][:,7]
        r=[np.sqrt(np.nanmean((p[:,0,20+t]**2+p[:,1,20+t]**2)/2)/np.nanmean(sg[:,20+t]**2)) for t in T]
        ds=[np.sqrt(np.nanmean((sg[:,20+t]-sg[:,20+t-1])**2)) for t in T]
        print(f'{c:9s}{x:11s} err/sigma',' '.join(f'{q:5.2f}' for q in r),' | dsigma/dt',' '.join(f'{q:5.2f}' for q in ds))
# wind: true wind from the oracle e2of5's estimate (it is given the true wind after the entry)
w=B['e2of5'][:,2:4]
for c in ('light','moderate','strong'):
    m=cls==c; out=[]
    for x in ('e2cm5','e0cm5_pool'):
        e=B[x][m][:,2:4]-w[m]; v=np.diff(B[x][m][:,:2],axis=2)
        out.append(x+' rms wind-est err '+' '.join(f'{np.sqrt(np.nanmean((e[:,:,20+t]**2).sum(1))):.2f}' for t in T)+' | slope v_err on wind err '+' '.join(f'{np.nansum(v[:,:,20+t-1]*e[:,:,20+t])/np.nansum(e[:,:,20+t]**2):.2f}' for t in T))
    ch=w[m]-w[m][:,:,21:22]; print(c,'true wind change since entry rms',' '.join(f'{np.sqrt(np.nanmean((ch[:,:,20+t]**2).sum(1))):.2f}' for t in T)); print('   '+'\n   '.join(out))
