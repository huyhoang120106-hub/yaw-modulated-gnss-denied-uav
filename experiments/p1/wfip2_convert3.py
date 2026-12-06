"""WFIP2 raw sonic files -> 3D wind CSV (stage B3e): as wfip2_convert.py, plus the vertical
component. RM Young 81000: +u = wind from the east, +v = wind from the north, +w = upward air
motion; so the air moves toward north -v, toward east -u, toward down -w.
Usage: python3 wfip2_convert3.py day <dir> <yyyymmdd> <sonic> <out csv>
Output rows: n_toward, e_toward, d_toward, valid (m/s; invalid samples interpolated).
"""
import glob
import os
import sys

import numpy as np

BAD = 99.99
NCOL, C_REC, C_U, C_V, C_W = 12, 7, 8, 9, 10   # 0-based columns


def read(path):
    rec, x, okl = [], [], []
    for line in open(path, errors='replace'):
        p = line.strip().split(',')
        if len(p) < NCOL:
            continue
        try:
            r = int(float(p[C_REC]))
        except ValueError:
            continue
        try:
            u, v, w = float(p[C_U]), float(p[C_V]), float(p[C_W])
            ok = all(abs(abs(a) - BAD) > 1e-9 for a in (u, v, w))
        except ValueError:
            u, v, w, ok = np.nan, np.nan, np.nan, False
        rec.append(r)
        x.append((-v, -u, -w))
        okl.append(ok)
    return np.array(rec), np.array(x).reshape(-1, 3), np.array(okl, bool)


def day(d, date, sonic, out):
    files = sorted(glob.glob(os.path.join(d, 'met.z*.00.%s.*.%s.dat' % (date, sonic))))
    assert files, 'no raw file for %s %s in %s' % (date, sonic, d)
    R, X, K = [], [], []
    for f in files:
        rec, x, ok = read(f)
        R.append(rec), X.append(x), K.append(ok)
    rec, x, ok = np.concatenate(R), np.vstack(X), np.concatenate(K)
    order = np.argsort(rec, kind='stable')
    rec, x, ok = rec[order], x[order], ok[order]
    keep = np.concatenate([[True], np.diff(rec) > 0])
    rec, x, ok = rec[keep], x[keep], ok[keep]
    n = rec[-1] - rec[0] + 1
    full = np.full((n, 3), np.nan)
    valid = np.zeros(n, bool)
    full[rec - rec[0]] = x
    valid[rec - rec[0]] = ok
    t = np.arange(n)
    full = np.column_stack([np.interp(t, t[valid], full[valid, j]) for j in range(3)])
    np.savetxt(out, np.column_stack([full, valid]), fmt=['%.3f', '%.3f', '%.3f', '%d'], delimiter=',')
    print('%s: %d files, %d samples, %d invalid' % (out, len(files), n, (~valid).sum()), flush=True)


if __name__ == '__main__':
    day(*sys.argv[2:6])
