"""How long must E2 observe the wind before the GNSS loss? Evaluator of LEARN_criteria.md. Reads files only.

  python3 -I learn_eval.py --flights s7_flights.csv --features s7_features.csv --ref-flights s7v5d_flights.csv --ref-features s7v5d_features.csv \
      --segments ../../data/s7/s7_segments.csv --calib ../../analysis/staged/env/S7_calib_v5d.json

e2cm5_l060 / _l120 / _l300 = E2 v5 whose wind law comes from the last 60 / 120 / 300 s only; the reference e2cm5 (up to 900 s) and e0cm5_pool (no learning, best constant law) are the S7 flights behind the
frozen file. Judged at W 20 with E2's FROZEN scale. Exit code: 0 evaluated, 1 mechanics FAIL (no number printed).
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
import s78_eval as S  # noqa: E402

OURS, TWIN = 'e2cm5', 'e0cm5_pool'
WINS = {'e2cm5_l060': 60, 'e2cm5_l120': 120, 'e2cm5_l300': 300}      # [s] the order of the request
SHA = dict(calib='2aaf08f0668c7ebd88deac367ad706aaf4770ca4f6725999d6e81f24a349dbab',                 # S78_criteria.md Section 20 item 1
           flights='b632bf86d171085fd364c3643f728b5ac0b1d2301d9fb52fe3b3fa2e4e0500d4', features='dd9ece7dbe2defeb3b737bf7fc7699456c4e4333c61431d9eef24b9e0b771dd3')      # the S7 tables behind it
MAX_LOST = 30                                         # CHECK: 5 % of 600, the safety level of the project
DIFF_MIN = 0.9                                        # CHECK: share of flights whose law must differ from the reference's: the window acted
CLASSES = ('light', 'moderate', 'strong')


def mechanics(fl, ft, rfl, rft, seg, cal, sha):
    """-> list of (name, ok, text)."""
    out, d = [], C.numeric(fl)
    want = {(int(s), f) for s in seg.seed for f in WINS}
    have = list(zip(d.seed.astype(int), d.flyer))
    out.append(('C0', len(have) == len(want) and set(have) == want and bool((d.tag == 's7').all()), f'{len(have)} rows for {len(want)} expected flights, tag s7'))
    good = (d.exists == 1) & (d.readable == 1) & (d.log_finite == 1) & (d.cfg_sim_n == 0)
    out.append(('C1', bool(good.all()), f'complete, readable, finite log, no setup override: {int(good.sum())} of {len(d)}'))
    e = d[d.entered == 1]
    out.append(('C2', sorted(zip(ft.seed.astype(int), ft.flyer)) == sorted(zip(e.seed.astype(int), e.flyer)), f'export rows {len(ft)} for {len(e)} entered flights'))
    ok = (e.law_present == 1) & (e.n_law_app > 0) & (e.c3a_err <= 1e-6) & (e.cal_present == 1)
    out.append(('L', bool(ok.all()), f'a wind law was learned, applied and held at the entry, and the drag was calibrated: {int(ok.sum())} of {len(e)}'))
    r = C.numeric(rfl)
    r = r[(r.flyer == OURS) & (r.entered == 1)].set_index('seed')
    bad = []
    for f in WINS:
        g = e[e.flyer == f].set_index('seed')
        j = g.index.intersection(r.index)
        if len(j) == 0 or (g.t_loss[j] - r.t_loss[j]).abs().max() > 1e-6:
            bad.append(f'{f}: not the same missions as {OURS}')
            continue
        share = float(((g.law_sig[j] != r.law_sig[j]) | (g.law_T[j] != r.law_T[j]) | (g.law_q[j] != r.law_q[j])).mean())
        if share < DIFF_MIN:
            bad.append(f'{f}: law differs on {share:.0%} only')
    out.append(('W', not bad, 'same missions as the reference, and the shorter window changed the law' + (f' -> {bad}' if bad else '')))
    miss = [k for k in SHA if sha.get(k) != SHA[k]]
    for f in (OURS, TWIN):
        fd = S.FlyerData(rft, seg, f)
        for W in S.WV:
            q, z = S.calibrate_globals({f: fd}, cal['margin'], W)[f], cal['flyers'][f][f'W{W}']
            if q['idx'] != z['idx'] or q['lost_n'] != z['lost_n'] or abs(q['mean_S'] - z['mean_S']) > 1e-9 * z['mean_S']:
                miss.append(f'{f} W {W}')
    out.append(('R', not miss, 'the frozen file and the S7 tables behind it are the right ones' + (f' -> {miss}' if miss else '')))
    return out


def status(n_lost, lo_lost, lo, hi):
    """ENOUGH / NOT ENOUGH / UNDECIDED of one window (LEARN_criteria.md Section 4). lo_lost: lower end of the lost share, lo and hi: ends of e2cm5_lX / e0cm5_pool."""
    if n_lost <= MAX_LOST and lo > 1:
        return 'ENOUGH'
    if lo_lost > S.ALPHA or hi < 1:
        return 'NOT ENOUGH'
    return 'UNDECIDED'


def reading(st):
    """st: {seconds: status}; read from the longest window down, stopping at the first that is not ENOUGH."""
    if any(v == 'WEAK' for v in st.values()):
        return 'VOID: a build misses the final pass or flips on more than 5 % of the flights; its cause is looked for first'
    best = None
    for x in sorted(st, reverse=True):
        if st[x] != 'ENOUGH':
            break
        best = x
    no = [x for x in st if st[x] == 'NOT ENOUGH']
    a = f'observing the wind for {best} s is enough' if best else 'no window up to 300 s is shown to be enough: only the full window (up to 900 s) is supported'
    return a + (f'; {max(no)} s is not' if no else '; no window is shown to be too short')


def evaluate(fl, ft, rft, seg, cal):
    codes, cls, d = S.day_codes(seg), seg['class'].astype(str).to_numpy(), C.numeric(fl)
    fds = {**{f: S.FlyerData(rft, seg, f) for f in (OURS, TWIN)}, **{f: S.FlyerData(ft, seg, f) for f in WINS}}
    res, lines = dict(status={}, W={}), []
    for f in WINS:
        g = d[d.flyer == f]
        n = int(((g.entered != 1) | (g.tilt_max > S.TILT_MAX)).sum())
        lines.append(f'{f}: not in the final pass or flipped {n} of {len(g)}' + (' WEAK' if n > MAX_LOST else ''))
        if n > MAX_LOST:
            res['status'][WINS[f]] = 'WEAK'
    for W in S.WV:
        k0, kp = cal['flyers'][OURS][f'W{W}']['idx'], cal['flyers'][TWIN][f'W{W}']['idx']
        sp, _ = S.S_at(fds[TWIN], W, kp)
        s9, _ = S.S_at(fds[OURS], W, k0)
        lines.append(f'W {W} (+-{W // 2} m): E2 at its frozen scale {S.CF[k0]:.1f}, no learning ({TWIN}) at its own {S.CF[kp]:.1f}, mean {sp.mean():.1f} m')
        res['W'][W] = {}
        for f in list(WINS) + [OURS]:
            s, l = S.S_at(fds[f], W, k0)
            share, a, b = S.day_boot(l.astype(float), np.ones(len(l)), codes)
            pt, lo, hi = S.day_boot(s, sp, codes)
            r9 = S.day_boot(s, s9, codes)
            own = S.calibrate_globals({f: fds[f]}, cal['margin'], W)[f]
            res['W'][W][f] = dict(lost=int(l.sum()), lost_ci=(a, b), mean=float(s.mean()), over_none=(pt, lo, hi), over_full=r9, own_c=own['c'], own_mean=own['mean_S'], infeasible=own['infeasible'])
            t = ''
            if f in WINS:
                st = status(int(l.sum()), a, lo, hi)
                if W == S.W_MAIN:
                    res['status'].setdefault(WINS[f], st)
                t = f' -> {st}' + ('' if W == S.W_MAIN else ' (not judged)')
            part = ' / '.join(f'{s[cls == c].sum() / max(sp[cls == c].sum(), 1e-9):.2f}' for c in CLASSES)
            lines.append(f'  {f:11s} lost {int(l.sum()):3d} = {100 * share:4.1f} % [{100 * a:.1f}, {100 * b:.1f}], mean {s.mean():6.1f} m | / no learning {pt:.3f} [{lo:.3f}, {hi:.3f}], light / moderate / strong {part}'
                         f' | / full window {r9[0]:.3f} [{r9[1]:.3f}, {r9[2]:.3f}] | at its own scale {own["c"]:.1f}{" INFEASIBLE" if own["infeasible"] else ""}: {own["mean_S"]:.1f} m{t}')
    x = C.numeric(fl).query('entered == 1')
    for f in WINS:
        lines.append(f'{f}: median law sigma {x[x.flyer == f].law_sig.median():.2f} m/s, T {x[x.flyer == f].law_T.median():.1f} s, q {x[x.flyer == f].law_q.median():.3f}')
    res['reading'] = reading(res['status'])
    return res, lines + ['READING (LEARN_criteria.md Section 4, W 20): ' + res['reading']]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ('flights', 'features', 'ref-flights', 'ref-features', 'segments', 'calib'):
        ap.add_argument('--' + k, required=True)
    a = ap.parse_args(argv)
    sha = {k: hashlib.sha256(open(p, 'rb').read()).hexdigest() for k, p in (('calib', a.calib), ('flights', a.ref_flights), ('features', a.ref_features))}
    cal, seg = json.load(open(a.calib)), S.load_segments(a.segments)
    S.check_seeds(seg, S.S7_RANGE, 'S7')
    fl, ft, rfl, rft = pd.read_csv(a.flights), S.load_features([a.features]), pd.read_csv(a.ref_flights, low_memory=False), S.load_features([a.ref_features])
    mech = mechanics(fl, ft, rfl, rft, seg, cal, sha)
    for n, ok, t in mech:
        print(f'{n} {"PASS" if ok else "FAIL"}: {t}')
    if not all(ok for _, ok, _ in mech):
        print('MECHANICS FAIL: no number printed')
        return 1
    print('\n'.join(evaluate(fl, ft, rft, seg, cal)[1]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
