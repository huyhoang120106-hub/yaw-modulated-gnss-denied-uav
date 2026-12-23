"""Simple stop rules as rivals of a flyer's own error bound (analysis/staged/env/S78_criteria.md Section 16). Secondary results of S8; the main verdict of s78_eval.py is untouched.

Every rule uses only what a flyer knows on board at the final entry and stops at one distance D from the entry; safe distance S = D if the flight's true error stays within W/2 up to D, else 0 (lost).
A flight that did not enter is lost (as FlyerData).
  fixed   D = k                       one distance for every flight
  wstd    D = k s^-p                  s = standard deviation of the flyer's OWN wind estimate over the last 60 s before the entry (1 Hz log), rms of N and E
p is the least-squares slope of log L on log s, k the largest value with at most a = 17 of the 600 S7 flights lost (the same allowance as every own-bound scale).

  python3 -I s8_rivals.py extract --mats DIR --prefix s7 --out wstd.csv                                     (1 Hz logs -> s per flight)
  python3 -I s8_rivals.py freeze  --features s7*.csv --wstd wstd.csv --segments data/s7/s7_segments.csv --out S7_rivals.json          (S7 seeds only)
  python3 -I s8_rivals.py judge   --features s8*.csv --wstd wstd.csv --segments S8.csv --calib S7_calib_v5d.json --rivals S7_rivals.json   (S8 seeds only)
"""
import argparse
import csv
import glob
import json
import os
import re
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as E  # noqa: E402

T_WIN = 60                                          # CHECK: [s] window of the wind standard deviation (as RL_criteria.md, the real-flight test)
N_MIN = 5                                           # CHECK: [samples] fewer 1 Hz samples than this: no value, the flight counts as lost
A_LOST = 17                                         # CHECK: lost flights allowed on the 600 S7 segments, margin of S7_calib_v5b.json (own bounds use the same)
OURS, ABL = 'e2cm5', 'e0cm5'
COMP = ('iaer1005', 'vb5', 'e0p_def')               # the S8 opponents chosen on S7 (S7_calib_v5b.json)
NO_WIND = ('e0p_def',)                              # drag fusion off: it has no wind estimate, so only the fixed rule
FLYERS = (OURS, ABL) + COMP
RULES = ('fixed', 'wstd')
FORMAT = 's8-rivals-v1'


def pairs():
    return [(f, r) for f in FLYERS for r in RULES if not (r == 'wstd' and f in NO_WIND)]


def wind_std(t, wind, t_entry):
    """rms over N, E of the standard deviation of the 1 Hz wind estimate (2 x n) in the last T_WIN s up to t_entry; NaN without an entry or with < N_MIN samples."""
    if not np.isfinite(t_entry):
        return np.nan
    k = np.flatnonzero(np.asarray(t) <= t_entry)[-T_WIN:]
    return float(np.sqrt(np.asarray(wind)[:2, k].var(axis=1).mean())) if len(k) >= N_MIN else np.nan


def extract_one(path):
    import scipy.io as io
    r = io.loadmat(path, squeeze_me=True, struct_as_record=False)['r']
    te = float(r.events.t_entry) if np.size(r.events.t_entry) == 1 else np.nan
    return [str(r.flyer), int(r.seed), wind_std(r.env.t + float(r.t_loss), r.env.wind_hat, te)]


def extract(folder, prefix, out):
    fs = [f for f in sorted(glob.glob(os.path.join(folder, prefix + '_*.mat'))) if re.sub(r'_\d{5}\.mat$', '', os.path.basename(f))[len(prefix) + 1:] in FLYERS]
    rows = [extract_one(f) for f in fs]
    with open(out, 'w', newline='') as h:
        csv.writer(h).writerows([['flyer', 'seed', 's60']] + rows)
    return len(rows)


def column(ft, ws, seg, flyer, W):
    """-> true run L (0 = not entered) and s, both in the order of the segments"""
    d = ft[ft.flyer == flyer].set_index('seed').reindex(seg.seed.to_numpy())
    s = ws[ws.flyer == flyer].set_index('seed').s60.reindex(seg.seed.to_numpy()).to_numpy(float) if flyer not in NO_WIND else np.full(len(seg), np.nan)
    return d[f'L{W}'].fillna(0).to_numpy(float), s


def stop_at(rule, s, k, p):
    if rule == 'fixed':
        return np.full(len(s), float(k))
    with np.errstate(divide='ignore', invalid='ignore'):
        D = k*np.asarray(s, float)**(-p)
    return np.where(np.isfinite(D), D, 0.0)


def fit(rule, L, s, a=A_LOST):
    if rule == 'fixed':
        p, y = 0.0, L
    else:
        ok = (L > 0) & np.isfinite(s) & (s > 0)
        p = float(max(0.0, -np.polyfit(np.log(s[ok]), np.log(L[ok]), 1)[0]))
        y = np.where(np.isfinite(s) & (s > 0), L*np.where(s > 0, s, 1.0)**p, 0.0)
    return float(np.sort(y)[a]*(1 - 1e-9)), p       # y > k on all but the a smallest: at most a flights lost


def score(rule, L, s, k, p):
    D = stop_at(rule, s, k, p)
    lost = ~(L > D) | (D <= 0)
    return np.where(lost, 0.0, D), lost


def check_wstd(ws, seg):
    for f in FLYERS:
        if f in NO_WIND:
            continue
        got = ws[ws.flyer == f].seed.tolist()
        if sorted(got) != sorted(seg.seed.tolist()):
            raise ValueError(f'wind table: {f} has {len(got)} rows, not one for each of the {len(seg)} segments')


def freeze(ft, ws, seg, production=True):
    if production:
        E.check_seeds(seg, (94001, 94600), 'freeze')
    check_wstd(ws, seg)
    out = dict(format=FORMAT, a=A_LOST, n=len(seg), t_win=T_WIN, rules={}, best={})
    for W in E.WV:
        tab = {}
        for f, r in pairs():
            L, s = column(ft, ws, seg, f, W)
            k, p = fit(r, L, s)
            S, lost = score(r, L, s, k, p)
            tab[f'{f}:{r}'] = dict(k=k, p=p, mean_S=float(S.mean()), lost_n=int(lost.sum()))
        out['rules'][f'W{W}'] = tab
        rivals = [x for x in tab if not x.startswith(OURS + ':')]
        out['best'][f'W{W}'] = max(rivals, key=lambda x: tab[x]['mean_S'])      # the strongest simple rule on any OTHER estimator, fixed before S8
    return out


def judge(ft, ws, seg, cal, riv, production=True):
    """Lines and a table. R = mean S of e2cm5 with its frozen own-bound scale / mean S of the rule; day-block bootstrap, 90 % interval."""
    if production:
        E.check_seeds(seg, (93201, 93800), 'judge')
    if riv.get('format') != FORMAT or cal.get('version') != 'v5d':     # Section 20 item 2: E2's frozen scales are the same in v5b and v5d
        raise ValueError('frozen files of another version')
    check_wstd(ws, seg)
    codes, lines, T = E.day_codes(seg), [], {}
    fd = E.FlyerData(ft, seg, OURS)
    src = seg.source.astype(str).str.replace(r'_z.*', '', regex=True).to_numpy()
    for W in E.WV:
        So, lo = E.S_at(fd, W, cal['flyers'][OURS][f'W{W}']['idx'])
        lines.append(f'W {W}: {OURS} own bound mean S {So.mean():.1f} m, lost {int(lo.sum())} of {len(seg)}')
        for f, r in pairs():
            z = riv['rules'][f'W{W}'][f'{f}:{r}']
            L, s = column(ft, ws, seg, f, W)
            S, lost = score(r, L, s, z['k'], z['p'])
            R = E.day_boot(So, S, codes)
            lab = E.label(R[1], R[2], 1.0)
            tag = ' <- strongest rule on S7' if f'{f}:{r}' == riv['best'][f'W{W}'] else ' (same estimator)' if f == OURS else ''
            T[(W, f, r)] = R + (lab, int(lost.sum()))
            by = '; '.join(f'{u} {int(lost[src == u].sum())}/{int((src == u).sum())}' for u in np.unique(src))
            lines.append(f'  vs {f}:{r}: mean S {S.mean():.1f} m, lost {int(lost.sum())} ({by}); R {R[0]:.3f} [{R[1]:.3f}, {R[2]:.3f}] {lab}{tag}')
        lines.append(f'  {OURS} own bound lost by wind source: ' + '; '.join(f'{u} {int(lo[src == u].sum())}/{int((src == u).sum())}' for u in np.unique(src)))
    return lines, T


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd', choices=('extract', 'freeze', 'judge'))
    for x in ('--mats', '--prefix', '--out', '--wstd', '--segments', '--calib', '--rivals'):
        ap.add_argument(x)
    ap.add_argument('--features', nargs='+')
    a = ap.parse_args(argv)
    if a.cmd == 'extract':
        print(extract(a.mats, a.prefix, a.out), 'flights')
        return 0
    ft, ws, seg = E.load_features(a.features), pd.read_csv(a.wstd), E.load_segments(a.segments)
    if a.cmd == 'freeze':
        z = freeze(ft, ws, seg)
        json.dump(z, open(a.out, 'w'), indent=1)
        print(json.dumps(z, indent=1))
        return 0
    lines, _ = judge(ft, ws, seg, json.load(open(a.calib)), json.load(open(a.rivals)))
    print('\n'.join(lines))
    if a.out:
        open(a.out, 'w').write('\n'.join(lines) + '\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
