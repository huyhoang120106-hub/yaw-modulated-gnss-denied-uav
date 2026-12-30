import pandas as pd, numpy as np, json
import sys; B=sys.argv[1].rstrip('/')+'/'  # folder with s7v5b_features.csv (s7c_merge.py output)
a=json.load(open('analysis/staged/env/S7_calib_v5.json')); b=json.load(open('analysis/staged/env/S7_calib_v5b.json'))
print('10 old flyers identical:', all(a['flyers'][f]==b['flyers'][f] for f in a['flyers']), len(a['flyers']), 'margin', a['margin']==b['margin'], a['x_max']==b['x_max'])
x=pd.read_csv(B+'s7v5b_features.csv'); seg=pd.read_csv('data/s7/s7_segments.csv')
seg['cl']=seg.source.str[:4]+seg.day.astype(str)
S={}
for f,e in b['flyers'].items():
    d=x[x.flyer==f].set_index('seed')
    for W in (20,50):
        k=e[f'W{W}']['idx']+1
        S[f,W]=d[f'ds{W}_{k}'].where(d[f'dg{W}_{k}']==0,0).reindex(seg.seed).fillna(0).values
        assert abs(S[f,W].mean()-e[f'W{W}']['mean_S'])<1e-6
g=[np.flatnonzero(seg.cl.values==c) for c in seg.cl.unique()]
rng=np.random.default_rng(1)
idx=[np.concatenate([g[j] for j in rng.integers(0,len(g),len(g))]) for _ in range(4000)]
def r(p,q,W):
    u,v=S[p,W],S[q,W]; z=[u[i].mean()/v[i].mean() for i in idx]
    cl=' '.join('%s %.2f'%(c,u[(seg['class']==c).values].mean()/v[(seg['class']==c).values].mean()) for c in ('light','moderate','strong'))
    print(W,p+'/'+q,'%.3f [%.3f, %.3f]'%(u.mean()/v.mean(),*np.percentile(z,[5,95])),cl)
print('days',len(g))
for W in (20,50):
    for q in ('iaer1005','vb5','iaer1002','vb2','e0p_def','e0p','e0cm5'): r('e2cm5',q,W)
    for q in ('iaer1005','vb5','e0p_def'): r('e0cm5',q,W)
    r('iaer1005','iaer1002',W); r('vb5','vb2',W); r('iaer1005','e0p_def',W); r('vb5','iaer1005',W)
# matched-lost check: true run before leaving the corridor
c=[k for k in x.columns if k.startswith('L20') or k.startswith('L50')]; print(x.groupby('flyer')[c].median().round(1).to_string())
