import sys,numpy as np,pandas as pd
S,root=sys.argv[1:3]
a=pd.read_csv(S+'/gh_fc/results/env/fc_features.csv'); b=pd.read_csv(S+'/gh_c0d/results/env/c0d_features.csv')
x=pd.concat([a,b[~b.flyer.isin(a.flyer.unique())]]).pivot_table(index='seed',columns='flyer',values='L20')
g=pd.read_csv(root+'/analysis/staged/env/V5_dev_segments.csv').set_index('seed'); s=pd.read_csv(root+'/data/s3_segments.csv').set_index('seed')
sg=s.sigma_u.reindex(x.index); F=[f for f in ('e2cm5','e0cm5','e0cm5_pool','iaer1005_q10','vb5_q05','e0p_def','e0p_def_cm') if f in x]
print(x[F].groupby(pd.cut(sg,[0,.575,.819,1.147,1.452,3])).median().round(0).assign(n=x.groupby(pd.cut(sg,[0,.575,.819,1.147,1.452,3])).size()).to_string())
print(x[F].groupby(g['class'].reindex(x.index)).median().round(0).to_string())
