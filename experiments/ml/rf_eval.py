"""Whole filters on recorded real flights with GNSS hidden: evaluator of RF_criteria.md. Reads one table only, no log and no coordinates.

  python3 -I rf_eval.py --table rf_outages.csv --half test

One row per (outage, flyer): half, vehicle, log_id, cut, flyer, t_pre [s], t_move [s], v_std [m/s], gnss_after, pre95 [m], e20, e40, e60 [m], nees40, logdet40, stop20, lost20, stop50, lost50, mag_sd [deg].
Exit code: 0 evaluated, 1 a check failed (no comparison printed).
"""
import argparse
import sys

import numpy as np
import pandas as pd

OURS = 'e2cm5'
FAM = {'IAE': ['iaer1005', 'iaer1005_q10'], 'VB': ['vb5', 'vb5_q05'], 'PX4': ['e0p_def', 'e0p_def_hd'], 'Crocoll': ['crc5x_pool'], 'constant law': ['e0cm5_pool', 'e0cm5_dev']}
FLYERS = [OURS] + [f for v in FAM.values() for f in v]
PUBLISHED = ('IAE', 'VB', 'PX4')
FLOOR, CAP = 2.0, 500.0                               # CHECK: [m] accuracy of the GNSS reference (rule U1), and the value of a diverged filter
PRE95, DROP_MAX = 3.0, 0.10                           # CHECK: [m] a filter that does not follow GNSS before the cut; largest share of outages that may be dropped for it
N_VEH = 30                                            # CHECK: vehicles in the half (power, RF_criteria.md Section 5)
T_PRE, T_MOVE, V_STD = 300.0, 60.0, 1.5               # CHECK: rule R7
INSIDE_MIN, CHI2 = 0.80, 5.991                        # CHECK: as RL-1 P2; 95 % of a 2D error
MAG_SD = 20.0                                        # CHECK: [deg] rule R8 (RF_criteria.md Section 14): spread of the compass heading against the vehicle's own yaw, before the cut
REPS, SEED, PCT = 2000, 20261226, (5, 95)
KEY = ['vehicle', 'log_id', 'cut']


def boot(x, veh):
    """Mean over vehicles of the vehicle means, 90 % interval from resampled vehicles."""
    m = pd.Series(np.asarray(x, float)).groupby(np.asarray(veh)).mean().to_numpy()
    ix = np.random.default_rng(SEED).integers(0, len(m), (REPS, len(m)))
    return (float(m.mean()), *map(float, np.percentile(m[ix].mean(1), PCT)))


def label(lo, hi, zero=0.):
    return 'BETTER' if lo > zero else 'WORSE' if hi < zero else 'LEVEL'


def compass(d):
    """Rule R8, before anything else and from the log alone: an outage whose compass was unusable before the cut does not count. -> table without them, (outages out, outages of all, vehicles out)."""
    ok = d.mag_sd <= MAG_SD                           # no sample at all = NaN = out
    if (ok.groupby([d[k] for k in KEY]).nunique() > 1).any():
        raise SystemExit('refused: one outage, two compass values')
    n = lambda x: len(x.drop_duplicates(KEY))
    return d[ok], (n(d[~ok]), n(d), d.vehicle.nunique() - d[ok].vehicle.nunique())


def checks(d, half):
    """-> list of (name, ok, text), and the table without the dropped outages."""
    out = []
    n = d.groupby(KEY).flyer.agg(lambda s: sorted(s) == sorted(FLYERS))
    out.append(('C0', bool(len(n) and n.all()) and set(d.half) == {half}, f'{int(n.sum())} of {len(n)} outages hold each of the {len(FLYERS)} flyers once, half {sorted(set(d.half))}'))
    out.append(('C1', bool((d.gnss_after == 0).all()), 'no GNSS sample reached a filter after the cut'))
    c = d.drop_duplicates(KEY)
    ok = bool((c.t_pre >= T_PRE).all() and (c.t_move >= T_MOVE).all() and (c.v_std >= V_STD).all() and c.groupby(['vehicle', 'log_id']).cut.nunique().max() <= 3 and c.groupby('vehicle').log_id.nunique().max() <= 2)
    out.append(('C2', ok, 'rule R7, at most 3 outages a flight and 2 flights a vehicle'))
    bad = d.assign(b=~(d.pre95 <= PRE95)).groupby(KEY).b.any()
    out.append(('C3', float(bad.mean()) <= DROP_MAX, f'{int(bad.sum())} of {len(bad)} outages dropped for all flyers: a filter did not follow GNSS before the cut ({", ".join(sorted(set(d.flyer[~(d.pre95 <= PRE95)]))) or "none"})'))
    keep = d.merge(bad[~bad].reset_index()[KEY], on=KEY)
    out.append(('C4', keep.vehicle.nunique() >= N_VEH, f'{keep.vehicle.nunique()} vehicles, {len(keep.drop_duplicates(KEY))} outages'))
    return out, keep


def evaluate(d):
    w = {f: g.set_index(KEY).sort_index() for f, g in d.groupby('flyer')}
    veh = w[OURS].index.get_level_values(0).to_numpy()
    err = {f: np.clip(np.where(np.isfinite(g.e40), g.e40, CAP), FLOOR, CAP) for f, g in w.items()}
    ls = {f: np.where(np.isfinite(g.nees40) & np.isfinite(g.logdet40), -.5 * (g.nees40 + g.logdet40), np.nan) for f, g in w.items()}
    res, L = {}, []
    for fam, vs in FAM.items():
        best = min(vs, key=lambda f: boot(np.log(err[f]), veh)[0])
        p, lo, hi = boot(np.log(err[best] / err[OURS]), veh)
        res[fam] = dict(flyer=best, ratio=float(np.exp(p)), lo=float(np.exp(lo)), hi=float(np.exp(hi)), label=label(lo, hi))
        L.append(f'F1 {fam:12s} ({best}): error 40 s after the cut / E2 {np.exp(p):.2f} [{np.exp(lo):.2f}, {np.exp(hi):.2f}] -> E2 {res[fam]["label"]}; E2 smaller in {100 * boot(err[OURS] < err[best], veh)[0]:.0f} %')
    ins = {f: boot(np.nan_to_num(g.nees40.to_numpy(float), nan=np.inf) <= CHI2, veh) for f, g in w.items()}
    res['F2'] = ins[OURS][0] >= INSIDE_MIN
    L.append(f'F2 E2 inside its own 95 % ellipse: {100 * ins[OURS][0]:.0f} % [{100 * ins[OURS][1]:.0f}, {100 * ins[OURS][2]:.0f}], at least {100 * INSIDE_MIN:.0f} % needed -> {"MET" if res["F2"] else "NOT MET"}; others ' + ', '.join(f'{f} {100 * ins[f][0]:.0f}' for f in FLYERS[1:]))
    c = max(FAM['constant law'], key=lambda f: boot(np.nan_to_num(ls[f], nan=-1e3), veh)[0])
    x = np.clip(np.nan_to_num(ls[OURS], nan=-1e3), -1e3, None) - np.clip(np.nan_to_num(ls[c], nan=-1e3), -1e3, None)
    p, lo, hi = boot(x, veh)
    res['F3'] = label(lo, hi)
    L.append(f'F3 log score, learned law minus constant law ({c}): {p:.2f} [{lo:.2f}, {hi:.2f}] -> learning {res["F3"]}')
    for f in FLYERS:
        g = w[f]
        L.append(f'   {f:13s} median error 20 / 40 / 60 s {np.nanmedian(g.e20):5.1f} {np.nanmedian(g.e40):5.1f} {np.nanmedian(g.e60):5.1f} m | stop +-10 m: lost {100 * boot(g.lost20, veh)[0]:4.1f} %, mean safe time {boot(g.stop20 * (g.lost20 == 0), veh)[0]:5.1f} s'
                 f' | +-25 m: {100 * boot(g.lost50, veh)[0]:4.1f} %, {boot(g.stop50 * (g.lost50 == 0), veh)[0]:5.1f} s')
    worse = [k for k in PUBLISHED if res[k]['label'] == 'WORSE']
    if worse or not res['F2']:
        r = 'NOT CONFIRMED: ' + '; '.join(([f'E2 worse than {", ".join(worse)}'] if worse else []) + ([] if res['F2'] else ['its own bound is too small on real flights']))
    elif res['IAE']['label'] == res['VB']['label'] == 'BETTER':
        r = 'CONFIRMED: E2 drifts less than IAE and VB, not more than PX4, and its bound holds'
    else:
        r = 'PARTLY: the bound holds, but E2 is not shown to drift less than both IAE and VB'
    res['reading'] = r
    return res, L + ['READING (RF_criteria.md Section 6): ' + r]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--table', required=True)
    ap.add_argument('--half', choices=('dev', 'test'), required=True)
    a = ap.parse_args(argv)
    full = pd.read_csv(a.table, dtype={'vehicle': str, 'log_id': str})
    d, (out, n, nv) = compass(full)
    print(f'R8 compass: {out} of {n} outages out (spread before the cut above {MAG_SD:.0f} deg, or no sample), {nv} vehicles with them')
    ck, keep = checks(d, a.half)
    for n, ok, t in ck:
        print(f'{n} {"PASS" if ok else "FAIL"}: {t}')
    if not all(ok for _, ok, _ in ck):
        print('CHECK FAIL: no comparison printed')
        return 1
    print('\n'.join(evaluate(keep)[1]))
    ck, keep = checks(full, a.half)                   # the same without rule R8: always printed, never the reading
    r, _ = evaluate(keep)
    e = keep[keep.flyer == OURS]
    print(f'WITHOUT R8 (as written before 2026-12-27): {ck[3][2].split(" dropped")[0]} dropped -> {"complete" if all(ok for _, ok, _ in ck) else "the old rules would have given NO RESULT"}; error / E2 '
          + ', '.join(f'{f} {r[f]["ratio"]:.2f} [{r[f]["lo"]:.2f}, {r[f]["hi"]:.2f}]' for f in FAM) + f'; E2 inside its own ellipse {100 * boot(np.nan_to_num(e.nees40.to_numpy(float), nan=np.inf) <= CHI2, e.vehicle)[0]:.0f} %; {r["reading"]}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
