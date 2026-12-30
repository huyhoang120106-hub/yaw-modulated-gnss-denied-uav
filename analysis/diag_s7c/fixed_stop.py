import pandas as pd, numpy as np, json
import sys; B=sys.argv[1].rstrip('/')+'/'  # folder with s7v5b_features.csv
b=json.load(open('analysis/staged/env/S7_calib_v5b.json'))
x=pd.read_csv(B+'s7v5b_features.csv'); seg=pd.read_csv('data/s7/s7_segments.csv')
print([c for c in x.columns if not c.startswith(('ds','dg','r95'))])
cl=seg['class'].values; out={}
for f in ('e2cm5','e0cm5','iaer1005','vb5','e0p_def'):
    d=x[x.flyer==f].set_index('seed').reindex(seg.seed)
    for W in (20,50):
        L=d[f'L{W}'].fillna(0).values
        k=b['flyers'][f][f'W{W}']['idx']+1
        s=d[f'ds{W}_{k}'].where(d[f'dg{W}_{k}']==0,0).fillna(0).values
        raw=d[f'ds{W}_{k}'].fillna(0).values
        # fixed stop distance, same allowance a = 17 lost
        D=np.sort(L)[17]; fx=np.where(L>=D,D,0)
        # best fixed distance per TRUE class (oracle class), 17/600 share each
        print(W,f,'self-stop mean %.1f (cv %.2f) | FIXED %.1f m -> mean %.1f | self/fixed %.3f | true run mean %.1f med %.1f, used %.2f | corr(stop,L) %.2f'%(s.mean(),raw.std()/raw.mean(),D,fx.mean(),s.mean()/fx.mean(),L.mean(),np.median(L),s.mean()/L.mean(),pd.Series(raw).corr(pd.Series(L),method='spearman')),
          'class self:',[round(s[cl==c].mean()) for c in ('light','moderate','strong')],'lost',[int((s[cl==c]==0).sum()) for c in ('light','moderate','strong')])
        out[f,W]=(s,fx)
for W in (20,50):
    best=max(out[f,W][1].mean() for f in ('iaer1005','vb5','e0p_def'))
    print(W,'e2 self / best competitor FIXED %.3f'%(out['e2cm5',W][0].mean()/best),'e2 fixed / best comp fixed %.3f'%(out['e2cm5',W][1].mean()/best), 'e2 fixed/e0cm5 fixed %.3f'%(out['e2cm5',W][1].mean()/out['e0cm5',W][1].mean()))
