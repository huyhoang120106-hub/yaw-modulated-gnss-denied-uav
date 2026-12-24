"""The rival Crocoll on the 600 S8 test segments (analysis/staged/env/CRC_criteria.md Section 7), added after the test set had been opened. Reads files only; nothing is tuned here.

  python3 -I crc_s8.py --flights s8_flights.csv --features s8_features.csv --ref-features <official s8_features.csv> --ref-flights ../../analysis/staged/env/S8_flights.csv \
      --tol s8_tol.csv --ref-tol <official s8_tol.csv> --segments ../../data/s8/s8_segments.csv --calib ../../analysis/staged/env/S7_calib_v5d.json --crc-calib ../../analysis/staged/env/CRC_calib.json --out r.txt

Judged: E2 / the opponent frozen on S7, mean safe distance at the frozen scales, W 20, 90 % day-block interval: the rule of P1. Everything else is printed beside it, none a claim.
Exit code: 0 judged, 1 mechanics FAIL (no ratio printed).
"""
import argparse
import hashlib
import json
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crc_s7 as Z  # noqa: E402
import s78_eval as S  # noqa: E402
import s8_tables as T8  # noqa: E402

CRC_SHA = '5f62b07c06f38e9af43e9430eab9a84cb0920b93c5c73d3ed7525752cfdc8ed7'         # CRC_calib.json, CRC_S7.md
OURS = Z.OURS


def others(cal):
    return (Z.TWIN,) + tuple(cal['chosen'].values())


def ref_check(ref, table, seg, cal):
    """The official S8 export must give back the published per-flight stop distance and loss of every flyer used here. -> list of what differs."""
    miss = []
    for f in (OURS,) + others(cal):
        fd, t = S.FlyerData(ref, seg, f), table[table.flyer == f].set_index('seed').reindex(seg.seed)
        for W in S.WV:
            i = cal['flyers'][f][f'W{W}']['idx']
            ds, lost = np.nan_to_num(fd.DS[W][:, i]), fd.lost[W][:, i]
            if (lost.astype(int) != t[f'lost{W}'].to_numpy()).any() or (np.abs(ds - t[f'stop{W}'].fillna(0).to_numpy(float)) > 0.0501).any():       # NUMERIC: the table is written with one decimal
                miss.append(f'{f} W {W}')
    return miss


def mechanics(fl, ft, ref, table, seg, cal, sha, crc_sha):
    out = Z.flight_checks(fl, ft, seg, 's8')
    bad = [n for n, a, b in (('S7_calib_v5d.json', sha, Z.FROZEN_SHA), ('CRC_calib.json', crc_sha, CRC_SHA)) if a != b] + ref_check(ref, table, seg, cal)
    out.append(('R', not bad, 'both calibration files are the frozen ones and the official S8 export gives back the published table' + (f' -> {bad}' if bad else '')))
    return out


def judge(ft, ref, seg, cal, crc, fl):
    codes, cls, src = S.day_codes(seg), seg['class'].astype(str).to_numpy(), seg['source'].astype(str).str.split('_').str[0].to_numpy()
    names = Z.BUILDS + others(cal)
    fds = {f: S.FlyerData(ft if f in Z.BUILDS else ref, seg, f) for f in (OURS,) + names}
    ix = {f: {W: (crc if f in Z.BUILDS else cal)['flyers'][f][f'W{W}']['idx'] for W in S.WV} for f in (OURS,) + names}
    lines, weak, un = Z.health(fl, ft)
    opp, T, band = crc['opponent'], dict(weak=weak, unphysical=un), cal['x_max'] / cal['margin']['m_eff']
    for W in S.WV:
        so, lo = S.S_at(fds[OURS], W, ix[OURS][W])
        lines.append(f'W {W} (+-{W // 2} m), scales frozen on S7, {len(seg)} segments, {len(np.unique(codes))} days. {OURS}: mean S {so.mean():.1f} m, lost {int(lo.sum())}')
        for f in names:
            s, l = S.S_at(fds[f], W, ix[f][W])
            q = S.day_boot(so, s, codes)
            T[(W, f)] = (*q, int(l.sum()))
            part = lambda key, v: ' / '.join('%.3f [%.3f, %.3f]' % S.day_boot(so[key == k], s[key == k], codes[key == k]) for k in v)  # noqa: E731
            lines.append(f'  {f:13s} c {S.CF[ix[f][W]]:.1f}, mean S {s.mean():6.1f} m, lost {int(l.sum()):3d}{" (above the band of P2: unequal safety)" if l.mean() > band else ""}; {OURS} / it {q[0]:.3f} [{q[1]:.3f}, {q[2]:.3f}]'
                         + ('   <- opponent, frozen on S7' if f == opp else ''))
            if f in Z.BUILDS:
                lines.append(f'      light / moderate / strong {part(cls, ("light", "moderate", "strong"))}')
                lines.append(f'      by source {" / ".join(sorted(set(src)))}: {part(src, sorted(set(src)))}')
        s9 = S.equal_distance(fds, codes, OURS, ix[OURS][W], list(names), W)
        T[(W, 's9')] = s9
        lines.append(f'  lost flights at the same mean commanded distance ({s9["D"]:.1f} m): {OURS} {100 * s9["ours"]:.1f} %; '
                     + '; '.join(f'{f} {100 * r["share"]:.1f} % (ratio {r["ratio"]:.1f} [{r["ratio_ci"][0]:.1f}, {r["ratio_ci"][1]:.1f}])' for f, r in s9['rivals'].items()))
        a, b = S.S_at(fds[opp], W, ix[opp][W])[0], S.S_at(fds[Z.TWIN], W, ix[Z.TWIN][W])[0]
        lines.append('  %s / %s %.3f [%.3f, %.3f]' % (opp, Z.TWIN, *S.day_boot(a, b, codes)))
    T['label'] = reading(T[(S.W_MAIN, opp)], opp in weak)
    lines.append(f'READING (CRC_criteria.md Section 7), {OURS} / {opp} at W {S.W_MAIN}: {T["label"]}')
    return lines, T


def tolerance(ft, ref, tol, ref_tol, seg, cal):
    """Table T6 with the two builds: scales cross-fitted over whole days inside S8, +-5 to +-25 m. Descriptive. -> lines, {W: {flyer: (ratio, lo, hi)}}"""
    codes, names = S.day_codes(seg), Z.BUILDS + others(cal)
    keep = ref.flyer.isin((OURS,) + others(cal))
    a = pd.concat([T8.merge_tol(ft, tol), T8.merge_tol(ref[keep], ref_tol[ref_tol.flyer.isin((OURS,) + others(cal))])], ignore_index=True)
    fold, lines, out = T8.folds(codes), ['Advantage against tolerance (rule of table T6, descriptive): scales cross-fitted over 5 folds of whole S8 days; lost in brackets'], {}
    for W in T8.W_TOL:
        c = {f: T8.crossfit(*T8.curves(a, seg, f, W), fold) for f in (OURS,) + names}
        out[W] = {f: S.day_boot(c[OURS][0], c[f][0], codes) for f in names}
        lines.append(f'  +-{W / 2:g} m: {OURS} {c[OURS][0].mean():.1f} m ({int(c[OURS][1].sum())}); ' + '; '.join(f'{f} {T8.f3(out[W][f])} ({int(c[f][1].sum())}{", no feasible scale" if c[f][2] else ""})' for f in names))
    return lines, out


def reading(q, weak):
    if weak:
        return 'WEAK BUILD: the opponent does not fly on more than 5 % of the segments; not quoted as beaten'
    if q[1] > 1:
        return 'AHEAD: the paper may say that E2 flies farther than this method at equal safety, with the note that the rival was added after the test set had been opened'
    return 'BEHIND: the paper must report it among its main results' if q[2] < 1 else 'LEVEL: no difference shown; no claim against this method at +-10 m'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ('flights', 'features', 'ref-features', 'ref-flights', 'tol', 'ref-tol', 'segments', 'calib', 'crc-calib', 'out'):
        ap.add_argument('--' + k, required=True)
    a = ap.parse_args(argv)
    r1, r2 = open(a.calib, 'rb').read(), open(a.crc_calib, 'rb').read()
    cal, crc, seg = json.loads(r1), json.loads(r2), S.load_segments(a.segments)
    S.check_seeds(seg, S.S8_RANGE, 'S8')
    fl, ft, ref = pd.read_csv(a.flights), S.load_features([a.features]), S.load_features([a.ref_features])
    mech = mechanics(fl, ft, ref, pd.read_csv(a.ref_flights), seg, cal, *(hashlib.sha256(r).hexdigest() for r in (r1, r2)))
    lines = [f'{n} {"PASS" if ok else "FAIL"}: {t}' for n, ok, t in mech]
    ok = all(k for _, k, _ in mech)
    if ok:
        res = judge(ft, ref, seg, cal, crc, fl)[0]
        lines += res[:-1] + tolerance(ft, ref, pd.read_csv(a.tol), pd.read_csv(a.ref_tol), seg, cal)[0] + res[-1:]
    else:
        lines.append('MECHANICS FAIL: no ratio printed')
    print('\n'.join(lines))
    with open(a.out, 'w') as f:
        f.write('\n'.join(lines) + '\n')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
