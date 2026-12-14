"""Stage P2: valid 15-min WFIP2 b0 records of the moderate days of one split (rules R7, R8),
for the Dryden truth of the moderate class (analysis/staged/P2_criteria.md, Section 1).
Usage: python3 wfip2_records.py <b0 dir> <data/wfip2_days.csv> <split: calibration/dev | test> <out csv> [strong]
With "strong" (stage B1h, B1h_criteria.md): every valid record with a 15-min mean speed >= 12.41 m/s
(P1 R1 strong threshold at 20 m) from all days of the split (any day class).
Output rows: day, wind_speed [m/s], wind_dir [deg, from, true North], sigma_u [m/s] =
sqrt((u_var + v_var)/2).
"""
import csv
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'p1'))
from wfip2_b0_days import REC, VALID_MIN, VAR_MIN, BAD


STRONG = 12.41      # [m/s] P1 rule R1, strong class at 20 m


def main(d, days_csv, split, out, mode='moderate'):
    strong = mode == 'strong'
    days = [r['day'] for r in csv.DictReader(open(days_csv))
            if r['split'] == split and (strong or r['class'] == 'moderate')]
    n = 0
    with open(out, 'w') as fh:
        for day in days:
            f = os.path.join(d, 'met.z21.b0.%s.000000.son21m.full_output.csv' % day)
            r = list(csv.reader(open(f)))
            h = r[1]
            ix = {k: h.index(k) for k in ('wind_speed', 'wind_dir', 'used_records', 'u_var', 'v_var')}
            for x in r[3:]:
                ws, wd, used = float(x[ix['wind_speed']]), float(x[ix['wind_dir']]), float(x[ix['used_records']])
                var = float(x[ix['u_var']]) + float(x[ix['v_var']])
                if strong and not ws >= STRONG:
                    continue
                if ws > BAD and ws < 99.99 and used >= VALID_MIN*REC and var >= VAR_MIN and 0 <= wd <= 360:
                    fh.write('%s,%.4f,%.2f,%.4f\n' % (day, ws, wd, math.sqrt(var/2)))
                    n += 1
    print('%s: %d days, %d records' % (out, len(days), n))


if __name__ == '__main__':
    main(*sys.argv[1:6])
