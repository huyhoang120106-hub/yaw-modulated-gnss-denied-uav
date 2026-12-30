import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw/bud.npz'); f,s,A=z['f'],z['s'],z['A']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); D={x:{k:a for k,a in zip(s[f==x],A[f==x])} for x in set(f)}
ks=sorted(set.intersection(*[set(D[x]) for x in D])); cls=g['class'].reindex(ks).to_numpy(); B={x:np.array([D[x][k] for k in ks]) for x in D}
w=B['e2of5'][:,2:4]
print('one-second change of the position error regressed on (a) the one-second change of the TRUE wind [s, lever] and (b) the wind-estimate error [s]; R2; rms jump m')
for c in ('light','moderate','strong'):
    m=cls==c
    for x in ('e2cm5','e0cm5_pool','vb5_q05','e0p_def_cm'):
        o=[]
        for a,b in ((3,8),(8,13),(13,18),(18,24),(24,32)):
            ix=np.arange(20+a,20+b); dp=(B[x][m][:,:2,1:]-B[x][m][:,:2,:-1])[:,:,ix-1].ravel(); dw=(w[m][:,:,1:]-w[m][:,:,:-1])[:,:,ix-1].ravel(); we=(B[x][m][:,2:4]-w[m])[:,:,ix].ravel()
            k=np.isfinite(dp)&np.isfinite(dw)&np.isfinite(we); X=np.c_[dw,we][k]; y=dp[k]; q,*_=np.linalg.lstsq(X,y,rcond=None); r=1-((y-X@q)**2).sum()/(y**2).sum()
            o.append(f'{a}-{b}s: {q[0]:5.2f} {q[1]:5.2f} R2 {r:.2f} rms {np.sqrt((y**2).mean()):.2f}')
        print(f'{c[:3]} {x:11s}',' | '.join(o))
print('rms one-second true wind change per axis',{c:round(float(np.sqrt(np.nanmean(np.diff(w[cls==c][:,:,21:60],axis=2)**2))),2) for c in ('light','moderate','strong')})
