"""Sensitivity conditions (analysis/staged/env/S78_criteria.md Section 17): the runs cimu (IMU at the datasheet maxima) and cmas (+20 % mass) on the 139 dev segments.
Every flyer stops by its own bound times the scale c FROZEN on S7 (S7_calib_v5b.json): nothing is refitted. Descriptive: no PASS / FAIL on performance, never part of the S8 verdict.

  python3 -I cond_eval.py --tag cimu --flights cimu_flights.csv --features cimu_features.csv --segments ../../analysis/staged/env/V5_dev_segments.csv
                          --calib ../../analysis/staged/env/S7_calib_v5b.json [--nominal c0d_features.csv v5_features.csv] [--tests-green] [--out r.txt]
Exit code: 0 mechanics PASS, 1 FAIL (no ratio printed), 2 INCOMPLETE.
"""
import argparse
import json
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c0_eval as C  # noqa: E402
import s5_eval as S5  # noqa: E402
import s78_eval as E  # noqa: E402
import v5_eval as V5  # noqa: E402

TAGS = {'cimu': 'imu', 'cmas': 'mass'}
OURS = 'e2cm5'
FLYERS = (OURS, 'e0cm5', 'iaer1005', 'vb5', 'e0p_def')      # the order of checks/s5_check.m
REQ = ('tag', 'exists', 'readable', 'log_finite', 'cfg_sim_n', 'entered', 'nonentry_class', 'mode', 'strap_flag', 'vel_fused', 'wall')


def mechanics(fl, ft, tag, green, flyers=FLYERS, sim_n=1):
    """flyers, sim_n (setup overrides per flight): the defaults are the condition runs; fc_eval.py passes its own."""
    rep = S5.Report()

    def add(n, ok, m):
        rep.add(n, S5.PASS if ok else S5.FAIL, m)
    miss = [c for c in REQ if c not in fl.columns]
    if miss:
        rep.add('K0', S5.NOT_EVAL, f'flights table lacks {miss}')
        return rep
    fl = C.numeric(fl)
    want = {(s, f) for s in V5.V5_SEEDS for f in flyers}
    got = list(zip(fl.seed.astype(int), fl.flyer.astype(str)))
    add('K0', len(got) == len(want) and set(got) == want and (fl.tag.astype(str) == tag).all(), f'{len(got)} rows for {len(want)} expected flights, tag {tag}')
    ok = (fl.exists == 1) & (fl.readable == 1) & (fl.log_finite == 1) & (fl['mode'] == 'flyer') & (fl.nonentry_class != 'unknown') & (fl.wall <= S5.WALL_MAX)
    add('K1', ok.all(), f'complete, readable, finite log, flown on the own estimate: {int(ok.sum())} of {len(fl)}; non-entries (lost) ' + str({f: int(((fl.flyer == f) & (fl.entered != 1)).sum()) for f in flyers}))
    add('K2', (fl.cfg_sim_n == sim_n).all(), f'exactly {sim_n} setup override (the condition runs have 1) on {int((fl.cfg_sim_n == sim_n).sum())} of {len(fl)}')
    en = set(zip(fl.seed[fl.entered == 1].astype(int), fl.flyer[fl.entered == 1]))
    k = list(zip(ft.seed.astype(int), ft.flyer.astype(str)))
    add('K3', set(k) == en and len(k) == len(en), f'export rows {len(k)} for {len(en)} entered flights')
    if green:
        add('K4', True, 'workflow tests green on the run commit (--tests-green)')
    else:
        rep.add('K4', S5.NOT_EVAL, 'pass --tests-green once the workflow tests is seen green on the run commit')
    return rep


def table(ft, seg, cal, codes):
    T = {}
    for w in E.WV:
        S = {f: E.S_at(E.FlyerData(ft, seg, f), w, cal['flyers'][f][f'W{w}']['idx']) for f in FLYERS if (ft.flyer == f).any()}
        for f, (d, lost) in S.items():
            T[(w, f)] = (float(d.mean()), int(lost.sum())) + (E.day_boot(S[OURS][0], d, codes) if f != OURS else ())
    return T


def report(ft, nom, seg, cal):
    codes, out = E.day_codes(seg), []
    A = table(ft, seg, cal, codes)
    N = table(nom, seg, cal, codes) if nom is not None else {}
    for w in E.WV:
        out.append(f'W {w}, scales frozen on S7, {len(seg)} segments (nominal conditions in brackets):')
        for f in FLYERS:
            a, n = A[(w, f)], N.get((w, f))
            t = f'  {f}: mean S {a[0]:.1f} m, lost {a[1]}' + (f' ({n[0]:.1f} m, {n[1]})' if n else '')
            out.append(t + (f'; {OURS} / it {a[2]:.3f} [{a[3]:.3f}, {a[4]:.3f}]' + (f' ({n[2]:.3f})' if n else '') if f != OURS else ''))
    return out, A, N


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('--tag', required=True, choices=sorted(TAGS))
    for a in ('--flights', '--features', '--segments', '--calib'):
        ap.add_argument(a, required=True)
    ap.add_argument('--nominal', nargs='+')
    ap.add_argument('--tests-green', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    seg, cal = V5.load_segments(a.segments), json.load(open(a.calib))
    assert cal.get('version') == 'v5b', 'the frozen scales must be S7_calib_v5b.json'
    fl, ft = pd.read_csv(a.flights), E.load_features([a.features])
    nom = E.load_features(a.nominal) if a.nominal else None
    rep = mechanics(fl, ft, a.tag, a.tests_green)
    v = rep.verdict()
    out = [f'{r[0]} {r[1]}: {r[2]}' for r in rep.rows] + [f'{a.tag} mechanics: {v}']
    out += report(ft, nom, seg, cal)[0] if v == 'PASS' else ['no ratio is printed unless the mechanics pass']
    txt = '\n'.join(out)
    print(txt)
    if a.out:
        open(a.out, 'w').write(txt + '\n')
    return dict(PASS=0, FAIL=1, INCOMPLETE=2)[v]


if __name__ == '__main__':
    sys.exit(main())
