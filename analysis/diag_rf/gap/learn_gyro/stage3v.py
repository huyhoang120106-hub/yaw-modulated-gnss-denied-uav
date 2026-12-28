# one outage per vehicle: how fast the tilt goes wrong after the cut, against the filter's own claim; and what a larger gyro noise does (exploration, dev only)
import sys,os,glob,numpy as np,pandas as pd,scipy.io as sio
from multiprocessing import Pool
S,root=sys.argv[1:3]; sys.path.insert(0,S+'/gap/alt')
from run1 import Log
import port
from stage2 import safe
d=pd.read_csv(S+'/gap/real_clean.csv'); T=pd.read_csv(root+'/analysis/staged/env/RF_dev_outages.csv.gz'); T=T[T.flyer=='e2cm5']; sel=d.sort_values(['log_id','cut']).groupby('vehicle').sample(1,random_state=5)
MULT=sys.argv[3].split(',')       # e.g. v27 = GNSS velocity variance x 27 ; a10 = accelerometer noise x 10 ; g10 = gyro noise x 10 ; joined with +
def setp(f,m):
    for z in m.split('+'):
        k,w=z[0],float(z[1:])
        if k=='e': f['par'][24]=w
        elif k=='v': f['Rv']=f['Rv']*w
        elif k=='a': f['par'][21]*=w
        elif k=='g': f['par'][12]*=w
        elif k=='p': f['Rg']=f['Rg']*w
        elif k=='b': f['par'][16:19]*=w
        elif k=='q': f['par'][11]=w
def tl(A,B): return np.array([port.qlog(port.qmul(a[6:10],np.array([b[6],-b[7],-b[8],-b[9]]))) for a,b in zip(A,B)])
def one(r):
    L=Log(r.log_id); t=T[T.log_id==r.log_id].sort_values('cut').reset_index(drop=True); c=int(np.where(t.cut==r.cut)[0][0]); q=t.loc[c]; V=sio.loadmat(f'{S}/gap/vehp/{r.log_id}.mat',squeeze_me=True,struct_as_record=False)['V']; v=getattr(V,f'c{c+1}'); cal=dict(ok=bool(v.ok),form=str(v.form),c=v.c,sig_rel=v.sig_rel,off=v.off); kc=L.kc(c); ke=min(kc+8040,L.n); out=[]
    for m in MULT:
        f=L.flt('e2cm5',(q.law_sig,q.law_T,q.law_q)); setp(f,m); L.cal(f,cal); a=safe(L.go,f,0,kc,1e9); o=dict(vehicle=r.vehicle,log_id=r.log_id,cut=r.cut,m=m,tab=q.e40)
        if a is None: out.append(o); continue
        g=dict(f); g['x'],g['P'],g['st']=a[0],np.ascontiguousarray(a[1]),a[2]; o['sth']=np.degrees(np.sqrt(a[1][6,6]+a[1][7,7])); b=safe(L.go,g,kc,ke,-1.,keep=True)
        if b is not None:
            for s in (20,40):
                e=b[3]; i=np.where((e[:,0]>=kc+s*200)&np.isfinite(e[:,1]))[0]
                if i.size: z=e[i[0]]; p=z[1:3]; C=np.array([[z[3],z[4]],[z[4],z[5]]]); o[f'e{s}']=np.hypot(*p); o[f'n{s}']=p@np.linalg.solve(C,p); o[f'l{s}']=np.log(np.linalg.det(C))
            o['dSg']=100*np.abs(b[0][35:39]).max(); o['pSg']=100*np.sqrt(np.diag(b[1])[34:38]).max(); o['c']=100*np.abs(b[0][26:28]).max(); o['pc']=100*np.sqrt(np.diag(b[1])[25:27]).max(); o['sth40']=np.degrees(np.sqrt(b[1][6,6]+b[1][7,7]))
        if False:
            ref=safe(L.go,g,kc,ke,1e9,keep=True); nd=safe(L.go,g,kc,ke,-1.,md=1,keep=True)
            if ref is not None and b is not None and nd is not None:
                X=ref[6]; k=[1999,3999,7999]; k=[i for i in k if i<len(X)]; e2=tl(b[6][k],X[k]); en=tl(nd[6][k],X[k])
                for i,s in enumerate((10,20,40)[:len(k)]): o[f'tilt{s}']=np.degrees(np.hypot(*e2[i,:2])); o[f'gy{s}']=np.degrees(np.hypot(*en[i,:2])); o[f'yaw{s}']=np.degrees(abs(e2[i,2]))
                w=L.gyro[:,kc:ke]; o['rot']=np.degrees(np.abs(w[:2]).sum()*.005); o['rotz']=np.degrees(np.abs(w[2]).sum()*.005); lp=w[:, :(w.shape[1]//40)*40].reshape(3,-1,40).mean(2); o['rotlp']=np.degrees(np.abs(lp[:2]).sum()*.2); o['gyvib']=np.degrees(np.std(np.diff(w[:2],axis=1))/np.sqrt(2)); o['dbg']=np.degrees(np.hypot(*(X[-1,13:15]-g['x'][13:15]))); o['net']=np.degrees(np.ptp(np.unwrap(np.arctan2(2*(X[:,6]*X[:,9]+X[:,7]*X[:,8]),1-2*(X[:,8]**2+X[:,9]**2)))))
        out.append(o)
    pd.DataFrame(out).to_csv(f"{S}/gap/s3/{r.log_id}_{r.cut:.0f}_{sys.argv[4]}.csv",index=False)
if __name__=='__main__':
    with Pool(4) as P: P.map(one,[x for _,x in sel[['vehicle','log_id','cut']].iterrows()],chunksize=1)
    print('done',len(sel))
