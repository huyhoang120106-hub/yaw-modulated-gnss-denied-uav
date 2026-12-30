# Independent recheck of XSITE: own code from the raw tables (no import from the evaluator), own bootstrap with another generator. Usage: xsite_indep.py s7v5d_features.csv s8_features.csv <repo root>
import sys, numpy as np, pandas as pd
fa, fb, root = pd.read_csv(sys.argv[1]).set_index(['flyer', 'seed']), pd.read_csv(sys.argv[2]).set_index(['flyer', 'seed']), sys.argv[3]
a = pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed'); b = pd.read_csv(root+'/analysis/staged/env/S8_flights.csv').drop_duplicates('seed').set_index('seed')
for x in (a, b): x['h'] = [s.split('_')[0] for s in x.source]; x['d'] = x.h+x.day.astype(str)
FL = ['e2cm5', 'iaer1005', 'vb5', 'e0cm5', 'e0cm5_pool', 'iaer1005_q10', 'vb5_q05', 'e0p_def', 'e0p_def_cm', 'e0p_def_hd']; H = ['wfip2', 'asit', 'motus']
def get(ft, f, seeds, W):
    x = ft.loc[f].reindex(seeds); stop = x[[f'ds{W}_{j}' for j in range(1, 41)]].to_numpy(); bad = x[[f'dg{W}_{j}' for j in range(1, 41)]].to_numpy(); l = ~(bad == 0) | np.isnan(stop); return l, np.where(l, 0, stop)
def score(sa, sb):
    out = {}
    for f in FL:
        w, d = [], []
        for h in H:
            i = sa[a.h.loc[sa].to_numpy() == h]; k = sb[b.h.loc[sb].to_numpy() != h]; n = LA[f][pa(i)].sum(0); c = np.flatnonzero(n <= 17*len(i)//600); c = c[0] if len(c) else 39
            w.append(LB[f][pb(k), c].mean()); d.append(SB[f][pb(k), c].mean())
        out[f] = max(w), np.mean(d)
    return out
def redraw(t, r):
    s = []
    for h in H:
        g = t[t.h == h]; ds = g.d.unique(); G = {k: v.index.to_numpy() for k, v in g.groupby('d')}; s += [G[k] for k in r.choice(ds, len(ds))]
    return np.concatenate(s)
pa, pb = pd.Series(range(600), a.index), pd.Series(range(600), b.index); pa = pa.to_dict(); pb = pb.to_dict(); pa = np.vectorize(pa.get); pb = np.vectorize(pb.get); r = np.random.RandomState(7)
for W in (20, 50):
    LA = {f: get(fa, f, a.index, W)[0] for f in FL}; LB, SB = {}, {}
    for f in FL: LB[f], SB[f] = get(fb, f, b.index, W)
    p = score(a.index.to_numpy(), b.index.to_numpy()); R = [score(redraw(a, r), redraw(b, r)) for _ in range(400)]; q = lambda x: np.round(np.percentile(x, [5, 95]), 3)
    print('W', W); print('  e2cm5 worst home %.1f %%, mean %.1f m' % (100*p['e2cm5'][0], p['e2cm5'][1]))
    for f in FL[1:]: print('  %-13s worst %.1f %% | minus E2 %+.1f points' % (f, 100*p[f][0], 100*(p[f][0]-p['e2cm5'][0])), 100*q([x[f][0]-x['e2cm5'][0] for x in R]), '| distance E2 / it %.3f' % (p['e2cm5'][1]/p[f][1]), q([x['e2cm5'][1]/x[f][1] for x in R]))
