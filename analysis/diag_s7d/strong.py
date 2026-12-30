import sys, numpy as np, pandas as pd
S,root=sys.argv[1:3]
g=pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); x=pd.read_csv(S+'/s7v5c/s7v5c_features.csv',low_memory=False).set_index(['flyer','seed'])
L={f:x.loc[f].L20.reindex(g.index) for f in ('e2cm5','e0cm5_pool','e0cm5','iaer1005_q10','e0p_def_cm')}
d=pd.DataFrame(L); d['r']=np.log(d.e2cm5/d.e0p_def_cm); d['rp']=np.log(d.e2cm5/d.e0cm5_pool)
d=d.join(g[['class','source','u_mean_20m','sigma_u']]); e=x.loc['e2cm5'].reindex(g.index)
for c in ('law_sig','law_T','law_q'): d[c]=e[c]
m=d['class']=='strong'
num=['u_mean_20m','sigma_u','law_sig','law_T','law_q']
print('Spearman of log(L* E2 / L* PX4cm): all',d[num].corrwith(d.r,method='spearman').round(2).to_dict()); print('  strong only',d[m][num].corrwith(d.r[m],method='spearman').round(2).to_dict())
print('Spearman of L* itself, strong: E2',d[m][num].corrwith(d.e2cm5[m],method='spearman').round(2).to_dict(),'PX4cm',d[m][num].corrwith(d.e0p_def_cm[m],method='spearman').round(2).to_dict())
for v in ('u_mean_20m','sigma_u'):
    q=pd.qcut(d[v],5); print(d.groupby(q,observed=True).agg(n=('r','size'),E2=('e2cm5','median'),const=('e0cm5_pool','median'),IAE=('iaer1005_q10','median'),PX4=('e0p_def_cm','median'),r=('r',lambda z:np.exp(z.median()))).round(2).to_string())
print(d[m].groupby('source').agg(n=('r','size'),E2=('e2cm5','median'),PX4=('e0p_def_cm','median'),r=('r',lambda z:np.exp(z.median()))).round(2).to_string())
# two-way: speed at fixed gust strength
print(d.pivot_table(index=pd.qcut(d.u_mean_20m,3),columns=pd.qcut(d.sigma_u,3),values='r',aggfunc=lambda z:round(float(np.exp(z.median())),2),observed=True).to_string())
print(d.pivot_table(index=pd.qcut(d.u_mean_20m,3),columns=pd.qcut(d.sigma_u,3),values='r',aggfunc='size',observed=True).to_string())
