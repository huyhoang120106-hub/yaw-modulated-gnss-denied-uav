"""Safe time at equal safety on recorded real flights (RF_criteria.md Section 14, F4, side result): one safety scale per filter, chosen on the dev half, frozen, judged once on the test half. The recipe of S7 / S8.

  python3 -I rf_scale.py --calibrate DEV.csv --out RF_scales.json
  python3 -I rf_scale.py --judge TEST.csv --scales RF_scales.json

Reads the table of rf_eval.py plus tout20, tout50 [s] (the error first passes W/2; inf = never) and g20, g50 (stop time in GNSS epochs of 0.2 s, one per scale 0.1 ... 10).
"""
import argparse
import json
import os
import sys
from types import SimpleNamespace

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_eval as E  # noqa: E402
import s78_eval as Z  # noqa: E402

C = np.round(np.arange(1, 101) / 10, 1)               # rf_params.m r.cgrid
EP = 0.2                                              # [s] GNSS epoch
WS = (20, 50)                                         # +-10 m (the judged tolerance) and +-25 m
UNEQUAL = 0.02                                        # CHECK: S78_criteria.md: a comparison is marked when the lost shares differ by more than 2 points


def load(d):
    """{flyer: {W: (stop [s] n x 100, lost n x 100, t_out n)}}, vehicle of each outage."""
    out, key = {}, None
    for f, g in d.groupby('flyer'):
        g = g.sort_values(E.KEY); k = list(map(tuple, g[E.KEY].to_numpy()))
        if key is not None and k != key:
            raise SystemExit('refused: the filters do not hold the same outages')
        key = k; out[f] = {}
        for W in WS:
            s = np.array([list(map(int, x.split())) for x in g[f'g{W}'].astype(str)], float) * EP
            if s.shape[1] != C.size or (np.diff(s, axis=1) > 1e-9).any():
                raise SystemExit(f'refused: {f} W {W}: not {C.size} stop times that fall with the scale')
            t = g[f'tout{W}'].to_numpy(float); out[f][W] = (s, t[:, None] <= s + 1e-9, t)
    return out, np.array([k[0] for k in key])


def at(x, i):
    s, l, _ = x
    return np.where(l[:, i], 0., s[:, i]), l[:, i]


def calibrate(d):
    """The smallest scale with at most a lost outages (S7: s78_eval.margin, one design effect for all filters, clusters = vehicles); then in each family the filter with the longest mean safe time."""
    x, veh = load(d); n = len(veh); r = dict(n=n, vehicles=int(len(set(veh))))
    for W in WS:
        deff, _ = Z.estimate_deff({f: SimpleNamespace(n=n, lost={W: v[W][1]}) for f, v in x.items()}, pd.factorize(veh)[0], W)
        mg = Z.margin(n, deff, m=n); q = dict(margin=mg, flyers={}, opponent={})
        for f, v in x.items():
            ok = np.where(v[W][1].sum(0) <= mg['a'])[0]; i = int(ok[0]) if ok.size else C.size - 1; s, l = at(v[W], i)
            q['flyers'][f] = dict(c=float(C[i]), feasible=bool(ok.size), lost=int(l.sum()), mean_safe=float(s.mean()))
        for fam, vs in E.FAM.items():
            q['opponent'][fam] = max(vs, key=lambda f: (q['flyers'][f]['feasible'], q['flyers'][f]['mean_safe']))
        t = x[E.OURS][W][2]; T = np.arange(0, 301) * EP; q['fixed'] = float(T[np.where((t[:, None] <= T + 1e-9).sum(0) <= mg['a'])[0][-1]])      # the same filter, stopping after a fixed time
        r[str(W)] = q
    return r


def judge(d, sc):
    x, veh = load(d); n = len(veh); code = pd.factorize(veh)[0]; res, L = {}, []
    for W in WS:
        q = sc[str(W)]; mg = dict(q['margin']); mg['m_eff'] = max(1, int(round(n / mg['deff']))); xm = Z.x_max(mg) / mg['m_eff']
        i = lambda f: int(np.argmin(abs(C - q['flyers'][f]['c'])))
        s0, l0 = at(x[E.OURS][W], i(E.OURS)); safe = bool(l0.mean() <= xm); o = dict(safe=safe, lost=float(l0.mean()), mean=float(s0.mean()))
        L.append(f'F4 +-{W // 2} m, {n} outages, {len(set(veh))} vehicles: E2 scale {q["flyers"][E.OURS]["c"]}, lost {int(l0.sum())} ({100 * l0.mean():.1f} %, at most {100 * xm:.1f} %) -> {"SAFE" if safe else "NOT SAFE"}, mean safe time {s0.mean():.1f} s')
        for fam, f in q['opponent'].items():
            s, l = at(x[f][W], i(f)); p, lo, hi = Z.day_boot(s0, s, code); lab = {'WIN': 'BETTER', 'LOSE': 'WORSE'}.get(Z.label(lo, hi), 'LEVEL'); un = abs(l.mean() - l0.mean()) > UNEQUAL
            o[fam] = dict(flyer=f, ratio=p, lo=lo, hi=hi, label=lab, lost=float(l.mean()), unequal=bool(un))
            L.append(f'   {fam:12s} ({f}): scale {q["flyers"][f]["c"]}, lost {100 * l.mean():.1f} %, {s.mean():.1f} s; E2 / rival {p:.3f} [{lo:.3f}, {hi:.3f}] -> E2 {lab}' + (' (unequal safety)' if un else '') + ('' if q['flyers'][f]['feasible'] else ' (no safe scale on dev)'))
        t = x[E.OURS][W][2]; l = t <= q['fixed'] + 1e-9; s = np.where(l, 0., q['fixed']); p, lo, hi = Z.day_boot(s0, s, code); o['fixed'] = dict(ratio=p, lo=lo, hi=hi, lost=float(l.mean()))
        L.append(f'   E2\'s own filter with a fixed stop at {q["fixed"]:.1f} s: lost {100 * l.mean():.1f} %, {s.mean():.1f} s; own bound / fixed {p:.3f} [{lo:.3f}, {hi:.3f}]')
        lb = [o[f]['label'] for f in E.PUBLISHED]
        o['reading'] = 'E2 IS NOT SAFE with the scale of the dev half: no claim' if not safe else 'E2 WORSE than ' + ', '.join(f for f in E.PUBLISHED if o[f]['label'] == 'WORSE') if 'WORSE' in lb else 'E2 stays safe longer than IAE, VB and PX4 at equal safety' if set(lb) == {'BETTER'} else 'PARTLY: longer than ' + (', '.join(f for f in E.PUBLISHED if o[f]['label'] == 'BETTER') or 'none')
        L.append(f'   READING F4 +-{W // 2} m (side result): ' + o['reading']); res[W] = o
    return res, L


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--calibrate'); ap.add_argument('--out'); ap.add_argument('--judge'); ap.add_argument('--scales'); a = ap.parse_args(argv)
    half = 'dev' if a.calibrate else 'test'
    ck, keep = E.checks(E.compass(pd.read_csv(a.calibrate or a.judge, dtype={'vehicle': str, 'log_id': str}))[0], half)
    if not all(ok for _, ok, _ in ck):
        print('CHECK FAIL (rf_eval.py): nothing computed'); return 1
    if a.calibrate:
        r = calibrate(keep); json.dump(r, open(a.out, 'w'), indent=1); print(json.dumps(r, indent=1)); return 0
    print('\n'.join(judge(keep, json.load(open(a.scales)))[1])); return 0


if __name__ == '__main__':
    sys.exit(main())
