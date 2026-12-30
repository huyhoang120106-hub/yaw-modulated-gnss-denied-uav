"""Does learning the wind lower the drift when the drone flies straight and steady after the loss? Evaluator of SS_criteria.md (stages D and T). Reads one table only.
  python3 -I ss_eval.py --table ss_outages.csv --stage dev|test
Columns as rf_eval.py, plus group (dev, A, B), vm (mean speed in the 40 s after the cut, m/s), yaw_dev, dv. Exit code: 0 evaluated, 1 a check failed (no comparison printed)."""
import argparse
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_eval as E  # noqa: E402

YAW, DV, MOVING = 15.0, 1.5, 1.0                      # CHECK: SS_criteria.md Section 2
GO = 1.05                                             # CHECK: Section 3, smallest ratio with which stage T is opened
N_VEH = {'dev': 1, 'test': 60}                        # CHECK: Section 4, vehicles after R8 and V3


def ratio(d, a, col='e40'):
    """Error of filter a over E2's, every vehicle once: (ratio, 5 %, 95 %, vehicles, outages)."""
    p = d[d.flyer.isin([a, E.OURS])].pivot(index=E.KEY, columns='flyer', values=col)
    x = np.log(np.clip(p.where(np.isfinite(p), E.CAP), E.FLOOR, E.CAP)); m, lo, hi = E.boot(x[a] - x[E.OURS], x.index.get_level_values(0))
    return float(np.exp(m)), float(np.exp(lo)), float(np.exp(hi)), p.index.get_level_values(0).nunique(), len(p)


def best(d, fam):
    """The family's stronger variant on these outages (in the rival's favour)."""
    return min(E.FAM[fam], key=lambda f: ratio(d, f)[0])


def checks(d, stage):
    n = E.N_VEH
    try:
        E.N_VEH = N_VEH[stage]; ck, keep = E.checks(d, stage)
    finally:
        E.N_VEH = n
    g = {'dev': {'dev'}, 'test': {'A', 'B'}}[stage]
    ck.append(('C5', bool((d.yaw_dev <= YAW).all() and (d.dv <= DV).all() and set(d.group) <= g), f'every outage straight and steady by the rule, groups {sorted(set(d.group))}'))
    return ck, keep


def evaluate(d, stage):
    c = best(d, 'constant law'); r = ratio(d, c); t = lambda x: f'{x[0]:.3f} [{x[1]:.3f}, {x[2]:.3f}], {x[3]} vehicles, {x[4]} outages'
    if stage == 'dev':
        read = 'GO: stage T is opened' if r[0] >= GO else 'STOP: learning the wind is dropped as a main contribution, no new log is given to a filter'
    else:
        read = 'LEARNING HELPS in straight and steady flight' if r[1] > 1 else 'LEARNING HURTS' if r[2] < 1 else 'NOT SHOWN'
    L = [f'MEASURE error at 40 s, constant law ({c}) / E2: {t(r)}', f'READING (SS_criteria.md Section {3 if stage == "dev" else 5}): {read}', '-- beside it, no reading --']
    L += [f'{f} / E2 at {s} s: {t(ratio(d, f, "e" + str(s)))}' for f in E.FAM['constant law'] for s in (20, 40, 60)]
    parts = [('hover', d.vm < MOVING), ('moving', d.vm >= MOVING)] + [(f'group {g}', d.group == g) for g in sorted(set(d.group)) if d.group.nunique() > 1]
    L += [f'{n}: {c} / E2 {t(ratio(d[m], c))}' for n, m in parts if m.any() and d[m].vehicle.nunique() > 1]
    L += [f'{k} ({(f := best(d, k))}) / E2 at 40 s: {t(ratio(d, f))}' for k in E.FAM if k != 'constant law']
    e = d[d.flyer == E.OURS]; i = E.boot(np.nan_to_num(e.nees40.to_numpy(float), nan=np.inf) <= E.CHI2, e.vehicle)
    L.append(f'E2 inside its own 95 % ellipse: {100*i[0]:.0f} % [{100*i[1]:.0f}, {100*i[2]:.0f}]; median error of E2 at 20 / 40 / 60 s {e.e20.median():.1f} / {e.e40.median():.1f} / {e.e60.median():.1f} m')
    return dict(flyer=c, ratio=r, reading=read), L


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--table', required=True); ap.add_argument('--stage', choices=('dev', 'test'), required=True)
    a = ap.parse_args(argv); full = pd.read_csv(a.table, dtype={'vehicle': str, 'log_id': str}); d, (out, n, nv) = E.compass(full)
    print(f'R8 compass: {out} of {n} outages out, {nv} vehicles with them'); ck, keep = checks(d, a.stage)
    for k, ok, t in ck:
        print(f'{k} {"PASS" if ok else "FAIL"}: {t}')
    if not all(ok for _, ok, _ in ck):
        print('CHECK FAIL: no comparison printed'); return 1
    r, L = evaluate(keep, a.stage); print('\n'.join(L)); _, k2 = checks(full, a.stage); x = ratio(k2, r['flyer'])
    print(f'without R8: {r["flyer"]} / E2 {x[0]:.3f} [{x[1]:.3f}, {x[2]:.3f}], {x[3]} vehicles')
    return 0


if __name__ == '__main__':
    sys.exit(main())
