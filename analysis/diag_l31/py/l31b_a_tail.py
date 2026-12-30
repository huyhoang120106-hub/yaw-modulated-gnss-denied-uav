# L31b diagnosis (analysis/staged/env/L31b_diag.md) part (a): lower tail of e2cm3 L20, pairs with e0cm3 and e0p_def, features; and the seed rule of the flights.
# env: L31_FEATURES_DIR (s7_features.csv), L31_REPO (repo root, for data/s7/s7_segments.csv). Run: python3 l31b_a_tail.py
import os
import pandas as pd, numpy as np
S = os.environ['L31_FEATURES_DIR']; R = os.environ['L31_REPO']
f = pd.read_csv(os.path.join(S, 's7_features.csv')); seg = pd.read_csv(os.path.join(R, 'data/s7/s7_segments.csv')).set_index('seed')
w = {fl: f[f.flyer == fl].set_index('seed') for fl in ['e2cm3', 'e0cm3', 'e0p_def']}
e = w['e2cm3']
pm = w['e0p_def'].L20.median(); print('e0p_def L20 median', pm, 'n', int(w['e0p_def'].L20.notna().sum()))
print('e2cm3 L20 q2.5 %.2f q5 %.2f' % (e.L20.quantile(.025), e.L20.quantile(.05)))
j = pd.DataFrame({'e2': e.L20, 'c3': w['e0cm3'].L20, 'p': w['e0p_def'].L20, 'cls': e.cls, 'sig': e.law_sig, 'T': e.law_T, 'q': e.law_q, 'wh': np.hypot(e.wh_n, e.wh_e)}).join(seg[['source', 'day', 'sigma_u']])
tail = j[j.e2 <= j.e2.quantile(.05)].sort_values('e2')
print(tail.round(2).to_string())
print('tail members in e0cm3 own lowest 5 %:', (j.c3.reindex(tail.index) <= j.c3.quantile(.05)).mean(), ' e0p_def below its median:', (tail.p < j.p.median()).mean())
print('median e2/e0cm3 ratio: tail %.3f all %.3f' % ((tail.e2 / tail.c3).median(), (j.e2 / j.c3).median()))
for k in ['sig', 'T', 'q', 'wh', 'sigma_u']:
    print(k, 'tail median %.3f rest median %.3f' % (tail[k].median(), j.drop(tail.index)[k].median()))
for b in [pd.qcut(j.sig, 4), pd.qcut(j.wh, 4), j.cls, j.source]:
    g = j.assign(t_e2=j.e2 <= j.e2.quantile(.05), t_c3=j.c3 <= j.c3.quantile(.05), t_p=j.p <= j.p.quantile(.05)).groupby(b, observed=True)[['t_e2', 't_c3', 't_p']].mean().round(3)
    print(g)
c = j[j.p >= pm].sort_values('e2').head(6)
print('FLIGHT RULE seeds:', list(c.index))
