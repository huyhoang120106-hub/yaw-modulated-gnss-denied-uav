"""Scales of the rival Crocoll on the 600 S7 calibration segments (analysis/staged/env/CRC_criteria.md Section 6). Reads files only.

  python3 -I crc_s7.py --flights s7_flights.csv --features s7_features.csv --ref-features s7v5d_features.csv --segments ../../data/s7/s7_segments.csv \
      --calib ../../analysis/staged/env/S7_calib_v5d.json --out ../../analysis/staged/env/CRC_calib.json

The rule is the one every S8 flyer got (s78_eval.pick_global at the margin of the frozen file): the smallest grid c with at most a = 17 of 600 lost, at W 20 and at W 50. The frozen file is only read;
E2's scale does not change. --ref-features = the S7 table behind the frozen file: it must reproduce that file's entries (check R), then it gives the in-sample ratios.
Exit code: 0 frozen, 1 mechanics FAIL (nothing written).
"""
import argparse
import hashlib
import json
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c0_eval as C  # noqa: E402
import fc_eval as FC  # noqa: E402
import s78_eval as S  # noqa: E402

OURS, TWIN = 'e2cm5', 'e0cm5_pool'
BUILDS = ('crc5n', 'crc5x_pool')                      # the order of the request
FROZEN_SHA = '2aaf08f0668c7ebd88deac367ad706aaf4770ca4f6725999d6e81f24a349dbab'     # S78_criteria.md Section 20 item 1
WEAK_N = 30                                          # CHECK: CRC_criteria.md Section 6: more than 5 % of 600 flights that do not reach the final pass, or flip: WEAK BUILD
KD_LO, KD_HI = 0.3, 3.0                              # NUMERIC: range of the drag scale outside which a flight is listed as unphysical (as in analysis/diag_next/crc_drag_sign.py); reported, never a failure
FORMAT = 'crc-calib-v1'


def flight_checks(fl, ft, seg, tag):
    """C0-C2, L, E of the two builds on the segments of a set. -> list of (name, ok, text)."""
    out, d = [], C.numeric(fl)
    want = {(int(s), f) for s in seg.seed for f in BUILDS}
    have = list(zip(d.seed.astype(int), d.flyer))
    out.append(('C0', len(have) == len(want) and set(have) == want and (d.tag == tag).all(), f'{len(have)} rows for {len(want)} expected flights, tag {tag}'))
    good = (d.exists == 1) & (d.readable == 1) & (d.log_finite == 1) & (d.cfg_sim_n == 0)
    out.append(('C1', bool(good.all()), f'complete, readable, finite log, no setup override: {int(good.sum())} of {len(d)}'))
    e = d[d.entered == 1]
    out.append(('C2', sorted(zip(ft.seed.astype(int), ft.flyer)) == sorted(zip(e.seed.astype(int), e.flyer)), f'export rows {len(ft)} for {len(e)} entered flights'))
    bad = []
    for n, g in e.groupby('flyer'):
        w = FC.WLAW['pool'] if n.endswith('_pool') else (None, None, 0.01)
        ok = (g.n_law_app == 0) & (g.cal_present == (1 if n.startswith('crc5x') else 0))
        for c, v in zip(('sig_h', 'tau_h', 'q_wbar'), w):
            v = g['em0_' + c] if v is None else v
            ok &= (g['em_' + c] - v).abs() <= FC.LAW_REL * np.abs(v)
        bad += [f'{n}:{int(s)}' for s in g.seed[~ok]]
    out.append(('L', not bad, 'constant wind law held, none applied, batch fit only in crc5x_pool' + (f' -> {bad[:6]}' if bad else '')))
    k = ft[['kd1', 'kd2', 'ram1']].astype(float)
    bad = [n for n, i in ft.groupby('flyer').groups.items() if ((k.loc[i, 'kd1'] == 1) | (k.loc[i, 'kd2'] == 1)).any() or k.loc[i, 'ram1'].max() - k.loc[i, 'ram1'].min() <= 1e-9 * k.loc[i, 'ram1'].max()]
    out.append(('E', not bad, 'the drag scale is an estimate and the accelerometer noise is measured in flight' + (f' -> {bad}' if bad else '')))
    return out


def mechanics(fl, ft, ref, seg, cal, sha):
    """-> list of (name, ok, text)."""
    out, miss = flight_checks(fl, ft, seg, 's7'), []
    if sha != FROZEN_SHA:
        miss.append('sha256 of the calibration file')
    for f in (OURS, TWIN) + tuple(cal['chosen'].values()):
        fd = S.FlyerData(ref, seg, f)
        for W in S.WV:
            r, z = S.calibrate_globals({f: fd}, cal['margin'], W)[f], cal['flyers'][f][f'W{W}']
            if r['idx'] != z['idx'] or r['lost_n'] != z['lost_n'] or abs(r['mean_S'] - z['mean_S']) > 1e-9 * z['mean_S']:
                miss.append(f'{f} W {W}')
    out.append(('R', not miss, 'the frozen file is the one of S8 and the reference table reproduces its entries' + (f' -> {miss}' if miss else '')))
    return out


def health(fl, ft):
    """-> lines, weak builds (more than WEAK_N flights not in the final pass or flipped), {build: flights with an unphysical drag scale}."""
    lines, weak, un, d = [], [], {}, C.numeric(fl)
    for f in BUILDS:
        g = d[d.flyer == f]
        non, flip = int((g.entered != 1).sum()), int((g.tilt_max > S.TILT_MAX).sum())
        k = ft[ft.flyer == f][['kd1', 'kd2']].astype(float)
        un[f] = int(((k < KD_LO) | (k > KD_HI)).any(axis=1).sum())
        if int(((g.entered != 1) | (g.tilt_max > S.TILT_MAX)).sum()) > WEAK_N:
            weak.append(f)
        lines.append(f'{f}: not in the final pass {non}, flipped {flip} of {len(g)}; drag scale outside {KD_LO:g}-{KD_HI:g} on {un[f]}')
    return lines, weak, un


def freeze(ft, ref, seg, cal, fl):
    codes, cls = S.day_codes(seg), seg['class'].astype(str).to_numpy()
    fds = {**{f: S.FlyerData(ref, seg, f) for f in {OURS, TWIN, *cal['chosen'].values()}}, **{f: S.FlyerData(ft, seg, f) for f in BUILDS}}
    glob = {W: S.calibrate_globals({f: fds[f] for f in BUILDS}, cal['margin'], W) for W in S.WV}
    res = dict(format=FORMAT, frozen_file_sha256=FROZEN_SHA, margin=cal['margin'], ours={f'W{W}': cal['flyers'][OURS][f'W{W}'] for W in S.WV},
               flyers={f: {f'W{W}': glob[W][f] for W in S.WV} for f in BUILDS}, weak=[], unphysical={}, deff_by_flyer=S.estimate_deff({f: fds[f] for f in BUILDS}, codes)[1])
    lines, res['weak'], res['unphysical'] = health(fl, ft)
    feas = [f for f in BUILDS if not glob[S.W_MAIN][f]['infeasible']] or list(BUILDS)
    res['opponent'] = max(feas, key=lambda f: glob[S.W_MAIN][f]['mean_S'])
    res['in_sample'] = {}
    for W in S.WV:
        so, lo = S.S_at(fds[OURS], W, cal['flyers'][OURS][f'W{W}']['idx'])
        lines.append(f'W {W} (+-{W // 2} m), in-sample on S7: {OURS} c {cal["flyers"][OURS][f"W{W}"]["c"]:.1f} (frozen), mean S {so.mean():.1f} m, lost {int(lo.sum())}')
        for f in BUILDS + (TWIN,) + tuple(cal['chosen'].values()):
            r = glob[W][f] if f in BUILDS else cal['flyers'][f][f'W{W}']
            s, l = S.S_at(fds[f], W, r['idx'])
            pt, a, b = S.day_boot(so, s, codes)
            part = ' / '.join(f'{so[cls == c].sum() / max(s[cls == c].sum(), 1e-9):.2f}' for c in ('light', 'moderate', 'strong'))
            res['in_sample'].setdefault(f'W{W}', {})[f] = [pt, a, b]
            lines.append(f'  {f:13s} c {r["c"]:.1f}{" INFEASIBLE" if r["infeasible"] else ""}, mean S {s.mean():6.1f} m, lost {int(l.sum()):3d}; {OURS} / it {pt:.3f} [{a:.3f}, {b:.3f}] | light / moderate / strong {part}'
                         + ('   <- opponent on the S8 segments' if f == res['opponent'] and W == S.W_MAIN else ''))
    lines.append('READING (CRC_criteria.md Section 6): ' + reading(res))
    return res, lines


def reading(res):
    r = res['in_sample'][f'W{S.W_MAIN}'][res['opponent']][0]
    if set(res['weak']) == set(BUILDS):
        return 'VOID: both builds are weak; no scale is used, the cause is looked for first'
    w = f'WEAK BUILD {res["weak"]}: not quoted as beaten; ' if res['weak'] else ''
    if r <= 1:
        return w + f'{OURS} / {res["opponent"]} = {r:.3f} <= 1 on S7: STOP, the S8 segments are not flown before the user has decided'
    return w + f'scales frozen, opponent {res["opponent"]}; proposed next: both builds on the 600 S8 segments, when the user names the run'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ('flights', 'features', 'ref-features', 'segments', 'calib', 'out'):
        ap.add_argument('--' + k, required=True)
    a = ap.parse_args(argv)
    raw = open(a.calib, 'rb').read()
    cal, seg = json.loads(raw), S.load_segments(a.segments)
    S.check_seeds(seg, S.S7_RANGE, 'S7')
    fl, ft, ref = pd.read_csv(a.flights), S.load_features([a.features]), S.load_features([a.ref_features])
    mech = mechanics(fl, ft, ref, seg, cal, hashlib.sha256(raw).hexdigest())
    for n, ok, t in mech:
        print(f'{n} {"PASS" if ok else "FAIL"}: {t}')
    if not all(ok for _, ok, _ in mech):
        print('MECHANICS FAIL: nothing frozen, no ratio printed')
        return 1
    res, lines = freeze(ft, ref, seg, cal, fl)
    print('\n'.join(lines))
    with open(a.out, 'w') as f:
        json.dump(res, f, indent=1)
    return 0


if __name__ == '__main__':
    sys.exit(main())
