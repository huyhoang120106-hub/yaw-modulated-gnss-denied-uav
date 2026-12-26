import sys,glob,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw/bud.npz'); f,s,A=z['f'],z['s'],z['A']
g=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed'); D={x:{k:a for k,a in zip(s[f==x],A[f==x])} for x in set(f)}
ks=sorted(set.intersection(*[set(D[x]) for x in D])); cls=g['class'].reindex(ks).to_numpy(); B={x:np.array([D[x][k] for k in ks]) for x in D}; w=B['e2of5'][:,2:4]
def boot(a,m,n=2000):
    r=np.random.default_rng(0); v=a[m]; v=v[np.isfinite(v)]; q=[np.sqrt((v[r.integers(0,len(v),len(v))]**2).mean()) for _ in range(n)]; return np.sqrt((v**2).mean()),*np.percentile(q,[5,95])
print('growth of the position error from the entry to 9 s, split along the airspeed (drag) direction and across it; rms m [90 %]')
E={}
for x in ('e2cm5','e0cm5_pool','vb5_q05','e0p_def','e0p_def_cm'):
    p=B[x][:,:2]; d=p[:,:,29]-p[:,:,21]; vg=(B[x][:,5:7,29]-B[x][:,5:7,21])/8; va=vg-np.nanmean(w[:,:,21:30],2); u=va/np.hypot(*va.T)[:,None]
    al=(d*u).sum(1); ac=d[:,0]*-u[:,1]+d[:,1]*u[:,0]; E[x]=(al,ac)
    print(f'{x:11s}',' | '.join(f"{c[:3]} along %.2f [%.2f, %.2f] across %.2f [%.2f, %.2f]"%(*boot(al,cls==c),*boot(ac,cls==c)) for c in ('light','moderate','strong')))
F=pd.read_csv(S+'/gh_fc/results/env/fc_flights.csv'); e=F[F.flyer=='e2cm5'].set_index('seed').reindex(ks); m=cls=='strong'
print('strong, Spearman of |early error| E2 with',{c:round(pd.Series(np.abs(E['e2cm5'][0])[m]).corr(pd.Series(np.abs(pd.to_numeric(e[c],errors='coerce').to_numpy())[m]),method='spearman'),2) for c in ('dm_err','v_err','law_sig','e_entry','tilt_max')})
print('dm_err (drag model error) by class', e.groupby(cls).dm_err.describe()[['25%','50%','75%']].round(3).to_string())
print('strong: corr of along-error between flyers', np.round(np.corrcoef(np.array([E[x][0][m] for x in E])),2).tolist())
print('strong: corr of across-error between flyers', np.round(np.corrcoef(np.array([E[x][1][m] for x in E])),2).tolist())
# does the change of the true wind since entry drive the early error?
dw=np.nanmean(w[:,:,21:30],2)-np.nanmean(w[:,:,18:22],2)
for x in ('e2cm5','vb5_q05','e0p_def_cm'):
    d=B[x][:,:2,29]-B[x][:,:2,21]; print(x,'slope and corr of the early error on the wind change', [(c,round(float((d[cls==c]*dw[cls==c]).sum()/(dw[cls==c]**2).sum()),3),round(float(np.corrcoef(d[cls==c].ravel(),dw[cls==c].ravel())[0,1]),2)) for c in ('light','moderate','strong')])
