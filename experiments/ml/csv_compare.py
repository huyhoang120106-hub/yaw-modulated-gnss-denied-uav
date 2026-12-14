"""Compare two directories of lh_features_*.csv tables (stage GH, analysis/staged/env/GH_criteria.md): same
(seed, flyer) rows and every numeric column equal within a relative tolerance, same NaN pattern.
Usage: python3 csv_compare.py <dir A> <dir B> [tol]   (exit 0 = PASS, 1 = FAIL)"""
import glob
import os
import sys

import numpy as np
import pandas as pd


def compare(fa, fb, tol):
    a = pd.read_csv(fa).set_index(['seed', 'flyer']).sort_index()
    b = pd.read_csv(fb).set_index(['seed', 'flyer']).sort_index()
    if not a.index.equals(b.index):
        return False, 'rows differ: %d vs %d, %d only in A, %d only in B' % (
            len(a), len(b), len(a.index.difference(b.index)), len(b.index.difference(a.index)))
    cols = [c for c in a.columns if c in b.columns and pd.api.types.is_numeric_dtype(a[c])
            and pd.api.types.is_numeric_dtype(b[c])]
    x, y = a[cols].to_numpy(float), b[cols].to_numpy(float)
    if not np.array_equal(np.isnan(x), np.isnan(y)):
        return False, 'NaN pattern differs'
    d = np.abs(x - y) / np.maximum(1.0, np.abs(y))
    m = np.nanmax(d) if d.size else 0.0
    return m <= tol, '%d rows, %d numeric columns, max relative difference %.3g' % (len(a), len(cols), m)


def main(da, db, tol=1e-9):
    tol = float(tol)
    ok = True
    fs = sorted(glob.glob(os.path.join(db, 'lh_features_*.csv')))
    if not fs:
        print('no tables in', db)
        return 1
    for fb in fs:
        fa = os.path.join(da, os.path.basename(fb))
        if not os.path.exists(fa):
            print('%-24s FAIL missing in A' % os.path.basename(fb))
            ok = False
            continue
        p, msg = compare(fa, fb, tol)
        ok &= p
        print('%-24s %s  %s' % (os.path.basename(fb), 'PASS' if p else 'FAIL', msg))
    print('overall:', 'PASS' if ok else 'FAIL')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main(*sys.argv[1:]))
