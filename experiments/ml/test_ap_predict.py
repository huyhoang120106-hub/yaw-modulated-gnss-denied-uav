"""Test of ap_predict on a planted table (stage AP). Ours' L* is set by one of its features (law_q) with little
noise; the competitors' L* is independent of their features. Expected: ours' AI predictor is safe (danger <= 8 %),
beats ours' fixed distance and own bound by far (R-help PASS); a competitor's AI is not much better than its fixed
distance; the perfect predictor is the ceiling. Run: python experiments/ml/test_ap_predict.py"""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ap_predict as ap  # noqa: E402


def planted(n=150, seed=3):
    rng = np.random.default_rng(seed)
    cls = np.array(['light', 'moderate', 'strong'])[np.arange(n) % 3]
    rows = []
    for i in range(n):
        for f in ['e2o'] + ap.COMP:
            r = {c: np.nan for c in ap.FEAT}
            r.update(seed=92651 + i, flyer=f, cls=cls[i], vib='vrlo')
            r['r95_0'] = 5 + 0.1 * rng.standard_normal()
            r['dn1'] = rng.uniform(1e-4, 1e-3)
            if f == 'e2o':
                q = rng.uniform(0.02, 0.2)
                r['law_q'] = q
                r['law_sig'] = rng.uniform(0.3, 1.0)
                L = np.exp(5 - 8 * q + 0.1 * rng.standard_normal())
            else:
                L = np.exp(4.3 + 0.6 * rng.standard_normal())
            for W, s in ((20, 1.0), (50, 2.0)):
                r[f'L{W}'] = s * L
                r[f'cen{W}'] = 0
                for j in range(1, 37):
                    r[f'ds{W}_{j}'] = 0.4 * s * L * j / 36
                    r[f'dg{W}_{j}'] = 0
            rows.append(r)
    return pd.DataFrame(rows)


def main():
    df = planted()
    lines = []
    seeds, cls, res = ap.run(df, reps=2, models=['lgbm', 'linq'], log=lines.append)
    R = ap.report(seeds, cls, res, ['lgbm', 'linq'], log=lines.append)
    print('\n'.join(lines))
    for W in ap.WV:
        A = res[('e2o', W)]['acc']
        assert A['ai_lgbm']['g'].mean() <= 0.08, 'ours AI danger'
        assert A['ai_lgbm']['S'].mean() / A['fixed']['S'].mean() >= 1.5, 'ours AI should beat its fixed distance'
        assert A['perfect']['S'].mean() >= A['ai_lgbm']['S'].mean(), 'perfect is the ceiling'
        C = res[('vbt', W)]['acc']
        assert C['ai_lgbm']['S'].mean() / C['fixed']['S'].mean() < 1.3, 'uninformative features: no large gain'
    assert R['safe'] and R['helps'], 'R-safe and R-help should pass on the planted table'
    print('test_ap_predict: pass')


if __name__ == '__main__':
    main()
