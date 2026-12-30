"""Tests of reh_eval.py: planted tables with and without a flight effect, needed scale by hand, violations. Run: python3 -I test_reh_eval.py"""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import reh_eval as R  # noqa: E402

C = np.arange(1, 101)/10


def row(rng, v, i, c, f, s):
    """Own radius a t^1.5 (reaches 10 m after 25 s), error = s times that."""
    r = dict(vehicle=v, log_id=i, cut=c, flyer=f, pre95=1., mag_sd=5., gnss_after=0, e20=1., e40=2.)
    for W, m in ((20, 10.), (50, 25.)):
        t = np.arange(1, 301)*.2; rad = 10*(t/25)**1.5; k = [int(np.argmax(x*rad >= m)) + 1 if (x*rad >= m).any() else 300 for x in C]
        w = np.where(s*rad >= m)[0]; r[f'tout{W}'] = t[w[0]] if len(w) else np.inf; r[f'g{W}'] = ' '.join(map(str, k))
    return r


def world(sf, so, nv=60, seed=1, n=5):
    """sf, so: spread of ln(error / own radius) between flights and between outages of a flight."""
    rng = np.random.default_rng(seed); T, H = [], []
    for v in range(nv):
        i = f'log{v}'; b = {f: sf*rng.normal() for f in R.FLYERS}; q = sf*rng.normal()
        for f in R.FLYERS:
            T.append(row(rng, f'v{v}', i, 600., f, np.exp(q + .2*b[f] + so*rng.normal())))
            H += [row(rng, None, i, 600. - 60 - 30*k, f, np.exp(q + .2*b[f] + so*rng.normal())) for k in range(n)]
    return pd.DataFrame(T), pd.DataFrame(H).drop(columns='vehicle')


def main():
    ok = []; t, h = world(.6, .25)
    # needed scale by hand: stop must come before the error passes; error = s x radius, so the needed scale is the first grid value above s
    x = pd.DataFrame([row(None, 'v', 'l', 600., 'e2cm5', s) for s in (.5, 1.04, 2.31, .05)]); G, good, ti, y = R.curves(x, 20); need = np.exp(y)
    ok += [np.all(need > [.5, 1.04, 2.31, 0]), np.all(need <= [.7, 1.2, 2.5, .3]), all(good[i, int(round(need[i]*10)) - 1:].all() for i in range(4)), all(not good[i, int(round(need[i]*10)) - 2] for i in range(3))]
    ok.append(abs(R.curves(pd.DataFrame([row(None, 'v', 'l', 600., 'e2cm5', 1e-6)]), 20)[2][0] - 60) < 1e-9)
    D = R.prepare(t, h, 20, 'e2cm5'); ok += [all(len(r) == 5 for r in D['R']), len(D['y']) == 60, all(len(r) == 2 for r in R.prepare(t, h, 20, 'e2cm5', last=2)['R'])]
    far = h.copy(); far.loc[far.cut == 540., 'cut'] = 555.; ok.append(all(len(r) == 4 for r in R.prepare(t, far, 20, 'e2cm5')['R']))       # a cut that is not one of the target's own is not used: it would not have ended
    two = pd.concat([h, h.assign(cut=h.cut + .001)]); ok.append(all(len(r) == 5 for r in R.prepare(t, two, 20, 'e2cm5')['R']))       # two targets of a flight whose cuts nearly coincide: each cut once
    bad = h.copy(); bad.loc[bad.cut == 510., 'pre95'] = 9.; bad.loc[bad.cut == 480., 'mag_sd'] = np.nan; ok.append(all(len(r) == 3 for r in R.prepare(t, bad, 20, 'e2cm5')['R']))
    z = R.shift([np.array([1., 3.]), np.zeros(0)], 1.); ok += [abs(z[0] - 2/3.4) < 1e-12, z[1] == 0]
    r, L = R.evaluate(t, h); ok += [r['go'], r['G'][0] > 1.3, r['G'][1] > 1.1, R.permuted(D) < 1]                                                  # strong flight effect: GO, and the control loses
    t0, h0 = world(0., .5, seed=2); r0, _ = R.evaluate(t0, h0); ok += [not r0['go'], r0['G'][0] < 1.03]                                             # no flight effect: STOP
    o = R.out_of_sample(D); ok += [o[1, 1] > o[0, 1], 0 <= o[1, 0] < .12]
    again = t.copy(); again['log_id'] = again.log_id; ck = lambda *a: [k for k, g, _ in R.checks(*a) if not g]
    ok += [ck(t, h, again, t) == [], ck(t, h, again.assign(e40=2.1), t) == ['C1'], ck(t, h.assign(gnss_after=1), again, t) == ['C2'], 'C3' in ck(t, h.iloc[1:], again, t), 'C3' in ck(t, h[h.cut >= 510.], again, t), ck(t, h, again.iloc[:0], t) == ['C1']]
    ex = lambda c, f: ck(t, h, again.assign(**{c: f(again[c])}), t); late = lambda x: x.where(x.index != x.index[-1], x.str.replace(r'^\d+', lambda q: str(int(q.group()) + 1), regex=True))      # REH_criteria.md Section 9
    ok += [ex('e40', lambda x: x + .02) == [], ex('e20', lambda x: x - .02) == [], ex('e40', lambda x: x + .10) == ['C1'], ex('e20', lambda x: x*np.nan) == ['C1'], ex('g20', late) == ['C1'], ex('g50', late) == ['C1']]
    ok += [ex(c, lambda x: x + .1) == ['C1'] for c in ('tout20', 'tout50')] + [ex(c, lambda x: x + 1e-3) == ['C1'] for c in ('pre95', 'mag_sd')]
    tb = R.table(D, np.zeros(60)); lost = tb[0].sum(0); ok += [np.all(np.diff(lost) <= 0), R.smallest(lost, 1., 60) == 0, lost[R.smallest(lost, .05, 60)] <= 3 < lost[R.smallest(lost, .05, 60) - 1]]
    ok += [any(x.startswith('+-25 m E2, only the last 1') for x in L), sum('no covariance' in x for x in L) == 2, sum(' / ' in x and 'both with rehearsals' in x for x in L) == 10]
    print('test_reh_eval: ' + (f'ALL PASS ({len(ok)})' if all(ok) else f'FAIL {[i for i, x in enumerate(ok) if not x]}')); print('\n'.join(L[:3]))
    return 0 if all(ok) else 1


if __name__ == '__main__':
    sys.exit(main())
