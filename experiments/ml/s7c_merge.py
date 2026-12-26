"""Merge the S7c flights (six IAE / VB flyers on E2 v5's strapdown base) into the v5 S7 tables (analysis/staged/env/S78_criteria.md Section 15). Reads files only; no truth, no flight.

  python3 -I s7c_merge.py --old-flights s7v5_flights.csv --old-features s7v5_features.csv --new-flights c_flights.csv --new-features c_features.csv --out-dir DIR

OLD  = the output of s7b_merge.py (10 flyers of version v5, 600 seeds). NEW = the S7c tables (S.NEW5, same seeds, tag s7).
OUT  = s7v5b_flights.csv (9600 rows = 600 seeds x the 16 flyers of version v5b), s7v5b_features.csv. The e2cm3 reference table of s7b_merge.py is used unchanged.
--to v5c (Section 18): OLD = the 16 flyers of version v5b, NEW = the S7d tables (S.NEW5C), OUT = s7v5c_*.csv (13200 rows = 600 seeds x 22 flyers).
--to v5d (Section 19): OLD = the 22 flyers of version v5c, NEW = the S7e tables (S.NEW5D), OUT = s7v5d_*.csv (13800 rows = 600 seeds x 23 flyers).
Cell text is carried through unchanged. Any shortfall is an error (exit 1) and nothing is written.
"""
import argparse
import os
import sys

import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as S  # noqa: E402
from s7b_merge import KEY, MergeError, _cols, _no_dup, read_text  # noqa: E402


STEPS = {'v5b': ('v5', S.NEW5), 'v5c': ('v5b', S.NEW5C), 'v5d': ('v5c', S.NEW5D)}          # output version: (version of the old tables, the added flyers)


def merge(old_fl, old_ft, new_fl, new_ft, seeds, tag=S.S7_TAG, to='v5b'):
    frm, new = STEPS[to]
    seeds = sorted(int(s) for s in seeds)
    for nm, t, want in (('old flights', old_fl, S.VERSIONS[frm]['flyers']), ('old export', old_ft, S.VERSIONS[frm]['flyers']), ('new flights', new_fl, new), ('new export', new_ft, new)):
        if any(c not in t.columns for c in KEY):
            raise MergeError(f'{nm}: no column {KEY}')
        _no_dup(t, nm)
        if set(t.flyer) != set(want):
            raise MergeError(f'{nm} must hold exactly {sorted(want)}, it holds {sorted(set(t.flyer))}')
    fl = pd.concat([old_fl, new_fl[_cols(old_fl, new_fl, 'flights')]], ignore_index=True)
    ft = pd.concat([old_ft, new_ft[_cols(old_ft, new_ft, 'export')]], ignore_index=True)
    if not (fl.tag == tag).all():
        raise MergeError(f'flights tag is not {tag!r} on every row: {sorted(set(fl.tag))}')
    for f in S.VERSIONS[to]['flyers']:
        have = sorted(int(s) for s in fl[fl.flyer == f].seed)
        if have != seeds:
            raise MergeError(f'{f}: {len(have)} flights rows, expected {len(seeds)}: missing {sorted(set(seeds) - set(have))[:6]}, unexpected {sorted(set(have) - set(seeds))[:6]}')
    extra = set(zip(ft.seed.astype(int), ft.flyer)) - set(zip(fl.seed.astype(int), fl.flyer))
    if extra:
        raise MergeError(f'export rows without a flights row: {sorted(extra)[:6]}')
    return dict(flights=fl, features=ft)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ('old-flights', 'old-features', 'new-flights', 'new-features', 'out-dir'):
        ap.add_argument('--' + k, required=True)
    ap.add_argument('--to', choices=sorted(STEPS), default='v5b')
    a = ap.parse_args(argv)
    try:
        r = merge(read_text(a.old_flights), read_text(a.old_features), read_text(a.new_flights), read_text(a.new_features), range(S.S7_RANGE[0], S.S7_RANGE[1] + 1), to=a.to)
    except MergeError as e:
        print(f'MERGE ERROR: {e}')
        return 1
    os.makedirs(a.out_dir, exist_ok=True)
    for k, t in r.items():
        t.to_csv(os.path.join(a.out_dir, f's7{a.to}_{k}.csv'), index=False)
    print(f'merged: {len(r["flights"])} flights rows, {len(r["features"])} export rows -> {a.out_dir}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
