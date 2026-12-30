# Diagnosis after the run crc (exploratory, no rule): how often the drag scale of the Crocoll builds is unphysical at the entry, and the ratio without those flights.
# python3 -I crc_drag_sign.py <scratch with gh_crc/results/env> <V5_dev_segments.csv>
import sys, numpy as np, pandas as pd
S=sys.argv[1]; seg=pd.read_csv(sys.argv[2]).set_index('seed'); fo=seg.fold.to_numpy(); dayc=seg.source+'_'+seg.day.astype(str)
A=pd.read_csv(S+'/gh_crc/results/env/crc_features.csv'); F=pd.read_csv(S+'/gh_crc/results/env/crc_flights.csv')
G={n:g.set_index('seed').loc[seg.index] for n,g in A.groupby('flyer')}
def score(g,W,keep):
    ds=g[[f'ds{W}_{j}' for j in range(1,41)]].to_numpy(float); fl=g[[f'dg{W}_{j}' for j in range(1,41)]].to_numpy()==1; Sd=np.where(fl,0,ds); s=np.full(len(g),np.nan); l=0
    for k in (0,1):
        tr,te=(fo!=k)&keep,(fo==k)&keep; a=int(0.05*tr.sum()+1e-9); ok=[j for j in range(40) if fl[tr,j].sum()<=a] or [39]; j=max(ok,key=lambda j:(Sd[tr,j].mean(),-j)); s[te]=Sd[te,j]; l+=fl[te,j].sum()
    return s,l
print('flights with a drag scale <= 0 / outside 0.3-3 at the entry; by class (0 / out)')
for n in ('crc5','crc5n','crc5n_pool','crc5x_pool'):
    g=G[n]; k=g[['kd1','kd2']]; neg=(k<=0).any(axis=1); out=((k<0.3)|(k>3)).any(axis=1)
    print('%-11s neg %3d  out %3d'%(n,neg.sum(),out.sum()),{c:(int(neg[seg['class']==c].sum()),int(out[seg['class']==c].sum()),int((seg['class']==c).sum())) for c in ('light','moderate','strong')},
      '| median L20 neg %.0f sane %.0f'%(g.L20[neg].median(),g.L20[~out].median()), '| e2 on the same flights %.0f / %.0f'%(G['e2cm5'].L20[neg].median(),G['e2cm5'].L20[~out].median()))
    for W in (20,50):
        keep=(~out).to_numpy(); a,la=score(G['e2cm5'],W,keep); b,lb=score(g,W,keep); print('      W %d sane-drag flights only (n %d): e2 %.1f (lost %d) / it %.1f (lost %d) = %.3f'%(W,keep.sum(),np.nansum(a)/keep.sum(),la,np.nansum(b)/keep.sum(),lb,np.nansum(a)/np.nansum(b)))
g=G['crc5']; bad=(g[['kd1','kd2']]<=0).any(axis=1); q=F[(F.flyer=='crc5')].set_index('seed').loc[g.index[bad]]
print(g[bad][['cls','kd1','kd2','L20']].head(12).round(2).to_string()); print(q[['v_err','e_entry','tilt_max']].describe().round(2).to_string())
