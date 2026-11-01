"""WFIP2 raw sonic files (Wind Data Hub met.z21.00 / met.z19.00, 20 Hz) -> MoTUS-format CSV.
Raw file names (from the b0 metadata): met.z21.00.<yyyymmdd>.<hhmmss>.son21m.dat, one file per
15 min. Columns as given by the user (2026-11-01): u, v, w, T, qc; 99.99 marks bad data.
The raw layout is NOT verified here (no raw file seen yet): run inspect mode on one file first.
Usage:
  python3 wfip2_convert.py inspect <file.dat>
  python3 wfip2_convert.py day <dir> <yyyymmdd> <sonic, e.g. son21m> <out csv>
Output rows: u, v, valid (horizontal components in the sonic frame, m/s; valid = 0 if u or v is
99.99 or unparsable, then linearly interpolated, as in wpn_motus_convert.py). The sonic frame
differs from North-East by the metadata north offset (-90 deg for son21m); the 2D speed and the
classification do not need it.
"""
import glob
import os
import sys

import numpy as np

BAD = 99.99
COLS = ('u', 'v', 'w', 'T', 'qc')


def rows(path):
    out = []
    for line in open(path, errors='replace'):
        p = line.replace(',', ' ').split()
        try:
            x = [float(s) for s in p[:len(COLS)]]
        except ValueError:
            continue  # header or text line
        if len(x) == len(COLS):
            out.append(x)
    return np.array(out).reshape(-1, len(COLS))


def inspect(path):
    lines = open(path, errors='replace').read().splitlines()
    print('%s: %d lines; first 5:' % (path, len(lines)))
    for s in lines[:5]:
        print('  ' + s)
    a = rows(path)
    print('numeric rows with %d columns: %d' % (len(COLS), a.shape[0]))
    if a.size:
        for j, c in enumerate(COLS):
            bad = np.isclose(a[:, j], BAD)
            g = a[~bad, j]
            print('  %-2s bad %d, min %.3f, max %.3f, mean %.3f' % (c, bad.sum(), g.min(), g.max(), g.mean()) if g.size else '  %s all bad' % c)
        q, n = np.unique(a[:, 4], return_counts=True)
        print('  qc values:', dict(zip(q.tolist()[:10], n.tolist()[:10])))


def day(d, date, sonic, out):
    files = sorted(glob.glob(os.path.join(d, 'met.z2*.00.%s.*.%s.dat' % (date, sonic))))
    assert files, 'no raw file for %s %s in %s' % (date, sonic, d)
    a = np.vstack([rows(f) for f in files])
    ok = ~(np.isclose(a[:, 0], BAD) | np.isclose(a[:, 1], BAD))
    t = np.arange(a.shape[0])
    uv = np.column_stack([np.interp(t, t[ok], a[ok, j]) for j in (0, 1)])
    np.savetxt(out, np.column_stack([uv, ok]), fmt=['%.3f', '%.3f', '%d'], delimiter=',')
    print('%s: %d files, %d samples, %d invalid' % (out, len(files), a.shape[0], (~ok).sum()))


if __name__ == '__main__':
    if sys.argv[1] == 'inspect':
        inspect(sys.argv[2])
    else:
        day(*sys.argv[2:6])
