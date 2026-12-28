import sys,os,numpy as np,scipy.io as sio
from multiprocessing import Pool
S=sys.argv[1]; sys.path.insert(0,S+'/gap')
from run1 import Log
def one(l):
    if os.path.exists(f'{S}/gap/al/{l}.mat'): return 0
    L=Log(l); f=L.flt('e0cm5_pool'); kc=[L.kc(c) for c in range(len(L.cut))]; ke=min(max(kc)+8000+40,L.n)
    r=L.go(f,0,max(kc)+40,L.cut.max(),md=1); r2=L.go(f,0,ke,1e9,md=1)          # second: GNSS kept through the outage, only for the oracle drag of the diagnosis
    out={}
    for nm,q in (('',r),('x',r2)): E,RR,KK=q[3],q[4],q[5]; out.update({'k'+nm:E[:,0][None],'R'+nm:RR.T,'ba'+nm:KK[:,:2].T,'dn'+nm:KK[:,2:4].T})
    out['kc']=np.array(kc,float); sio.savemat(f'{S}/gap/al/{l}.mat',out,do_compression=False); return 1
if __name__=='__main__':
    ls=sorted(x[:-4] for x in os.listdir(S+'/rfdev/all')); 
    with Pool(4) as P:
        for i,_ in enumerate(P.imap_unordered(one,ls)): 
            if i%20==0: print(i,flush=True)
    print('done')
