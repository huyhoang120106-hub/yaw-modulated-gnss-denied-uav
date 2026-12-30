import re,glob,numpy as np
from concurrent.futures import ProcessPoolExecutor
from growth import one
if __name__=='__main__':
    fs=[f for f in glob.glob('all/*.mat') if re.search('e2cm5|e2oi5|e2of5',f)]
    with ProcessPoolExecutor(3) as ex: rows=list(ex.map(one,fs,chunksize=10))
    D={f:{r[1]:r[2:] for r in rows if r[0]==f} for f in ('e2cm5','e2oi5','e2of5')}
    ks=sorted(D['e2of5']); wt={k:D['e2of5'][k][1] for k in ks}
    print('true wind change |w(t)-w(1)| median at 5,10,20,40:',[round(float(np.nanmedian([np.hypot(*(wt[k][:,t]-wt[k][:,1])) for k in ks])),2) for t in (5,10,20,40)])
    for f in ('e2cm5','e2oi5'):
        for a,b in ((2,10),(10,20),(20,40)):
            X,Y=[],[]
            for k in ks:
                p=D[f][k][0][:2]; dw=(D[f][k][1]-wt[k])
                v=(p[:,b]-p[:,a])/(b-a); m=dw[:,a:b+1].mean(1)
                if np.isfinite(v).all() and np.isfinite(m).all(): X+=list(m); Y+=list(v)
            X,Y=np.array(X),np.array(Y)
            print(f,f'{a}-{b} s','n',len(X),'corr(vel err, wind-est err) %.2f slope %.2f'%(np.corrcoef(X,Y)[0,1],(X@Y)/(X@X)),'rms wind err %.2f vel err %.2f'%(np.sqrt((X**2).mean()),np.sqrt((Y**2).mean())))
        # sign check: does the estimate follow the true wind change?
        X=np.concatenate([wt[k][:,20]-wt[k][:,1] for k in ks]); Y=np.concatenate([D[f][k][1][:,20]-D[f][k][1][:,1] for k in ks]); m=np.isfinite(X)&np.isfinite(Y)
        print(f,'share of the true wind change over 1-20 s seen by the estimate: slope %.2f corr %.2f'%((X[m]@Y[m])/(X[m]@X[m]),np.corrcoef(X[m],Y[m])[0,1]))
