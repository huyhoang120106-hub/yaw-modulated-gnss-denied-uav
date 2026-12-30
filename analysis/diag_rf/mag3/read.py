# read.py <scratch> <repo>: the cases of mag3.py side by side: error at 20 and 40 s, tilt, time to +-10 / +-25 m, share inside the own 95 % ellipse, safe time at equal safety
import sys,glob,os,numpy as np,pandas as pd
S,root=sys.argv[1:3]; T=pd.read_csv(root+'/analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); T=T[T.flyer=='e2cm5']; T['key']=T.log_id+'_'+T.cut.map('{:.0f}'.format); ve=T.set_index('key').vehicle
C=['head','m3','m3_w','m3_s']; R=[]
for f in sorted(glob.glob(S+'/mag3/out/*.npz')):
    z=np.load(f); k=os.path.basename(f)[:-4]; o=dict(key=k,vehicle=ve[k],tab=float(z['tab']),infl=float(z['f']),sd=float(np.sqrt((z['sd']**2).mean())/np.linalg.norm(z['B'])*57.3))
    for c in C:
        if 'E_'+c not in z: continue
        E=z['E_'+c]; t=(E[:,0]-E[0,0])*.005; e=np.hypot(E[:,1],E[:,2]); ok=np.isfinite(e); lam=(E[:,3]+E[:,5])/2+np.sqrt(((E[:,3]-E[:,5])/2)**2+E[:,4]**2); r=np.sqrt(5.991*lam)
        for s in (10,20,40):
            i=np.where((t>=s)&ok)[0]; i=i[t[i]<=s+2]; o[f'{c}_e{s}']=e[i[0]] if i.size else np.nan
            if s==40 and i.size: p=E[i[0]]; P=np.array([[p[3],p[4]],[p[4],p[5]]]); o[c+'_in']=float(p[1:3]@np.linalg.solve(P,p[1:3])<=5.991)
        for W in (10,25):
            j=np.where(ok&(e>W))[0]; tx=t[j[0]] if j.size else 60.; o[f'{c}_x{W}']=min(tx,60.); o[f'{c}_g{W}']=[min(t[np.argmax(a*r>=W)] if (a*r>=W).any() else 60.,60.) for a in np.arange(.1,10.01,.1)]
        if 't_'+c in z:
            for i,s in enumerate((10,20,40)[:len(z['t_'+c])]): o[f'{c}_t{s}']=float(np.hypot(*z['t_'+c][i,:2]))
    R.append(o)
d=pd.DataFrame(R); d=d[d[[c+'_e40' for c in C]].notna().all(1)].reset_index(drop=True); print(len(d),'outages',d.vehicle.nunique(),'vehicles; base / official table, median ratio %.3f'%(d.head_e40/d.tab).median(),'; field scatter %.2f deg median, inflation %.0f median'%(d.sd.median(),d.infl.median()))
# bootstrap over whole vehicles
g=np.random.default_rng(1); n=len(d); U=d.vehicle.unique(); rows=[np.where(d.vehicle==u)[0] for u in U]; b=[np.concatenate([rows[k] for k in g.integers(0,len(U),len(U))]) for _ in range(1000)]; ci=lambda x:'%.2f [%.2f, %.2f]'%(np.exp(np.log(x).mean()),*np.exp(np.percentile([np.log(x)[i].mean() for i in b],(5,95))))
w=(d.head_x10<=np.percentile(d.head_x10,20)).to_numpy()
def safe(c,W,i=slice(None)):
    x=d[f'{c}_x{W}'].to_numpy()[i]; G=np.array(list(d[f'{c}_g{W}']))[i]; L=~(G<x[:,None]-1e-9)&~((G>=60)&(x[:,None]>=60)); N=len(x); m=[]
    for p in (.02,.03,.04,.05): k=np.where(L.sum(0)<=np.floor(p*N+1e-9))[0]; m.append(np.where(L[:,k[0]],0,G[:,k[0]]).mean() if k.size else np.nan)
    return np.mean(m)
for c in C:
    print(f'\n{c}: error 20 s median {d[c+"_e20"].median():.1f} 90 % {d[c+"_e20"].quantile(.9):.1f} | 40 s {d[c+"_e40"].median():.1f} 90 % {d[c+"_e40"].quantile(.9):.1f} | tilt deg 10/20/40 s '+' '.join('%.2f (90 %% %.2f)'%(d[f'{c}_t{s}'].median(),d[f'{c}_t{s}'].quantile(.9)) for s in (10,20,40))+f' | inside own 95 % {100*d[c+"_in"].mean():.0f} %')
    if c!='head': print('   error / heading only: 20 s',ci((d[c+'_e20']/d.head_e20).to_numpy()),' 40 s',ci((d[c+'_e40']/d.head_e40).to_numpy()),' worst fifth at 20 s: median %.1f -> %.1f m'%(d.head_e20[w].median(),d[c+'_e20'][w].median()))
    for W in (10,25):
        x=d[f'{c}_x{W}'].to_numpy(); q=safe(c,W)/safe('head',W); z=[safe(c,W,i)/safe('head',W,i) for i in b[:300]] if c!='head' else [1.]
        print(f'   +-{W} m: time to the exit 5 % {np.percentile(x,5):.1f} 10 % {np.percentile(x,10):.1f} median {np.median(x):.1f} s; safe time at equal safety {safe(c,W):.1f} s, / heading only {q:.3f} [{np.percentile(z,5):.3f}, {np.percentile(z,95):.3f}]')
