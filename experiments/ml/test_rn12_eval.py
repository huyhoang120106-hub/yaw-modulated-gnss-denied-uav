"""Planted-table test of rn12_eval (RN revision 12). Every flyer's L* is a planted multiple of a per-segment base; its
own-bound stop at scale c is L* x k / c (k: 0.8 honest, 2.0 over-confident) with lognormal noise; a stop past L* is a
danger (counted 0). Honest e2cm far ahead -> SAFE, C1-WIN, LAW; competitors as far as e2cm -> C1 not WIN.
Run: python -I experiments/ml/test_rn12_eval.py"""
import contextlib
import io
import os
import sys
import tempfile

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rn12_eval  # noqa: E402
import test_evaluators as te  # noqa: E402
from lh_eval import CF  # noqa: E402


def planted(mult, k, n=90, seed=7):
    rng = np.random.default_rng(seed)
    cls = np.array(['light', 'moderate', 'strong'])[np.arange(n) % 3]
    rows = []
    for i in range(n):
        base = np.exp(4.5 + 0.4 * rng.standard_normal())
        for f, m in mult.items():
            r = {'seed': 92651 + i, 'flyer': f, 'cls': cls[i], 'vib': 'vrlo', 'nees60': rng.chisquare(2), 'dref': 0}
            L = base * m * np.exp(0.03 * rng.standard_normal())
            for W, s in ((20, 0.5), (50, 1.0), (100, 1.6), (200, 2.5)):
                r[f'L{W}'], r[f'cen{W}'] = s * L, 0
                u = np.exp(0.1 * rng.standard_normal())
                for j, c in enumerate(CF, 1):
                    ds = s * L * k.get(f, 2.0) / c * u
                    r[f'ds{W}_{j}'], r[f'dg{W}_{j}'] = ds, float(ds > s * L)
            rows.append(r)
    return pd.DataFrame(rows)


def run(mult, k):
    with tempfile.TemporaryDirectory() as td:
        f = te.rn_files(planted(mult, k), td, 'lh_rn.csv')
        with contextlib.redirect_stdout(io.StringIO()):
            return rn12_eval.main(f, 2, log=lambda *a: None)


def main():
    k = {'e2cm': 0.8, 'e0cm': 0.8, 'e0cmq5': 0.8}
    out = run(dict(te.MULT), k)
    assert out['safe'] and out['c1'] and out['c1win'] and out['law'], out
    assert out['n'] == 90 - sum(s in rn12_eval.INTERIM for s in range(92651, 92741)), out['n']
    eq = {f: (2.0 if f not in ('e0cm', 'e0cmq5') else m) for f, m in te.MULT.items()}
    out2 = run(eq, k)
    assert out2['safe'] and not out2['c1win'], out2
    k3 = dict(k, e2cm=2.0)                       # e2cm over-confident -> not SAFE -> C1 false
    out3 = run(dict(te.MULT), k3)
    assert not out3['safe'] and not out3['c1'] and not out3['law'], out3
    print('rn12_eval planted tests: PASS')


if __name__ == '__main__':
    main()
