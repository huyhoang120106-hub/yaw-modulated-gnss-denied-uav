import sys,numpy as np,pandas as pd,scipy.io as io
S,root=sys.argv[1:3]; z=np.load(S+'/sw6/claim7.npz'); f,s,A,W=z['f'],z['s'],z['A'],z['W']; g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed')
ix={(a,int(b)):i for i,(a,b) in enumerate(zip(f,s))}; I=[i for i in range(len(f)) if f[i]=='e2cm5']; Z=np.array([[(A[i][ax,15]-A[i][ax,0])/np.sqrt(A[i][2+ax,15]) for ax in (0,1)] for i in I]); m=np.abs(Z).max(1); o=np.argsort(-m)[:14]
print('top |z| at 15 s over all 597 flights; share |z|>2.5:',round(float((np.abs(Z)>2.5).mean()),4),'(Gauss 0.012), >3:',round(float((np.abs(Z)>3).mean()),4),'(0.0027)')
for j in o:
    i=I[j]; sd=int(s[i]); ax=int(np.argmax(np.abs(Z[j]))); q=lambda x: ix.get((x,sd)); r=io.loadmat(f'{S}/s7bparts/all/s7_e2cm5_{sd}.mat',squeeze_me=True,struct_as_record=False)['r'].env; c=r.e1cal
    dw=W[i][ax,1:17].mean()-W[i][ax,0]
    line=f"{sd} {g['class'][sd]:8s}{g['source'][sd][:6]} {g['vib'][sd]:5s} axis {'NE'[ax]} z {Z[j][ax]:+.1f} growth m: E2 {A[i][ax,15]-A[i][ax,0]:+.1f}"
    for x in ('e0cm5','e0p_def_cm'):
        k=q(x); line+=f" {x} {A[k][ax,15]-A[k][ax,0]:+.1f}" if k is not None else f' {x} -'
    print(line+f" | wind change on axis {dw:+.1f}, wind before {np.round(W[i][:,0],1)} | cal ok {int(c.ok)} form {c.form} D1 {np.round(np.diag(r.dm_entry.D1)[:2],2)} D2 {np.round(np.diag(r.dm_entry.D2)[:2],3)} sig_rel {np.round(c.sig_rel,3)} b {np.round(c.b,2)} rmse {np.round(np.ravel(c.rmse_hold),2)} tilt {np.degrees(A[i][4,1:16]).mean():.0f} law {r.e2law.sig:.2f} {r.e2law.T:.1f} {r.e2law.q:.3f} | wind_hat err {A[i][5+ax,0]-W[i][ax,0]:+.2f}")
