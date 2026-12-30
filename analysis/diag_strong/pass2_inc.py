# growth of the position error over the first seconds after the loss (rms of e(t0+n)-e(t0), t0 = first sample after the entry), and the same for the change in the seconds: separates an error present at the loss (linear from the first second) from one built up afterwards
import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]; z=np.load(S+'/sw6/claim7.npz'); f,s,A,W=z['f'],z['s'],z['A'],z['W']; g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); c=g['class'].reindex(s).to_numpy(); r=lambda x: np.sqrt((x**2).mean(0))
for ax,nm in ((0,'N'),(1,'E')):
    for k in ('light','moderate','strong'):
        for x in ('e2cm5','e0cm5','e0p_def_cm'):
            q=(f==x)&(c==k); d=A[q][:,ax]; v=np.diff(d,axis=1)
            a=v[:,0]; o=[np.corrcoef(a,v[:,j])[0,1] for j in (1,2,4,7)]
            print(f'{nm} {k:9s}{x:11s} speed error (1 s differences) at 0.5 1.5 2.5 4.5 7.5 9.5 s: {np.round(r(v[:,[0,1,2,4,7,9]]),3)} | correlation of the first with the 2nd 3rd 5th 8th {np.round(o,2)}')
