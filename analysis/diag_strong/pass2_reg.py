import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw6/claim7.npz'); f,s,A,W=z['f'],z['s'],z['A'],z['W']; g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); c=g['class'].reindex(s).to_numpy(); src=g['source'].reindex(s).to_numpy(); vib=g['vib'].reindex(s).to_numpy(); rs=lambda x: np.sqrt((x**2).mean())
F=pd.read_csv(S+'/gh_s7b/dl/results/env/s7_flights.csv'); 
for x in ('e2cm5','e0cm5','e0p_def_cm'):
    q=(f==x)&(c=='strong'); a=A[q]; w=W[q]; sd=s[q]; Fx=F[F.flyer==x].set_index('seed').reindex(sd) if x!='e0p_def_cm' else None
    for ax,nm in ((0,'N'),(1,'E')):
        d=a[:,ax,15]-a[:,ax,0]; o=2+ax
        P={'dwN':w[:,0,1:17].mean(1)-w[:,0,0],'dwE':w[:,1,1:17].mean(1)-w[:,1,0],'dwD':w[:,2,1:17].mean(1)-w[:,2,0],'wD':w[:,2,1:17].mean(1),'wD_pre':w[:,2,0],'wE*dwD':w[:,1,0]*(w[:,2,1:17].mean(1)-w[:,2,0])/12,'wE':w[:,1,0],'wE_hat err':a[:,5,0]-w[:,1,0],'wN_hat err':a[:,4,0]-w[:,0,0]}
        r={k:round(float(np.corrcoef(v,d)[0,1]),2) for k,v in P.items()}; X=np.array([np.ones(len(d))]+list(P.values())).T; b,_,_,_=np.linalg.lstsq(X,d,rcond=None); R2=1-((d-X@b)**2).sum()/((d-d.mean())**2).sum()
        cw=np.abs(w[:,1,0]); t=np.quantile(cw,[1/3,2/3]); bins=[cw<=t[0],(cw>t[0])&(cw<=t[1]),cw>t[1]]
        zed=d/np.sqrt(a[:,2+ax,15])
        print(f'{x:11s}{nm} rms growth 15 s {rs(d):.2f}, corr {r} | all R2 {R2:.2f}\n      by |crosswind| tertile (edges {t.round(1)}): rms {[round(float(rs(d[k])),2) for k in bins]} err/own {[round(float(rs(zed[k])),2) for k in bins]} | by source {({k:(int((src[q]==k).sum()),round(float(rs(zed[src[q]==k])),2)) for k in sorted(set(src[q]))})} | by vib {({k:(int((vib[q]==k).sum()),round(float(rs(zed[vib[q]==k])),2)) for k in sorted(set(vib[q]))})} | median |z| {np.median(np.abs(zed)):.2f} (Gauss 0.67) top5 {np.sort(np.abs(zed))[-5:].round(1)}')
