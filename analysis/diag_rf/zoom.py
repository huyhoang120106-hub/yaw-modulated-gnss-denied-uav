import sys,numpy as np
from scipy.io import loadmat
m=loadmat(sys.argv[1],simplify_cells=True); d=loadmat(sys.argv[2]); a0,a1=map(float,sys.argv[3:5]); kg=d['kg'].ravel(); kc=int(m['kc']); o=m['o']; k=np.asarray(o['k']).astype(int); s=(k-kc)*.005; q=d['q'].T; acc=d['acc']; gy=np.degrees(d['gyro']); km=d['km'].ravel(); kb=d['kb'].ravel()
for j in np.where((s>=a0)&(s<=a1))[0]:
    i=min(np.searchsorted(kg,k[j]),kg.size-1); w,x,y,z=q[i]/np.linalg.norm(q[i]); Rv=np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]]); R=o['R'][:,j].reshape(3,3,order='F')
    A=acc[:,k[j]-40:k[j]]; G=gy[:,k[j]-40:k[j]]; mm=(km>k[j]-40)&(km<=k[j]); bb=(kb>k[j]-40)&(kb<=k[j])
    eul=lambda R:np.degrees([np.arctan2(R[2,1],R[2,2]),-np.arcsin(np.clip(R[2,0],-1,1)),np.arctan2(R[1,0],R[0,0])]).round(1)
    print(f'{s[j]:6.1f} est v {((o["p"][:,j]-o["p"][:,j-1])/.2).round(1)} gnss v {d["zv"][:,i].round(1)} err {np.hypot(*o["e"][:,j]):6.1f} rpy est {eul(R)} veh {eul(Rv)} acc mean {A.mean(1).round(1)} sd {A.std(1).round(1)} max|g| {np.abs(G).max():4.0f} nmag {mm.sum()} nbaro {bb.sum()} zb {d["zb"].ravel()[bb].round(1)} dn {o["dn"][:,j].round(2)}')
