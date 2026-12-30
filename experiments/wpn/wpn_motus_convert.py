"""Convert one MoTUS 20 Hz anemometer file to a horizontal wind series (WP-N real-wind test).

Source: MoTUS data for 2018, EPFL, Zenodo doi:10.5281/zenodo.1033386 (CC BY 4.0),
one 7z archive per day (<yyyy-mm-dd>_Mesures_MoTUS.7z) holding <ddmmyy>anem<k>_20Hz.txt.
Line format of the polar-output Gill WindMaster files (anemometers 1-11, 13):
  Q,<direction deg>,<horizontal speed m/s>,<vertical m/s>,M,<sonic speed>,<sonic temp>,<dd.mm.yyyy hh:mm:ss>,<port>
The direction is where the wind comes from, clockwise from the anemometer's north mark
(its alignment to true North is not given). Output CSV, one row per 20 Hz sample:
  n_toward, e_toward, valid   (wind velocity the air moves with, m/s; valid = 0 for an
unparsable line, whose value is linearly interpolated). Standard library only.
Usage: python3 wpn_motus_convert.py <input txt> <output csv>
"""
import math
import sys


def main(src, dst):
    rows = []
    with open(src, errors='replace') as fh:
        for line in fh:
            p = line.split(',')
            try:
                d = float(p[1])
                s = float(p[2])
                if not (0.0 <= d <= 360.0 and 0.0 <= s < 80.0):
                    raise ValueError
                rows.append((-s*math.cos(math.radians(d)), -s*math.sin(math.radians(d)), 1))
            except (ValueError, IndexError):
                rows.append((None, None, 0))
    n = len(rows)
    good = [i for i in range(n) if rows[i][2]]
    out = []
    j = 0
    for i in range(n):
        if rows[i][2]:
            out.append(rows[i])
            continue
        while j < len(good) - 1 and good[j + 1] < i:
            j += 1
        a = good[j] if good[j] < i else None
        b = next((g for g in good[j:] if g > i), None)
        if a is None:
            a = b
        if b is None:
            b = a
        f = 0.0 if a == b else (i - a)/(b - a)
        out.append((rows[a][0] + f*(rows[b][0] - rows[a][0]), rows[a][1] + f*(rows[b][1] - rows[a][1]), 0))
    with open(dst, 'w') as fh:
        for r in out:
            fh.write('%.3f,%.3f,%d\n' % r)
    print('%s: %d samples, %d invalid' % (dst, n, n - len(good)))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
