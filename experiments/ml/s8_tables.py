"""Secondary tables T1-T6 of S8 (analysis/staged/env/S78_criteria.md Section 20 item 6). Everything is printed, nothing is a claim, and no verdict of s78_eval.py depends on it.

  T1 E2 / each opponent and the law twin by wind source at the frozen scales, W 20 and W 50, lost flights
  T2 self-report: 2-DoF NEES 60 s after the entry
  T3 true run without a stop rule: median L20, L50 per flyer and class
  T4 ratios of P1 and P3 on S7 (in-sample) beside S8
  T5 make-up of the two sets
  T6 advantage against tolerance, W 10-50, scales cross-fitted over 5 folds of whole S8 days

  python3 -I s8_tables.py --features s8_features.csv --tol s8_tol.csv --flights s8_flights.csv --segments data/s8/s8_segments.csv --s7-segments data/s7/s7_segments.csv
                          --calib analysis/staged/env/S7_calib_v5d.json --tests-green --out S8_tables.txt
The mechanics gate of the S8 judge (mechanics_s8) runs first: unless it passes, nothing is computed or printed (L33). Exit 0 printed, 4 gate not passed.
"""
import argparse
import json
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as E  # noqa: E402

OURS = 'e2cm5'
W_TOL = (10, 20, 30, 40, 50)        # CHECK: [m] corridor widths of T6 (+-5 to +-25 m)
W_NEW = (10, 30, 40)                # CHECK: the widths of s8_tol.csv (checks/s5_check.m, tag s8)
K_FOLD, FOLD_SEED = 5, 0            # CHECK: Section 20 item 6
A_RATE = 17/600                     # CHECK: lost allowed per training segment, the S7 allowance (17 of 600)
NEES95 = 5.991                      # SOURCE: chi-square 95 %, 2 DoF


def opponents(cal):
    """[(label, flyer)]: the P1 opponents and the law twin at W 20, fixed on S7."""
    return [*cal['chosen'].items(), ('LAW', cal['chosen_twin'][f'W{E.W_MAIN}'])]


def source(seg):
    return seg.source.astype(str).str.replace(r'_.*', '', regex=True).to_numpy()


def merge_tol(ft, tol):
    """The main export with the ds / dg / L columns of the extra widths; both tables must hold the same flights."""
    key = ['seed', 'flyer']
    cols = [c for c in tol.columns if any(c == f'L{w}' or c.startswith((f'ds{w}_', f'dg{w}_')) for w in W_NEW)]
    if len(cols) != len(W_NEW)*(1 + 2*len(E.CF)):
        raise ValueError('s8_tol.csv lacks a width')
    a, b = ft.sort_values(key).reset_index(drop=True), tol.sort_values(key).reset_index(drop=True)
    if len(a) != len(b) or not (a[key] == b[key]).all().all():
        raise ValueError('s8_tol.csv and s8_features.csv hold different flights')
    return pd.concat([a, b[cols]], axis=1)


def curves(ft, seg, f, W):
    """(S, lost), n x 40: safe distance and loss at every grid scale; a flight without an export row is lost (as FlyerData)."""
    d = ft[ft.flyer == f].set_index('seed').reindex(seg.seed.to_numpy())
    ds, dg = (d[[f'{a}{W}_{i + 1}' for i in range(len(E.CF))]].to_numpy(float) for a in ('ds', 'dg'))
    if (np.diff(np.where(np.isnan(dg), 1.0, dg), axis=1)[~np.isnan(ds[:, 0])] > 1e-12).any():
        raise E.MonotoneError(f'{f} W {W}: dg increases with c')
    lost = np.isnan(ds) | np.isnan(dg) | (dg != 0)
    return np.where(lost, 0.0, ds), lost


def folds(codes):
    """fold of every segment; a day is never split"""
    u = np.unique(codes)
    f = np.empty(len(u), int)
    f[np.random.default_rng(FOLD_SEED).permutation(len(u))] = np.arange(len(u)) % K_FOLD
    return f[np.searchsorted(u, codes)]


def crossfit(S, lost, fold):
    """Each fold uses the smallest scale with at most floor(A_RATE n) lost on the OTHER folds. -> safe distance, lost, folds without a feasible scale"""
    s, l, bad = np.zeros(len(S)), np.ones(len(S), bool), 0
    for k in range(K_FOLD):
        tr, te = fold != k, fold == k
        idx, _, inf = E.pick_global(lost[tr], int(np.floor(A_RATE*tr.sum() + 1e-9)))
        s[te], l[te], bad = S[te, idx], lost[te, idx], bad + inf
    return s, l, bad


def f3(q):
    return f'{q[0]:.3f} [{q[1]:.3f}, {q[2]:.3f}]'


def tables(ft, seg, seg7, cal):
    codes, src, cls, flyers = E.day_codes(seg), source(seg), seg['class'].astype(str).to_numpy(), E.s8_flyers(cal)
    fd = {f: E.FlyerData(ft, seg, f) for f in flyers}
    at = lambda f, W: E.S_at(fd[f], W, cal['flyers'][f][f'W{W}']['idx'])  # noqa: E731
    opp, L, T = opponents(cal), ['S8 secondary tables (S78_criteria.md Section 20 item 6): descriptive, no claim'], {}
    for W in E.WV:
        so, lo = at(OURS, W)
        L.append(f'T1 by wind source, W {W}, frozen scales: {OURS} / other, 90 % day interval; lost ' + '; '.join(f'{OURS} {u} {int(lo[src == u].sum())}/{int((src == u).sum())}' for u in np.unique(src)))
        for lab, f in opp:
            s, l = at(f, W)
            q = {u: E.day_boot(so[src == u], s[src == u], codes[src == u]) for u in np.unique(src)}
            T[('T1', W, lab)] = q
            L.append(f'   {lab} ({f}): ' + '; '.join(f'{u} {f3(v)} lost {int(l[src == u].sum())}' for u, v in q.items()))
    L.append(f'T2 NEES 60 s after the entry (2-DoF; honest: mean / 2 = 1, 95 % of the flights below {NEES95})')
    for f in flyers:
        x = fd[f].feat['nees60'].to_numpy(float)
        g = x[np.isfinite(x)]
        T[('T2', f)] = (g.mean()/2, np.median(g), (g <= NEES95).mean(), len(x) - len(g))
        L.append(f'   {f}: mean / 2 {g.mean()/2:.2f}, median {np.median(g):.2f}, inside {100*(g <= NEES95).mean():.1f} % of {len(g)}; no value {len(x) - len(g)}')
    L.append('T3 median true distance until the error leaves the corridor, no stop rule (no entry = 0 m): W 20 all | ' + ' | '.join(np.unique(cls)) + ' || W 50 the same')
    for f in flyers:
        v = [[float(np.median(np.nan_to_num(fd[f].feat[f'L{W}'].to_numpy(float))[k])) for k in [np.ones(len(seg), bool)] + [cls == c for c in np.unique(cls)]] for W in E.WV]
        T[('T3', f)] = v
        L.append(f'   {f}: ' + ' || '.join(' | '.join(f'{x:.0f}' for x in y) for y in v) + ' m')
    L.append(f'T4 mean S {OURS} / other at W 20: on S7 (in-sample) -> on S8')
    for lab, f in opp:
        r7 = cal['flyers'][OURS]['W20']['mean_S']/cal['flyers'][f]['W20']['mean_S']
        r8 = E.day_boot(at(OURS, 20)[0], at(f, 20)[0], codes)
        T[('T4', lab)] = (r7, r8[0])
        L.append(f'   {lab} ({f}): {r7:.3f} -> {f3(r8)}')
    L.append('T5 make-up, S7 | S8: segments per class and source; quartiles')
    for c in np.unique(cls):
        L.append(f'   {c}: ' + ', '.join(f'{u} {int(((seg7["class"].astype(str) == c) & (source(seg7) == u)).sum())} | {int(((cls == c) & (src == u)).sum())}' for u in np.unique(np.r_[source(seg7), src])))
    for q in ('u_mean_20m', 'sigma_u'):
        L.append(f'   {q} [m/s] 25 / 50 / 75 %: ' + ' | '.join(' / '.join(f'{x:.2f}' for x in np.percentile(g[q], [25, 50, 75])) for g in (seg7, seg)))
    fold = folds(codes)
    L.append(f'T6 advantage against tolerance: {OURS} / other, scales cross-fitted over {K_FOLD} folds of whole S8 days (the frozen-scale result at W 20 is P1); lost in brackets')
    for W in W_TOL:
        C = {f: crossfit(*curves(ft, seg, f, W), fold) for f in [OURS] + [f for _, f in opp]}
        o = C[OURS]
        T[('T6', W)] = {lab: E.day_boot(o[0], C[f][0], codes) for lab, f in opp}
        L.append(f'   +-{W/2:g} m: {OURS} {o[0].mean():.1f} m ({int(o[1].sum())}); ' + '; '.join(f'{lab} {f3(T[("T6", W)][lab])} ({int(C[f][1].sum())}{", no feasible scale" if C[f][2] else ""})' for lab, f in opp))
    return L, T


def main(argv=None):
    ap = argparse.ArgumentParser()
    for x in ('--features', '--tol', '--flights', '--segments', '--s7-segments', '--calib', '--out'):
        ap.add_argument(x, required=True)
    ap.add_argument('--tests-green', action='store_true')
    a = ap.parse_args(argv)
    cal = json.load(open(a.calib))
    if cal.get('version') != 'v5d':
        ap.error('S8 is read only with S7_calib_v5d.json')
    ft, seg = E.load_features([a.features]), E.load_segments(a.segments)
    fl = pd.read_csv(a.flights, dtype={c: str for c in E._dg2().STR_COLS})
    v = E.mech_verdict(E.mechanics_s8(fl, ft, seg, cal, a.tests_green))
    L = [f'S8 MECHANICS {v}'] + (tables(merge_tol(ft, pd.read_csv(a.tol)), seg, E.load_segments(a.s7_segments), cal)[0] if v == 'PASS' else ['nothing is computed (L33)'])
    open(a.out, 'w').write('\n'.join(L) + '\n')
    print('\n'.join(L))
    return 0 if v == 'PASS' else 4


if __name__ == '__main__':
    sys.exit(main())
