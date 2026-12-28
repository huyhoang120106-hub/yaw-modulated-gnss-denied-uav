# dev half only: what the vehicle did in the 40 s after each cut, and an offline "observed wind" from logged velocity, logged attitude and the accelerometer
import sys,glob,os,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S=sys.argv[1]
T=pd.read_csv('analysis/staged/env/RF_dev_outages.csv.gz',dtype={'vehicle':str}); E=T[T.flyer=='e2cm5']
def rot(q):
    w,x,y,z=q; return np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
def one(l):
    m=sio.loadmat(S+'/rfdev/all/'+l+'.mat'); kg=m['kg'].ravel(); tl=m['t_last'].ravel(); cut=m['cut'].ravel(); v=m['zv'][:2]; q=m['q']; R=rot(q); acc=m['acc']; g=float(m['g'].squeeze())
    n=min(len(kg),acc.shape[1]//40); A=np.array([acc[:2,max(0,40*j-20):40*j+20].mean(1) for j in range(n)]).T; dt=.2
    yaw=np.unwrap(np.arctan2(R[1,0],R[0,0])); tilt=np.degrees(np.arccos(np.clip(R[2,2],-1,1))); out=[]
    for c,(r,cc) in enumerate(zip(E[E.log_id==l].sort_values('cut').itertuples(),cut)):
        j=int(np.where(tl<=cc)[0][-1]); p=slice(j,min(j+200,n)); b=slice(max(0,j-1500),j)
        vs=np.hypot(*v); k=np.array([r.k5x,r.k5y])*5/5
        out.append(dict(log_id=l,cut=r.cut,e20=r.e20,e40=r.e40,vm=np.nanmean(vs[p]),vsd=np.nanstd(v[:,p],axis=1).max(),vsd_pre=np.nanstd(v[:,b],axis=1).max(),dv=np.nanmax(np.hypot(*(v[:,p]-v[:,[j]]))),
            yaw_rng=np.degrees(np.ptp(yaw[p])),yaw_dev=np.degrees(np.abs(yaw[p]-yaw[j]).max()),course=np.nan,tilt=np.nanmean(tilt[p]),tiltmax=np.nanmax(tilt[p]),dist=np.nansum(vs[p])*dt,amag=np.abs(A[:,p]).mean()))
    return out
if __name__=='__main__':
    with Pool(4) as P: d=pd.DataFrame([x for y in P.map(one,sorted(E.log_id.unique())) for x in y])
    d=d.merge(E.drop(columns=['e20','e40']),on=['log_id','cut']); d.to_csv(S+'/gap/feat.csv',index=False)
    ok=T[T.mag_sd<=20]; bad=ok.assign(b=~(ok.pre95<=3)).groupby(['log_id','cut']).b.any(); d=d[(d.mag_sd<=20)]; d=d[~bad.reindex(pd.MultiIndex.from_frame(d[['log_id','cut']])).to_numpy()]
    y=np.log(d.e40.clip(2,500).fillna(500)); print(len(d))
    for c in ('vm','dist','vsd','dv','yaw_rng','yaw_dev','tilt','tiltmax','amag','vsd_pre','law_sig','k5x','sigx','sigy','sig','mag_sd','delay','known_imu','t_pre'):
        if c in d: 
            z=d[c].astype(float); q=pd.qcut(z.rank(method='first'),3,labels=False); print(f'{c:9s} rank corr with e40 {pd.Series(y).corr(z,method="spearman"):+.2f} | median e40 by third',[round(d.e40[q==i].median(),1) for i in range(3)],'| edges',np.round(z.quantile([0,1/3,2/3,1]).to_numpy(),2))
    s=(d.yaw_dev<15)&(d.dv<1.5); print('nearly straight and steady:',s.sum(),'median e40',d.e40[s].median().round(1),'| rest',d.e40[~s].median().round(1))
