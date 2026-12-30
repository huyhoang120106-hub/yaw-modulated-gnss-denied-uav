# Attempts to refute: (1) simpler predictors of the flown distance, (2) wrong sensor numbers in the formula, (3) the formula inside one wind class and one site, (4) laws shuffled between flights
import sys, numpy as np, pandas as pd, importlib.util, io, contextlib
S, root = sys.argv[1:3]; src = open(root+'/analysis/diag_next/range_formula.py').read().split('def show')[0]; exec(src)
f = pd.read_csv(S+'/s7v5d/s7v5d_features.csv'); f = f[f.flyer == 'e2cm5'].set_index('seed').sort_index(); s = pd.read_csv(root+'/data/s7/s7_segments.csv').set_index('seed').reindex(f.index); w = pd.read_csv(S+'/rival/s7_wstd.csv')
w = w[w.flyer == 'e2cm5'].set_index('seed') if 'flyer' in w else w.set_index('seed'); w = w.reindex(f.index); L = f[['law_sig', 'law_T', 'law_q']].to_numpy(); t = (np.arange(1600)+1)*.25
def pred(L, e): G = growth(L); h = G > e; return np.where(h.any(0), t[h.argmax(0)], 400.)*5
def line(n, p, a): p, a = np.asarray(p, float), np.asarray(a, float); k = np.isfinite(p) & np.isfinite(a) & (a > 0); r = a[k]/p[k]; return f'{n:34s} n {k.sum():3d} rank corr {pd.Series(p[k]).corr(pd.Series(a[k]), method="spearman"):+.2f} | flown/predicted median {np.median(r):.2f}, middle half {np.percentile(r, 25):.2f}-{np.percentile(r, 75):.2f}'
site = s.source.str.split('_').str[0]
for W, e in ((20, 10.), (50, 25.)):
    a = f[f'L{W}'].to_numpy(); p = pred(L, e); print('+-%d m' % e); print(' ', line('formula', p, a))
    for c in ['s60']: x = w[c].to_numpy(float); print('   simple predictor 1/%s: rank corr %+.2f' % (c, pd.Series(-x).corr(pd.Series(a), method='spearman')))
    print('   simple predictor 1/wind mean: rank corr %+.2f, 1/sigma_u of the segment %+.2f' % tuple(pd.Series(-s[c].to_numpy(float)).corr(pd.Series(a), method='spearman') for c in ('u_mean_20m', 'sigma_u')))
    for n, m in [(c, (s['class'] == c).to_numpy()) for c in ('light', 'moderate', 'strong')]+[(c, (site == c).to_numpy()) for c in ('wfip2', 'asit', 'motus')]: print(' ', line(n, p[m], a[m]))
    med = pred(np.median(L, 0)[None], e)[0]; print(' ', line('one median law for all flights', np.full(len(a), med), a))
base = QA, SL
for q, l in ((.0047, .4), (.019, .4), (.0095, .28), (.0095, .57)): QA, SL = q, l; print('sensor numbers QA %.4f SL %.2f:' % (q, l), ' | '.join(line('+-%d m' % e, pred(L, e), f[f'L{W}']) for W, e in ((20, 10.), (50, 25.))))
