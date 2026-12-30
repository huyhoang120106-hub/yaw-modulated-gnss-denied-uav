import glob,sys,numpy as np
from scipy.io import loadmat
O=[]
for f in sorted(glob.glob(sys.argv[1]+'/*.mat')):
    d=loadmat(f); kg=d['kg'].ravel(); q=d['q'].T; q=q/np.linalg.norm(q,axis=1,keepdims=True); v=d['zv']; g=float(d['g'].ravel()[0]); acc=d['acc']; gy=d['gyro']; n=int(d['n'].ravel()[0]); c=float(d['cut'].ravel()[0])
    w,x,y,z=q.T; R=np.array([[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y)],[2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x)],[2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)]])
    j=np.where((kg>=40)&(kg<=n-40))[0]; j=j[1:-1]
    C=np.cumsum(np.hstack([np.zeros((3,1)),acc]),1); A=(C[:,kg[j]+20]-C[:,kg[j]-20])/40                      # mean specific force, body, 0.2 s about the epoch
    a=(v[:,j+1]-v[:,j-1])/((kg[j+1]-kg[j-1])*.005); F=np.einsum('jik,jk->ik',R[:,:,j],a-np.array([[0],[0],[g]]))     # expected from the vehicle's own attitude and GNSS velocity
    e=A-F; m=np.isfinite(e).all(0); s=np.array([acc[:,k:k+200].std(1) for k in range(2000,min(n,40000)-200,2000)]).mean(0)
    O.append((f.split('/')[-1][:8],np.median(e[:,m],1),s,np.linalg.norm(A[:,m],axis=0).mean(),int(d['acc_id'].ravel()[0])>>16&255,float(d['delay'].ravel()[0])))
for o in sorted(O,key=lambda o:-np.abs(o[1]).max())[:14]: print(o[0],'median acc - expected',o[1].round(2),'std in 1 s',o[2].round(1),'|f|',round(o[3],2),hex(o[4]),o[5])
B=np.array([np.abs(o[1]).max() for o in O]); V=np.array([o[2].max() for o in O]); print(len(O),'largest median residual, quantiles 50 75 90 95 100',np.percentile(B,[50,75,90,95,100]).round(2),'; vibration std 50 75 90 100',np.percentile(V,[50,75,90,100]).round(1))
for o in O:
    if o[0].startswith('2bdb1be2'): print('THIS',o[0],o[1].round(2),o[2].round(1),round(o[3],2),hex(o[4]))
