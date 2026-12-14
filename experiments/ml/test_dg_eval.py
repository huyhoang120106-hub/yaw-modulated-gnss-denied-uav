"""Planted-table test of dg_eval (analysis/staged/env/DG_dev_criteria.md): a clean planted table PASSES; every gate and every mechanism check is
violated alone (and at its boundary) and must turn exactly the named result. Planted tables only: no flight, no real number. Run: python -I experiments/ml/test_dg_eval.py

Planted model (the tests' own, written by hand, not taken from the evaluator): flyer f on segment i has a required scale c*_i = CF[k_i] (lost at every
grid c below it) and flies D_fi / c before its stop, so S(c) = D_fi / c for c >= c*_i and 0 otherwise.
"""
import contextlib
import io
import os
import re
import sys
import time

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import dg_eval as D  # noqa: E402

SEG_FILE = os.path.join(ROOT, 'analysis', 'staged', 'env', 'DG_dev_segments.csv')
CFV = np.round(np.arange(1, 41) * 0.1, 1)          # TEST ONLY: the 40-scale grid, written out by hand
SEG = pd.read_csv(SEG_FILE)
SEEDS = [int(s) for s in SEG.seed]
HALF = dict(zip(SEG.seed, SEG.half))                # the committed split
REPS = 300                                          # TEST ONLY: bootstrap replicates (the gate uses 2000)


def planted(mult=None, kidx=None, noise=0.08):
    """-> (flights table, features table). mult: {flyer: D multiplier}; kidx: {flyer: {seed: grid index of c*}} overrides (default 9 + i % 3)."""
    mult = {f: 1.0 for f in D.FLYERS} | (mult or {})
    kidx = kidx or {}
    rng = np.random.default_rng(7)
    fl, ft = [], []
    for i, sd in enumerate(SEEDS):
        base = 100.0 + 5 * (i % 7)
        for f in D.FLYERS:
            nz = 1 + noise * rng.standard_normal()
            k = kidx.get(f, {}).get(sd, 9 + i % 3)
            r = dict(tag='dg', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, wall=130.0,
                     t_loss=100, t_det=102, t_regain=140, t_f8=170, t_runup=400, t_entry=450, n_loops=4, e_first=1.0,
                     law_present=1 if f in (D.OURS, D.ABL) else 0, law_sig=1.5, law_T=20, law_q=0.05 if f in (D.OURS, D.ABL) else np.nan,
                     n_law_app=3 if f == D.OURS else 0, c3a_err=0.0, c3_move=0.5 if f == D.OURS else 0.0, vel_fused=1 if f in D.V2 else 0,
                     v_first=0.1)
            if f not in (D.OURS, D.ABL):
                r.update(law_sig=np.nan, law_T=np.nan, law_q=np.nan)
            fl.append(r)
            row = dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0, L50=200.0, cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1)
            for w in (20, 50):
                for j, c in enumerate(CFV):
                    row[f'ds{w}_{j + 1}'] = base * mult[f] * nz / c
                    row[f'dg{w}_{j + 1}'] = 1.0 if j < k else 0.0
            ft.append(row)
    return pd.DataFrame(fl), pd.DataFrame(ft)


def drop_entered(fl, ft, flyer, seed, cls='not_regained'):
    """Make (flyer, seed) a clean non-entry: the flights row says so and the export row is gone."""
    fl = fl.copy()
    k = (fl.flyer == flyer) & (fl.seed == seed)
    fl.loc[k, ['entered', 'nonentry_class']] = [0, cls]
    fl.loc[k, ['t_regain', 't_f8', 't_runup', 't_entry']] = np.nan
    return fl, ft[~((ft.flyer == flyer) & (ft.seed == seed))]


def setrow(fl, flyer, seed, **kw):
    fl = fl.copy()
    k = (fl.flyer == flyer) & (fl.seed == seed)
    assert k.sum() == 1
    for a, b in kw.items():
        fl.loc[k, a] = b
    return fl


def run(fl, ft, seg=SEG, green=True, reps=REPS):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        v, info = D.evaluate(fl, ft, seg, tests_green=green, reps=reps)
    return v, info, buf.getvalue()


def of_half(h, n=None):
    s = [sd for sd in SEEDS if HALF[sd] == h]
    return s if n is None else s[:n]


def main():
    t0 = time.time()
    # ---------------- the split and the seeds ----------------
    assert tuple(SEEDS) == D.S6_SEEDS, 'the committed segments file is not the S6 list in order'
    m_seeds = open(os.path.join(ROOT, 'experiments', 'p2', 's6_seeds.m')).read().split('s = [')[1].split('end')[0].replace('...', ' ')
    assert tuple(int(x) for x in re.findall(r'\b9\d{4}\b', m_seeds)) == D.S6_SEEDS, 'S6_SEEDS differs from experiments/p2/s6_seeds.m'
    assert (SEG.half == np.where(D.half_mask(SEG), 'A', 'B')).all()
    assert (SEG.half == 'A').sum() == 30 and (SEG.half == 'B').sum() == 30
    keys = SEG.source.astype(str) + '|' + SEG.day.astype(str)
    assert keys[SEG.half == 'A'].nunique() == 26 and keys[SEG.half == 'B'].nunique() == 25 and keys.nunique() == 51
    assert not (set(keys[SEG.half == 'A']) & set(keys[SEG.half == 'B'])), 'a day sits in both halves'
    assert all(SEG[SEG.half == h]['class'].value_counts().eq(10).all() for h in 'AB')
    # a pinned hash: the rule is the SHA-256 of '<source>|<day>|dg-half' read as an integer, even = A
    import hashlib
    assert D.in_half_a('asit', 20191016) == (int(hashlib.sha256(b'asit|20191016|dg-half').hexdigest(), 16) % 2 == 0)
    for bad in (SEG.assign(seed=[93500] + SEEDS[1:]), SEG.assign(seed=[94001] + SEEDS[1:]), SEG.iloc[:59], SEG.assign(seed=SEEDS[:-1] + [92800])):
        try:
            D.check_segments(bad.copy())
            raise AssertionError('a wrong segment set was accepted')
        except ValueError:
            pass
    try:
        D.check_segments(SEG.assign(half=['A'] * 60))
        raise AssertionError('a wrong half column was accepted')
    except ValueError:
        pass

    # ---------------- the selection rule ----------------
    fl0, ft0 = planted()
    fds = D.make_fds(ft0, SEG)
    fd = fds['e0p_def']
    ia = np.flatnonzero(D.half_mask(SEG))
    ib = np.flatnonzero(~D.half_mask(SEG))
    k, inf = D.select_idx(fd, ia)
    assert not inf
    # the planted S falls with c above c*: the best feasible c is the smallest one with <= floor(0.05 * 30) = 1 lost
    cnt = fd.lost[20][ia].sum(axis=0)
    assert k == int(np.flatnonzero(cnt <= 1)[0]), (k, cnt)
    # a non-monotone S: the LARGEST mean safe distance wins, not the smallest feasible c (hand-made 2-segment-free check on one row set)
    class FD:                     # TEST ONLY stand-in with the two fields select_idx reads
        pass
    f2 = FD()
    f2.lost = {20: np.zeros((20, 40), bool)}
    f2.S = {20: np.zeros((20, 40))}
    f2.S[20][:, 7] = 5.0
    f2.S[20][:, 12] = 9.0
    f2.S[20][:, 20] = 9.0                       # tie with column 12: the smaller c wins
    assert D.select_idx(f2, np.arange(20)) == (12, False)
    f2.lost[20][:2, 12] = True                  # 2 of 20 lost at column 12 (allowed floor(0.05 * 20) = 1): column 12 infeasible -> column 20
    assert D.select_idx(f2, np.arange(20)) == (20, False)
    f2.lost[20][:2, :] = True                   # lost everywhere: infeasible, flagged; the fewest lost (equal), then the largest mean S (column 12 ties column 20)
    assert D.select_idx(f2, np.arange(20)) == (12, True)
    f2.lost[20][:3, 7] = True                   # 3 lost at column 7, 2 elsewhere: the fewest-lost rule never picks column 7 although... S there is the smallest anyway
    f2.lost[20][:4, 12] = True
    f2.lost[20][:2, 20] = True
    assert D.select_idx(f2, np.arange(20)) == (20, True)          # column 12 has 4 lost, column 20 has 2 (the minimum) and the larger S among the minimum ones
    f2.lost[20][:] = False
    f2.lost[20][:1, 12] = True                  # exactly 1 of 20 lost = 5 %: still feasible (<= 5 %)
    assert D.select_idx(f2, np.arange(20)) == (12, False)
    # the c chosen on A does not depend on the judged half B (no leakage)
    ft_b = ft0.copy()
    mb = ft_b.seed.isin(of_half('B')) & (ft_b.flyer == 'e2cm2')
    for j in range(1, 41):
        ft_b.loc[mb, f'ds20_{j}'] = 1e6
        ft_b.loc[mb, f'dg20_{j}'] = 1.0 if j < 30 else 0.0
    cfa = D.crossfit(fds, ia, ib)
    cfb = D.crossfit(D.make_fds(ft_b, SEG), ia, ib)
    assert cfa['e2cm2']['cA'] == cfb['e2cm2']['cA'], 'the c chosen on A read half B'

    # ---------------- clean: PASS, and the verdict needs the isolation tests ----------------
    fl, ft = planted(mult={D.OURS: 1.5, 'e0cm2': 1.2})
    v, info, txt = run(fl, ft)
    assert v == 'PASS', txt
    g = info['gate']
    assert g['G1'] and g['G2'] and g['G3'] and g['cmp']['e0p_def']['lo'] > 1.3 and g['lost_halves'] == (0.0, 0.0), g['cmp']
    v2, _, _ = run(fl, ft)
    assert v2 == 'PASS' and _ is not None
    assert run(fl, ft)[2] == txt, 'the report is not reproducible'
    assert run(fl, ft, green=False)[0] == 'INCOMPLETE'
    assert 'v at loss 0.100' in txt and 'chưa có số' not in txt
    flv = fl.drop(columns=['v_first'])
    assert 'chưa có số (no v_first column)' in run(flv, ft)[2] and run(flv, ft)[0] == 'PASS'      # v_first is optional, never a gate

    # ---------------- the gates, one at a time ----------------
    cases = {}
    fl, ft = planted()                                                       # G1, G3: E2 only equal to both PX4 flyers (R = 1: not > 1.00)
    cases['no gain (R = 1)'] = ((fl, ft), 'FAIL', dict(G1=False, G2=True, G3=False))
    fl, ft = planted(mult={D.OURS: 1.5, 'e0p': 1.7})
    cases['beats PX4 drag-off, loses to drag-on'] = ((fl, ft), 'FAIL', dict(G1=True, G2=True, G3=False))
    fl, ft = planted(mult={D.OURS: 1.5, 'e0p_def': 1.7})
    cases['beats drag-on, loses to drag-off'] = ((fl, ft), 'FAIL', dict(G1=False, G2=True, G3=True))
    fl, ft = planted(mult={D.OURS: 1.04}, noise=0.25)                        # a small gain inside the noise: the lower bound cannot clear 1
    cases['small gain, large noise'] = ((fl, ft), 'FAIL', dict(G1=False, G3=False))
    # G2 is pooled over the 60 judged segments (director 2026-12-14, before any DG flight): <= floor(0.05 * 60) = 3 lost.
    # A tolerates 1 lost (its own c*), B has TWO required scales above the c chosen on A -> 1 + 2 = 3 of 60: exactly allowed
    a_hi, b_hi = of_half('A')[0], of_half('B')[:3]
    kk = {D.OURS: {a_hi: 16, b_hi[0]: 14, b_hi[1]: 14}}
    fl, ft = planted(mult={D.OURS: 1.5}, kidx=kk)
    cases['3 of 60 lost pooled (boundary)'] = ((fl, ft), 'PASS', dict(G1=True, G2=True, G3=True))
    # one more required scale above the chosen c in B -> 4 of 60 = 6.7 %: G2 fails
    kk4 = {D.OURS: {a_hi: 16, b_hi[0]: 14, b_hi[1]: 14, b_hi[2]: 14}}
    fl, ft = planted(mult={D.OURS: 1.5}, kidx=kk4)
    cases['4 of 60 lost pooled'] = ((fl, ft), 'FAIL', dict(G2=False))
    # the boundary: ONE of 30 lost on a judged half is exactly allowed (3.3 % <= 5 %)
    kk1 = {D.OURS: {a_hi: 16, b_hi[0]: 14}}
    fl, ft = planted(mult={D.OURS: 1.5}, kidx=kk1)
    cases['1 of 30 lost on each judged half'] = ((fl, ft), 'PASS', dict(G1=True, G2=True, G3=True))
    # a clean non-entry of E2 is lost at every c: two in each half make 4 of 60 lost pooled
    fl, ft = planted(mult={D.OURS: 1.5})
    for sd in of_half('A')[:2] + of_half('B')[:2]:
        fl, ft = drop_entered(fl, ft, D.OURS, sd)
    cases['4 non-entries of e2cm2 (2 per half)'] = ((fl, ft), 'FAIL', dict(G2=False))
    # one non-entry of E2 in half B: 1 of 30 lost, allowed; the other flyers are untouched
    fl, ft = planted(mult={D.OURS: 1.5})
    fl, ft = drop_entered(fl, ft, D.OURS, of_half('B')[0])
    cases['1 non-entry of e2cm2'] = ((fl, ft), 'PASS', dict(G1=True, G2=True, G3=True))
    for name, ((fl_, ft_), want_v, want) in cases.items():
        v, info, txt = run(fl_, ft_)
        g = info['gate']
        for gid, st in want.items():
            assert g[gid] == st, f'{name}: {gid} is {g[gid]}, want {st}\n{txt}'
        assert v == want_v, f'{name}: verdict {v}, want {want_v}\n{txt}'
    # a competitor that loses flights is paid in zeros (S = 0): its ratio rises, never a drop of the row
    fl, ft = planted(mult={D.OURS: 1.0})
    for sd in of_half('A')[:3]:
        fl, ft = drop_entered(fl, ft, 'e0p_def', sd)
    v, info, txt = run(fl, ft)
    assert info['gate']['cmp']['e0p_def']['R'] > 1.0 and 'INFEASIBLE' in txt, txt

    # ---------------- the mechanism checks: each one voids the gate ----------------
    fl, ft = planted(mult={D.OURS: 1.5})
    sd = SEEDS[5]
    void = {
        'M0 a row missing': (fl.iloc[1:], ft),
        'M0 wrong tag': (fl.assign(tag='s6'), ft),
        'M1 no file': (setrow(fl, 'iaer2', sd, exists=0, readable=0), ft),
        'M1 non-finite log': (setrow(fl, 'vb2', sd, log_finite=0), ft),
        'M1 unknown non-entry class': (*drop_entered(fl, ft, 'vb2', sd, cls='unknown'),),
        'M2 export row missing for an entered flight': (fl, ft[~((ft.flyer == 'e0p') & (ft.seed == sd))]),
        'M2 export row for a non-entered flight': (setrow(fl, 'e0p', sd, entered=0, nonentry_class='not_regained'), ft),
        'M2 NaN in the export': (fl, ft.assign(ds20_7=np.where((ft.flyer == 'vbt2') & (ft.seed == sd), np.nan, ft.ds20_7))),
        'M3 a simulated sensor override': (setrow(fl, 'e0p_def', sd, cfg_sim_n=1), ft),
        'M3 mode not flyer': (setrow(fl, D.OURS, sd, mode='truth'), ft),
        'M4a e2cm2 law never applied on one flight': (setrow(fl, D.OURS, sd, n_law_app=0), ft),
        'M4a e2cm2 law not moved': (setrow(fl, D.OURS, sd, c3_move=0.0), ft),
        'M4a e2cm2 law missing on an entered flight': (setrow(fl, D.OURS, sd, law_sig=np.nan, n_law_app=np.nan), ft),
        'M4b e0cm2 applies the law': (setrow(fl, 'e0cm2', sd, c3_move=0.5), ft),
        'M4b a competitor carries a law': (setrow(fl, 'iaer1002', sd, law_present=1), ft),
        'M5 vb2 without GNSS velocity': (setrow(fl, 'vb2', sd, vel_fused=0), ft),
        'M5 e2cm2 without GNSS velocity': (setrow(fl, D.OURS, sd, vel_fused=0), ft),
        'M5 PX4 given the v2 base': (setrow(fl, 'e0p', sd, vel_fused=1), ft),
        'M6 event order': (setrow(fl, 'iaert2', sd, t_regain=90), ft),
        'M6 loops': (setrow(fl, 'iaert2', sd, n_loops=3), ft),
        'M6 error at the first loss': (fl.assign(e_first=5.0), ft),
        'M6 vertical runaway': (fl, ft.assign(alt_err=np.where((ft.flyer == 'e0p') & (ft.seed == sd), 20.0, 1.0))),
        'M6 wall': (setrow(fl, 'e0p', sd, wall=4000.0), ft),
    }
    for name, (fl_, ft_) in void.items():
        v, _, txt = run(fl_, ft_)
        assert v == 'VOID', f'{name}: verdict {v}\n{txt}'
        assert 'ratio is read' in txt and 'G1' not in txt, f'{name}: a void gate printed a ratio'
    # the non-entry of e2cm2 fails M4a only because its law fields are absent: with them logged, a clean non-entry is allowed (and counts as lost)
    fl, ft = planted(mult={D.OURS: 1.5})
    fl, ft = drop_entered(fl, ft, D.OURS, of_half('B')[0])
    assert run(fl, ft)[0] == 'PASS'
    # as logged (p3n_advance.m:104): a clean non-entry of e2cm2 carries NO law fields; M4a is judged on entered flights (amended before any flight)
    k = (fl.flyer == D.OURS) & (fl.seed == of_half('B')[0])
    fl.loc[k, ['law_present', 'n_law_app']] = [0, np.nan]
    fl.loc[k, ['law_sig', 'law_T', 'law_q', 'c3a_err', 'c3_move']] = np.nan
    assert run(fl, ft)[0] == 'PASS', 'a non-entry without law fields must not void the gate'
    # but an ENTERED e2cm2 flight without the law still voids it
    sd2 = of_half('A')[0]
    fl2 = setrow(fl, D.OURS, sd2, law_present=0)
    assert run(fl2, ft)[0] == 'VOID'
    # a dg that rises with c is a STOP, not a number
    fl, ft = planted(mult={D.OURS: 1.5})
    ft2 = ft.copy()
    k = (ft2.flyer == 'e0p') & (ft2.seed == sd)
    ft2.loc[k, 'dg20_30'] = 1.0
    assert run(fl, ft2)[0] == 'VOID'
    # a missing required column is INCOMPLETE, never PASS
    assert run(fl.drop(columns=['vel_fused']), ft)[0] == 'INCOMPLETE'
    # the 36-column grid of the old export is refused
    old = ft.drop(columns=[f'{p}{w}_{j}' for p in ('ds', 'dg') for w in (20, 50) for j in range(37, 41)])
    assert run(fl, old)[0] == 'VOID'

    # ---------------- the bootstrap includes the choice of c, and the gate rule reads the 5th percentile ----------------
    fl, ft = planted(mult={D.OURS: 1.5})
    fdsx = D.make_fds(ft, SEG)
    g = D.gate(fdsx, SEG, reps=200)
    a = D.bootstrap(fdsx, g['codes'], D.half_mask(SEG), [(D.OURS, 'e0p_def')], reps=100)
    b = D.bootstrap(fdsx, g['codes'], D.half_mask(SEG), [(D.OURS, 'e0p_def')], reps=100)
    assert np.array_equal(a[(D.OURS, 'e0p_def')], b[(D.OURS, 'e0p_def')], equal_nan=True), 'the bootstrap is not reproducible'
    assert D.interval(np.arange(1.0, 101.0))[0] == np.percentile(np.arange(1.0, 101.0), 5.0)
    assert D.interval(np.array([np.nan, 1.0, 2.0, 3.0]))[2] == 1
    # every segment is judged exactly once, on the c chosen on the other half
    sa, la = D.per_segment(g['cf'], D.OURS, 60, g['ia'], g['ib'])
    assert np.isfinite(sa).all() and len(sa) == 60 and abs(sa.sum() - D.pooled(g['cf'], D.OURS)) < 1e-9
    assert set(g['ia']) | set(g['ib']) == set(range(60)) and not (set(g['ia']) & set(g['ib']))
    print(f'test_dg_eval: all planted cases behave as written ({time.time() - t0:.0f} s)')


if __name__ == '__main__':
    main()
