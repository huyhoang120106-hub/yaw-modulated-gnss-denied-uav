"""RF stage A, dev half only (analysis/staged/env/RF_criteria.md Section 10): the start setting in force, and the constant law of flyer e0cm5_dev.
  python3 -I rf_settings.py --choose rf_outages.csv      nine settings, first outage of the first 40 dev vehicles
  python3 -I rf_settings.py --law rf_outages.csv         the one law whose structure function fits the median over the vehicles of those of E2's laws (recipe of s7_const_law.py, 'pool', with the median: Section 13)
  python3 -I rf_settings.py --selftest"""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'ml'))
import rf_eval as E                                                         # noqa: E402  floor, cap, limit before the cut
import s7_const_law as K                                                    # noqa: E402
from scipy.optimize import least_squares                                    # noqa: E402

TIE = 0.01                                                                  # CHECK: Section 10, settings closer than this in mean log error are equal
KEY = ['vehicle', 'log_id', 'cut']


def choose(d):
    """-> (set, table). Mean over vehicles and filters of the log error at 40 s; a setting under which more than 10 % of the outages have a filter off GNSS before the cut cannot be taken."""
    if set(d.half) != {'dev'}:
        raise SystemExit('refused: dev half only')
    n = d.groupby(['set'] + KEY).flyer.agg(lambda s: tuple(sorted(s)))
    if n.nunique() != 1 or len(set(n.groupby(level=0).size())) != 1:
        raise SystemExit('refused: the settings do not hold the same outages and filters')
    d = d.assign(y=np.log(np.clip(np.where(np.isfinite(d.e40), d.e40, E.CAP), E.FLOOR, E.CAP)), bad=~(d.pre95 <= E.PRE95))
    m = d.groupby(['set', 'vehicle', 'flyer']).y.mean().groupby(level=['set', 'flyer']).mean().unstack()
    t = pd.DataFrame(dict(mean_log=m.mean(axis=1), dropped=d.groupby(['set'] + KEY).bad.any().groupby(level=0).mean()))
    ok = t[t.dropped <= E.DROP_MAX] if (t.dropped <= E.DROP_MAX).any() else t[t.dropped == t.dropped.min()]
    s = int(ok.index[(ok.mean_log <= ok.mean_log.min() + TIE).to_numpy()][0])
    return s, t.join(np.exp(m).round(1))


def law(d):
    x = d[(d.flyer == E.OURS) & (d.half == 'dev') & (d.pre95 <= E.PRE95)][['vehicle', 'law_sig', 'law_T', 'law_q']].dropna()      # Section 13: a filter off GNSS before the cut has learnt no wind
    D = np.array([K.sf(*r) for r in x[['law_sig', 'law_T', 'law_q']].to_numpy(float)])
    D = pd.DataFrame(D).groupby(x.vehicle.to_numpy()).mean().median().to_numpy()                                                # Section 13: the median over the vehicles, not the mean
    x0 = np.log(np.maximum(x[['law_sig', 'law_T', 'law_q']].median().to_numpy(float), 1e-3))
    r = least_squares(lambda u: np.log(K.sf(*np.exp(u))) - np.log(D), x0, xtol=1e-14, ftol=1e-14, gtol=1e-14)
    return np.exp(r.x), float(np.abs(r.fun).max()), x.vehicle.nunique(), len(x)


def selftest():
    F = ['e2cm5', 'vb5', 'e0p_def']; rng = np.random.default_rng(1)
    e0 = {(v, f): 10*np.exp(.5*rng.standard_normal()) for v in range(40) for f in F}
    mk = lambda g, bad=lambda s, v: False: pd.DataFrame([dict(half='dev', vehicle=v, log_id=f'l{v}', cut=300., set=s, flyer=f, e40=e0[v, f]*g(s, f), pre95=5. if bad(s, v) and f == 'vb5' else 1., law_sig=.8, law_T=9., law_q=.05) for s in range(1, 10) for v in range(40) for f in F])
    res = [choose(mk(lambda s, f: 1.0))[0] == 1, choose(mk(lambda s, f: .9 if s == 5 else 1.))[0] == 5, choose(mk(lambda s, f: .999 if s == 5 else 1.))[0] == 1]
    res += [choose(mk(lambda s, f: (.8 if f == 'e2cm5' else 1.2) if s == 5 else 1.))[0] == 1]                       # good for E2 alone does not count
    res += [choose(mk(lambda s, f: .9 if s == 5 else 1., lambda s, v: s == 5 and v < 5))[0] == 1, choose(mk(lambda s, f: .9 if s == 5 else 1., lambda s, v: s == 5 and v < 4))[0] == 5]     # 12.5 % and 10 % dropped
    x = mk(lambda s, f: 1.); x.loc[(x.set == 1) & (x.vehicle < 4), 'e40'] = np.nan; res += [choose(x)[0] == 2]      # diverged = 500 m
    for y in (x.iloc[1:], x.assign(half='test')):
        try:
            choose(y); res.append(False)
        except SystemExit:
            res.append(True)
    y = x[x.set == 1].copy(); c, r, nv, n = law(y); res += [np.allclose(c, [.8, 9., .05], rtol=1e-3), nv == 40]
    y.loc[y.vehicle < 3, 'law_sig'] = 2e5; y.loc[y.vehicle == 5, 'pre95'] = 4.; c, r, nv, n = law(y); res += [np.allclose(c, [.8, 9., .05], rtol=1e-3), nv == 39]         # three broken vehicles do not move it, one off GNSS is left out
    print('rf_settings selftest: ' + (f'ALL PASS ({len(res)})' if all(res) else f'FAIL {[i for i, r in enumerate(res) if not r]}'))
    return 0 if all(res) else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--choose'); ap.add_argument('--law'); ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if a.choose:
        s, t = choose(pd.read_csv(a.choose)); print(t.round(3).to_string()); print('start setting', s)
    if a.law:
        c, r, nv, n = law(pd.read_csv(a.law)); print('law_dev  sigma %.4f  T %.4f  q %.5f  (%d vehicles, %d outages, largest log residual %.3f)' % (*c, nv, n, r))
    return 0


if __name__ == '__main__':
    sys.exit(main())
