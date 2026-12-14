"""WFIP2 raw sonic files (Wind Data Hub wfip2/met.z21.00, met.z19.00; 20 Hz) -> MoTUS-format CSV.
Format (Wind Data Hub metadata of met.z21.00, checked on its example file
met.z18.00.20160424.093000.son03m.dat): comma-separated, no header, 18 000 rows per 15-min file,
columns 1-8 year, month, day, hour, minute, second, millisecond, record number; 9 u, 10 v,
11 w [m/s], 12 sonic temperature [degC]. RM Young 81000 axes: "u-axis aligned east-west and
v-axis aligned north-south ... +u values = wind from the east, and +v values = wind from the
north". So the air moves toward the east at -u and toward the north at -v.
File names: met.z21.00.<yyyymmdd>.<hhmmss>.son21m.dat (one per 15 min).
Bad sample: u or v unparsable, or equal to +/-99.99 (bad-data code given by the user); a gap in
the record number is filled with invalid samples.
Usage:
  python3 wfip2_convert.py inspect <file.dat>
  python3 wfip2_convert.py day <dir> <yyyymmdd> <sonic, e.g. son21m> <out csv>
Output rows: n_toward, e_toward, valid (m/s; invalid samples linearly interpolated), as in
wpn_motus_convert.py.
"""
import glob
import os
import sys

import numpy as np

BAD = 99.99
NCOL, C_REC, C_U, C_V = 12, 7, 8, 9   # 0-based columns


def read(path):
    rec, uv, okl = [], [], []
    for line in open(path, errors='replace'):
        p = line.strip().split(',')
        if len(p) < NCOL:
            continue
        try:
            r = int(float(p[C_REC]))
        except ValueError:
            continue
        try:
            u, v = float(p[C_U]), float(p[C_V])
            ok = abs(abs(u) - BAD) > 1e-9 and abs(abs(v) - BAD) > 1e-9
        except ValueError:
            u, v, ok = np.nan, np.nan, False
        rec.append(r)
        uv.append((-v, -u))   # (toward north, toward east)
        okl.append(ok)
    return np.array(rec), np.array(uv).reshape(-1, 2), np.array(okl, bool)


def inspect(path):
    lines = open(path, errors='replace').read().splitlines()
    print('%s: %d lines; first 3:' % (path, len(lines)))
    for s in lines[:3]:
        print('  ' + s)
    print('  columns per line:', sorted({len(s.split(',')) for s in lines}))
    rec, uv, ok = read(path)
    print('  rows %d, bad %d, record gaps %d' % (rec.size, (~ok).sum(), int(np.sum(np.diff(rec) != 1))))
    s = np.hypot(uv[ok, 0], uv[ok, 1])
    print('  horizontal speed mean %.3f std %.3f max %.3f m/s' % (s.mean(), s.std(), s.max()))


def day(d, date, sonic, out):
    files = sorted(glob.glob(os.path.join(d, 'met.z*.00.%s.*.%s.dat' % (date, sonic))))
    assert files, 'no raw file for %s %s in %s' % (date, sonic, d)
    R, U, K = [], [], []
    for f in files:
        rec, uv, ok = read(f)
        R.append(rec), U.append(uv), K.append(ok)
    rec, uv, ok = np.concatenate(R), np.vstack(U), np.concatenate(K)
    n = rec[-1] - rec[0] + 1                     # fill record-number gaps as invalid
    full = np.full((n, 2), np.nan)
    valid = np.zeros(n, bool)
    full[rec - rec[0]] = uv
    valid[rec - rec[0]] = ok
    t = np.arange(n)
    full = np.column_stack([np.interp(t, t[valid], full[valid, j]) for j in (0, 1)])
    np.savetxt(out, np.column_stack([full, valid]), fmt=['%.3f', '%.3f', '%d'], delimiter=',')
    print('%s: %d files, %d samples, %d invalid' % (out, len(files), n, (~valid).sum()))


if __name__ == '__main__':
    if sys.argv[1] == 'inspect':
        inspect(sys.argv[2])
    else:
        day(*sys.argv[2:6])
