"""Merge the S7 tables for the v5 calibration (analysis/staged/env/S78_criteria.md Section 13). Reads files only; no truth, no flight.

  python3 -I s7b_merge.py --old-flights s7_flights.csv --old-features s7_features.csv --new-flights b_flights.csv --new-features b_features.csv --out-dir DIR

OLD  = the S7 tables of run 50616642830 (10 flyers, 600 seeds 94001-94600): the 8 competitors are reused; e2cm3 is NOT part of the v5 tables, only its export rows go to
       s7v5_ref_e2cm3.csv (the M8s reference of `s78_eval.py ... --version v5 --ref-e2cm3`); e0cm3 is dropped.
NEW  = the S7b tables (e2cm5, e0cm5 on the same 600 seeds; tag s7).
OUT  = s7v5_flights.csv (6000 rows = 600 seeds x {e2cm5, e0cm5, 8 competitors}), s7v5_features.csv (their export rows), s7v5_ref_e2cm3.csv (e2cm3 export rows, ds / dg only).
Cell text is carried through unchanged (everything is read as text). Any shortfall is an error (exit 1), nothing is written: columns of OLD and NEW must be the same set, every
(seed, flyer) appears once in the flights tables, all 10 flyers cover the same 600 seeds, the tag is s7, an export row has a flights row.
"""
import argparse
import os
import sys

import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as S  # noqa: E402

KEY = ['seed', 'flyer']
NEW_FLYERS = (S.OURS5, S.ABL5)
COMP = S.COMPETITORS
V5_FLYERS = S.VERSIONS['v5']['flyers']


class MergeError(Exception):
    """A table is missing, duplicated or inconsistent; nothing is written."""


def read_text(path):
    """All cells as text, empty stays empty (so the merge cannot change a number)."""
    return pd.read_csv(path, dtype=str, keep_default_na=False)


def _cols(old, new, what):
    a, b = set(old.columns), set(new.columns)
    if a != b:
        raise MergeError(f'{what}: columns differ between the old and the new table: only in old {sorted(a - b)[:8]}, only in new {sorted(b - a)[:8]}')
    return list(old.columns)


def _no_dup(t, what):
    d = t.duplicated(KEY, keep=False)
    if d.any():
        raise MergeError(f'{what}: {int(d.sum())} rows share a (seed, flyer): {t[d][KEY].drop_duplicates().head(5).values.tolist()}')


def merge(old_fl, old_ft, new_fl, new_ft, seeds, tag=S.S7_TAG):
    """-> dict flights, features, ref (DataFrames of text). seeds: the expected seed ids (production: 94001..94600)."""
    seeds = sorted(int(s) for s in seeds)
    for nm, t in (('old flights', old_fl), ('old export', old_ft), ('new flights', new_fl), ('new export', new_ft)):
        for c in KEY:
            if c not in t.columns:
                raise MergeError(f'{nm}: no column {c}')
        _no_dup(t, nm)
    cf = _cols(old_fl, new_fl, 'flights')
    cx = _cols(old_ft, new_ft, 'export')
    new_f = sorted(set(new_fl.flyer) | set(new_ft.flyer))
    if new_f != sorted(NEW_FLYERS):
        raise MergeError(f'the new tables must hold exactly {sorted(NEW_FLYERS)}, they hold {new_f}')
    miss_old = sorted((set(COMP) | {S.BASE3}) - set(old_fl.flyer))
    if miss_old:
        raise MergeError(f'old flights table lacks {miss_old}')
    fl = pd.concat([old_fl[old_fl.flyer.isin(COMP)][cf], new_fl[cf]], ignore_index=True)
    ft = pd.concat([old_ft[old_ft.flyer.isin(COMP)][cx], new_ft[cx]], ignore_index=True)
    ref = old_ft[old_ft.flyer == S.BASE3][cx]
    ref_cols = ['seed', 'flyer'] + [c for c in cx if c.startswith(('ds20_', 'dg20_', 'ds50_', 'dg50_'))]
    _no_dup(fl, 'merged flights')
    _no_dup(ft, 'merged export')
    if sorted(set(fl.flyer)) != sorted(V5_FLYERS):
        raise MergeError(f'merged flights flyers {sorted(set(fl.flyer))} are not the 10 of version v5 {sorted(V5_FLYERS)}')
    if 'tag' in fl.columns and not (fl.tag == tag).all():
        raise MergeError(f'flights tag is not {tag!r} on every row: {sorted(set(fl.tag))}')
    for f in V5_FLYERS:
        have = sorted(int(s) for s in fl[fl.flyer == f].seed)
        if have != seeds:
            miss = sorted(set(seeds) - set(have))
            extra = sorted(set(have) - set(seeds))
            raise MergeError(f'{f}: {len(have)} flights rows, expected the {len(seeds)} seeds {seeds[0]}..{seeds[-1]}: missing {miss[:6]}, unexpected {extra[:6]}')
    if len(fl) != len(seeds) * len(V5_FLYERS):
        raise MergeError(f'{len(fl)} rows for {len(seeds) * len(V5_FLYERS)} expected flights')
    k_fl = set(zip(fl.seed.astype(int), fl.flyer))
    k_ft = set(zip(ft.seed.astype(int), ft.flyer))
    if not k_ft <= k_fl:
        raise MergeError(f'export rows without a flights row: {sorted(k_ft - k_fl)[:6]}')
    k_ref = set(ref.seed.astype(int))
    if not k_ref <= set(seeds):
        raise MergeError(f'reference e2cm3 rows with seeds outside the block: {sorted(k_ref - set(seeds))[:6]}')
    if len(ref) == 0:
        raise MergeError(f'no {S.BASE3} export rows in the old export table')
    return dict(flights=fl, features=ft, ref=ref[ref_cols])


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ('old-flights', 'old-features', 'new-flights', 'new-features', 'out-dir'):
        ap.add_argument('--' + k, required=True)
    a = ap.parse_args(argv)
    try:
        r = merge(read_text(a.old_flights), read_text(a.old_features), read_text(a.new_flights), read_text(a.new_features), range(S.S7_RANGE[0], S.S7_RANGE[1] + 1))
    except MergeError as e:
        print(f'MERGE ERROR: {e}')
        return 1
    os.makedirs(a.out_dir, exist_ok=True)
    names = dict(flights='s7v5_flights.csv', features='s7v5_features.csv', ref='s7v5_ref_e2cm3.csv')
    for k, n in names.items():
        r[k].to_csv(os.path.join(a.out_dir, n), index=False)
    print(f'merged: {len(r["flights"])} flights rows, {len(r["features"])} export rows, {len(r["ref"])} {S.BASE3} reference rows -> {a.out_dir}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
