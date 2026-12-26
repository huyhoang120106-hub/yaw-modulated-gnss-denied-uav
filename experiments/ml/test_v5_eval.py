"""Planted-table test of v5_eval (analysis/staged/env/V5_criteria.md): a clean planted table PASSES; every gate and every mechanism check is violated alone (and at its
boundary) and must turn exactly the named result; the segment list is re-derived from the data files; no label and no held-out fold is read by the scale of its own fold.
Planted tables only: no flight, no real number. Run: python -I experiments/ml/test_v5_eval.py

Planted model (the tests' own, written by hand): segment i has a base distance D_i; a flyer flies D_i x mult / c before its stop, so S(c) = D_i x mult / c for c >= c*_i
(grid index k_i, c* = CF[k_i]) and the flight is lost at every grid c below it. Every flyer needs c* = 1.0 (index 9) unless the test says otherwise.
"""
import contextlib
import hashlib
import io
import math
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
import dg2_eval as E2  # noqa: E402
import v5_eval as E  # noqa: E402
import v5_segments as GS  # noqa: E402

SEG_FILE = os.path.join(ROOT, 'analysis', 'staged', 'env', 'V5_dev_segments.csv')
CFV = np.round(np.arange(1, 41) * 0.1, 1)          # TEST ONLY: the 40-scale grid, written out by hand
SEG = pd.read_csv(SEG_FILE)
SEEDS = [int(s) for s in SEG.seed]
FOLD = dict(zip(SEG.seed, SEG.fold))
REPS = 60                                          # TEST ONLY: bootstrap replicates (the gate uses 2000)
K0 = 9                                             # TEST ONLY: grid index of every flyer's c* (1.0)
GOOD = {E.OURS: 1.5, E.BASE3: 1.51, E.ABL: 1.0}    # TEST ONLY: distance multipliers of a clean win over the references (both W); e2cm3 differs by 0.7 % so that the two curves are not identical (M8)


def planted(mult20=None, mult50=None, kidx=None, kidx50=None, noise=0.08):
    """-> (flights table, features table). mult20 / mult50: {flyer: D multiplier at W 20 / 50}; kidx / kidx50: {flyer: {seed: grid index of c*}} overrides at W 20 / at W 50 (the same index for the two W is not assumed)."""
    m20 = {f: 1.0 for f in E.FLYERS} | GOOD | (mult20 or {})
    m50 = {f: 1.0 for f in E.FLYERS} | GOOD | (mult50 or {})
    kidx = kidx or {}
    kidx50 = kidx50 or {}
    rng = np.random.default_rng(7)
    fl, ft = [], []
    for i, sd in enumerate(SEEDS):
        base = 100.0 + 5 * (i % 7)
        for f in E.FLYERS:
            nz = 1 + noise * rng.standard_normal()
            k20 = kidx.get(f, {}).get(sd, K0)
            k50 = kidx50.get(f, {}).get(sd, K0)
            law_on = f in E.V3FLY
            v3 = f in E.V3FLY
            sig, T, q = 1.0 + 0.1 * math.sin(sd), 20.0 + math.cos(sd), 0.02 + 0.001 * math.sin(sd)
            row = dict(tag='v5', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, wall=130.0,
                       t_loss=100, t_det=102, t_regain=140, t_f8=170, t_runup=400, t_entry=450, n_loops=4, e_first=1.0,
                       law_present=1 if law_on else 0, law_sig=sig if law_on else np.nan, law_T=T if law_on else np.nan, law_q=q if law_on else np.nan,
                       n_law_app=3 if f in E.LAW_APPLIED else 0, c3a_err=0.0, c3_move=0.5 if f in E.LAW_APPLIED else 0.0, vel_fused=1 if f in E.V2BASE else 0,
                       v_first=0.1, v3_flag=1 if v3 else 0, v3_Tw=4.0 if v3 else np.nan, strap_flag=1 if f in E.STRAP else 0, tilt_max=0.8)
            fl.append(row)
            x = dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0 * nz, L50=200.0, cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1, r95_0=5.0,
                     law_sig=sig if law_on else np.nan, law_T=T if law_on else np.nan, law_q=q if law_on else np.nan, wh_n=3.0, wh_e=1.0)
            for w, mm, k in ((20, m20, k20), (50, m50, k50)):
                for j, c in enumerate(CFV):
                    x[f'ds{w}_{j + 1}'] = base * mm[f] * nz / c
                    x[f'dg{w}_{j + 1}'] = 1.0 if j < k else 0.0
            ft.append(x)
    return pd.DataFrame(fl), pd.DataFrame(ft)


def drop_entered(fl, ft, flyer, seed, cls='not_regained'):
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
        v, info = E.evaluate(fl, ft, seg, tests_green=green, reps=reps)
    return v, info, buf.getvalue()


def of_fold(k):
    return [sd for sd in SEEDS if FOLD[sd] == k]


def main():
    t0 = time.time()
    # ---------------- the segments: every clean bank segment, re-derived from the data files ----------------
    m_seeds = open(os.path.join(ROOT, 'experiments', 'p2', 'v5_seeds.m')).read().split('s = [')[1].split('end')[0].replace('...', ' ')
    assert sorted(int(x) for x in re.findall(r'\b9\d{4}\b', m_seeds)) == sorted(SEEDS) == sorted(E.V5_SEEDS), 'v5_seeds.m, the csv and V5_SEEDS disagree'
    assert len(SEEDS) == 139 and len(set(SEEDS)) == 139 and E.N_SEG == 139 and E.N_EXPECTED == 695
    assert SEG['class'].value_counts().to_dict() == {'moderate': 50, 'light': 48, 'strong': 41}
    assert not any(lo <= s <= hi for s in SEEDS for lo, hi in E.FORBIDDEN_SEEDS) and all(92651 <= s <= 92800 for s in SEEDS) and not any(92801 <= s <= 92850 for s in SEEDS)
    qc = pd.read_csv(os.path.join(ROOT, 'data', 's3_qc.csv')).set_index('seed')
    assert (qc.loc[SEEDS, 'qc_ok'] == 1).all(), 'a QC-rejected segment is in the set'
    bank = pd.read_csv(os.path.join(ROOT, 'data', 's3_segments.csv')).set_index('seed')
    assert (bank.loc[SEEDS, 'class'].to_numpy() == SEG['class'].to_numpy()).all() and (bank.loc[SEEDS, 'day'].to_numpy() == SEG['day'].to_numpy()).all()
    rebuilt, cnt, salt, tried = GS.build(ROOT)          # QC, rule H and the fold rule re-derived from the data files
    assert salt == 'v5-fold' == E.FOLD_SALT == GS.SALT_BASE and len(tried) == 1 and tried[0][1] == [65, 74], (salt, tried)
    assert rebuilt.astype(str).equals(SEG.astype(str)), 'the committed segments file differs from the rebuild'
    assert cnt == dict(bank=150, qc_rejected=7, h_rejected_of_qc_ok=4, eligible=139), cnt
    assert GS.fold_bounds(139) == (56, 83) and GS.K_FOLDS == E.K_FOLDS == 2
    assert SEG.prior3d.value_counts().to_dict() == {'dg2': 64, 's6dg': 60, 'rn_pre': 15} and 'none' not in set(SEG.prior3d), 'every segment was flown in 3D before'
    assert set(SEG.seed[SEG.smoke == 1]) == {92663, 92713} == set(GS.SMOKE) and not ({92765} & set(SEEDS)), 'smoke seeds of E2v5_design.md Section 10'
    assert set(E2.DG2_SEEDS) | set(D.S6_SEEDS) | set(GS.RN_PRE) == set(SEEDS), 'the three earlier 3D sets are exactly the V5 set'
    assert (SEG.fold == E.fold_ids(SEG)).all() and SEG.fold.value_counts().sort_index().tolist() == [65, 74]
    keys = SEG.source.astype(str) + '|' + SEG.day.astype(str)
    assert keys.nunique() == 84 and not (set(keys[SEG.fold == 0]) & set(keys[SEG.fold == 1])), 'a day sits in two folds'
    assert E.fold_of('asit', 20191016) == int(hashlib.sha256(b'asit|20191016|v5-fold').hexdigest(), 16) % 2
    for bad in (SEG.assign(seed=[93500] + SEEDS[1:]), SEG.assign(seed=[94001] + SEEDS[1:]), SEG.iloc[:138], SEG.assign(seed=SEEDS[:-1] + [92696]),
                SEG.assign(seed=SEEDS[:-1] + [92765]), SEG.assign(seed=SEEDS[:-1] + [92801])):
        try:
            E.check_segments(bad.copy())
            raise AssertionError('a wrong segment set was accepted')
        except ValueError:
            pass
    try:
        E.check_segments(SEG.assign(fold=1 - SEG.fold))
        raise AssertionError('a wrong fold column was accepted')
    except ValueError:
        pass

    # ---------------- the G3 limits ----------------
    assert E.g3_limit(139, 'floor') == 6 and E.g3_limit(139, 'binom') == 11 and E.G3_RULE == 'binom' and E.g3_limit(139) == 11
    assert E.g3_limit(64, 'floor') == 3, 'the DG2 value'
    assert abs(E2.binom.sf(11, 139, 0.05) - 0.0466) < 5e-4 and E2.binom.sf(10, 139, 0.05) >= 0.05    # hand-checked tails: P(X >= 12) = 0.0466, P(X >= 11) = 0.0896
    try:
        E.g3_limit(139, 'nope')
        raise AssertionError('an unknown G3 rule was accepted')
    except ValueError:
        pass

    # ---------------- clean: PASS, reproducible, label not read, no held-out leakage ----------------
    fl, ft = planted()
    v, info, txt = run(fl, ft)
    g = info['gate']
    assert v == 'PASS', txt
    assert g['G1'] and g['G2'] and g['G3'] and g['G2a'] and g['G2b'] and g['lost_pooled'] == (0, 139) and g['G3_limit'] == 11, g['cmp']
    c1 = g['cmp'][(20, (E.OURS, E.REF))]
    assert c1['R'] > 1.4 and c1['lo'] > 1.0, c1
    c2 = g['cmp'][(50, (E.OURS, E.BASE3))]
    assert abs(c2['R'] - 1.0) < 0.05, c2      # the same multiplier, independent 8 % flight noise
    assert run(fl, ft)[2] == txt, 'the report is not reproducible'
    assert run(fl, ft, green=False)[0] == 'INCOMPLETE'
    assert 'v at first loss 0.100' in txt and 'chưa có số' in txt and 'ALL 139 segments were flown in 3D before' in txt
    flv = fl.drop(columns=['v_first'])
    assert 'chưa có số (no v_first column)' in run(flv, ft)[2] and run(flv, ft)[0] == 'PASS'
    seg_sh = SEG.assign(**{'class': SEG['class'].sample(frac=1.0, random_state=1).to_numpy()})
    v_sh, info_sh, _ = run(fl, ft, seg=seg_sh)
    assert v_sh == 'PASS' and abs(info_sh['gate']['cmp'][(20, (E.OURS, E.REF))]['R'] - c1['R']) < 1e-12, 'the class label changed the ratio'
    # the scale judged on fold 0 does not read fold 0: wreck the e2cm5 rows of fold 0 and the c used on fold 0 stays the one chosen on fold 1
    fds = E.make_fds(ft, SEG)
    folds = E.fold_ids(SEG)
    rows = [np.flatnonzero(folds == k) for k in range(2)]
    cfa = E.cross(fds, rows, 20)
    ft_b = ft.copy()
    mb_ = ft_b.seed.isin(of_fold(0)) & (ft_b.flyer == E.OURS)
    for j in range(1, 41):
        ft_b.loc[mb_, f'ds20_{j}'] = 1e6
        ft_b.loc[mb_, f'dg20_{j}'] = 1.0 if j < 30 else 0.0
    cfb = E.cross(E.make_fds(ft_b, SEG), rows, 20)
    assert cfa[E.OURS]['c'][0] == cfb[E.OURS]['c'][0], 'the scale judged on fold 0 read fold 0'
    assert cfa[E.OURS]['c'][1] != cfb[E.OURS]['c'][1], 'planted: the scale judged on fold 1 should move when fold 0 changes'
    # every segment is judged exactly once, by the scale of the other fold
    sa, la = E2.per_segment(cfa, E.OURS, 139)
    assert np.isfinite(sa).all() and sorted(cfa[E.OURS]['rows']) == list(range(139)) and abs(sa.sum() - E2.pooled(cfa, E.OURS)) < 1e-9

    # ---------------- the gates, one at a time ----------------
    cases = {}
    cases['no gain at W 20 (R = 1)'] = (planted(noise=0.0, mult20={E.OURS: 1.0}), 'FAIL', dict(G1=False, G2=True, G3=True))
    cases['gain at W 20 inside the noise'] = (planted(noise=0.5, mult20={E.OURS: 1.03}), 'FAIL', dict(G1=False))
    cases['no gain at W 50'] = (planted(noise=0.0, mult50={E.OURS: 1.0, E.BASE3: 1.0}), 'FAIL', dict(G1=True, G2=False, G2a=False, G2b=True))
    cases['wins at W 50 but loses the far lead to e2cm3 (0.9375 < 0.95)'] = (planted(noise=0.0, mult50={E.OURS: 1.5, E.BASE3: 1.6}), 'FAIL', dict(G2=False, G2a=True, G2b=False))
    cases['far ratio exactly 0.95 passes'] = (planted(noise=0.0, mult50={E.OURS: 1.9, E.BASE3: 2.0}), 'PASS', dict(G2=True, G2b=True))
    cases['far ratio just below 0.95'] = (planted(noise=0.0, mult50={E.OURS: 1.89, E.BASE3: 2.0}), 'FAIL', dict(G2=False, G2b=False))
    cases['beats PX4 drag-off, e0p stronger (not gated)'] = (planted(mult20={E.REF2: 1.7}), 'PASS', dict(G1=True))
    f1 = of_fold(1)                                                           # the raised segments sit in ONE fold: fold 1 judged by the scale of fold 0
    hi = lambda seeds: {E.OURS: {sd: 10 for sd in seeds}}                      # c* 1.1 > 1.0: lost at the scale chosen on the other fold (the scale judged on fold 0 rises to 1.1, the ratio stays above 1)
    cases['11 of 139 lost pooled (boundary, binom rule D1)'] = (planted(kidx=hi(f1[:11])), 'PASS', dict(G3=True))
    cases['12 of 139 lost pooled'] = (planted(kidx=hi(f1[:12])), 'FAIL', dict(G3=False, G1=True, G2=True))
    for name, ((fl_, ft_), want_v, want) in cases.items():
        v, info, txt = run(fl_, ft_)
        g = info['gate']
        for gid, st in want.items():
            assert g[gid] == st, f'{name}: {gid} is {g[gid]}, want {st}\n{txt}'
        assert v == want_v, f'{name}: verdict {v}, want {want_v}\n{txt}'
    # non-entries of e2cm5 are lost at every c: 6 are allowed by G3 and by M9, 7 void the gate (M9: the new base cannot fly the mission)
    fl, ft = planted(mult50={E.OURS: 1.7})                                   # more far distance, so that six missing segments do not push G2b under 0.95
    for sd in of_fold(1)[:6]:
        fl, ft = drop_entered(fl, ft, E.OURS, sd)
    v, info, txt = run(fl, ft)
    assert v == 'PASS' and info['gate']['lost_pooled'] == (6, 139), txt
    fl7, ft7 = drop_entered(fl, ft, E.OURS, of_fold(1)[6])
    v, _, txt = run(fl7, ft7)
    assert v == 'VOID' and 'M9' in txt and 'ratio is read' in txt and 'G1' not in txt, txt
    # a clean non-entry of the reference or of e2cm3 is lost at every c and does not void
    fl, ft = planted()
    for sd in of_fold(0)[:3]:
        fl, ft = drop_entered(fl, ft, E.REF, sd)
        fl, ft = drop_entered(fl, ft, E.BASE3, sd)
    v, info, txt = run(fl, ft)
    assert v == 'PASS', txt
    r_clean = c1['R']
    assert info['gate']['cmp'][(20, (E.OURS, E.REF))]['R'] > r_clean, 'a reference that loses flights is paid in zeros: its ratio rises'
    # the floor reading of G3 (the other registered rule, not used, D1): 7 lost passes the binom rule and fails the floor rule
    fl, ft = planted(kidx=hi(f1[:7]))
    assert run(fl, ft)[0] == 'PASS'
    old = E.G3_RULE
    E.G3_RULE = 'floor'
    try:
        v, info, _ = run(fl, ft)
        assert v == 'FAIL' and info['gate']['G3_limit'] == 6
    finally:
        E.G3_RULE = old
    # the exchangeable-null reference is printed
    assert 'reference (logged): a perfectly exchangeable one-c rule' in txt

    # ---------------- the mechanism checks: each one voids the gate ----------------
    fl, ft = planted()
    sd = SEEDS[5]
    sdb = SEEDS[7]
    void = {
        'M0 a row missing': (fl.iloc[1:], ft),
        'M0 wrong tag': (fl.assign(tag='dg2'), ft),
        'M1 no file': (setrow(fl, E.REF, sd, exists=0, readable=0), ft),
        'M1 non-finite log': (setrow(fl, E.REF2, sd, log_finite=0), ft),
        'M1 unknown non-entry class': (*drop_entered(fl, ft, E.REF, sd, cls='unknown'),),
        'M2 export row missing for an entered flight': (fl, ft[~((ft.flyer == E.REF2) & (ft.seed == sd))]),
        'M2 export row for a non-entered flight': (setrow(fl, E.REF2, sd, entered=0, nonentry_class='not_regained'), ft),
        'M2 NaN in the export': (fl, ft.assign(ds20_7=np.where((ft.flyer == E.REF) & (ft.seed == sd), np.nan, ft.ds20_7))),
        'M3 a simulated sensor override': (setrow(fl, E.REF, sd, cfg_sim_n=1), ft),
        'M3 mode not flyer': (setrow(fl, E.OURS, sd, mode='truth'), ft),
        'M4a e2cm5 law never applied on one flight': (setrow(fl, E.OURS, sd, n_law_app=0), ft),
        'M4a e2cm5 law not moved': (setrow(fl, E.OURS, sd, c3_move=0.0), ft),
        'M4a e2cm5 law missing on an entered flight': (setrow(fl, E.OURS, sd, law_sig=np.nan, n_law_app=np.nan), ft),
        'M4a e2cm3 law never applied': (setrow(fl, E.BASE3, sd, n_law_app=0), ft),
        'M4a e2cm5 identified law sigma not positive': (setrow(fl, E.OURS, sd, law_sig=0.0), ft.assign(law_sig=np.where((ft.flyer == E.OURS) & (ft.seed == sd), 0.0, ft.law_sig))),
        'M4b e0cm5 applies the law': (setrow(fl, E.ABL, sd, c3_move=0.5), ft),
        'M4b a PX4 port carries a law': (setrow(fl, E.REF, sd, law_present=1), ft),
        'M5 e2cm5 without GNSS velocity': (setrow(fl, E.OURS, sd, vel_fused=0), ft),
        'M5 PX4 given the GNSS velocity': (setrow(fl, E.REF2, sd, vel_fused=1), ft),
        'M6 event order': (setrow(fl, E.BASE3, sd, t_regain=90), ft),
        'M6 loops': (setrow(fl, E.REF, sd, n_loops=3), ft),
        'M6 error at the first loss': (fl.assign(e_first=5.0), ft),
        'M6 vertical runaway': (fl, ft.assign(alt_err=np.where((ft.flyer == E.REF2) & (ft.seed == sd), 20.0, 1.0))),
        'M6 wall': (setrow(fl, E.REF2, sd, wall=4000.0), ft),
        'M7 the v3 branch did not run on e2cm5': (setrow(fl, E.OURS, sd, v3_Tw=np.nan), ft),
        'M7 v3 not built on e0cm5': (setrow(fl, E.ABL, sd, v3_flag=0), ft),
        'M7 v3 built on a PX4 port': (setrow(fl, E.REF, sd, v3_flag=1), ft),
        'M8 strapdown not built on e2cm5': (setrow(fl, E.OURS, sd, strap_flag=0), ft),
        'M8 strapdown not built on e0cm5': (setrow(fl, E.ABL, sd, strap_flag=0), ft),
        'M8 strapdown built on e2cm3': (setrow(fl, E.BASE3, sd, strap_flag=1), ft),
        'M10 e2cm5 flipped': (setrow(fl, E.OURS, sd, tilt_max=1.7), ft),
        'M10 e0cm5 tilt missing': (setrow(fl, E.ABL, sd, tilt_max=np.nan), ft),
        'M11 the law of the export differs from the flights table': (fl, ft.assign(law_T=np.where((ft.flyer == E.OURS) & (ft.seed == sd), 99.0, ft.law_T))),
    }
    # M8 'took effect': the e2cm5 stop-distance curves of one seed are bit-identical to e2cm3's (the old code path ran)
    ft_same = ft.copy()
    for w in (20, 50):
        for j in range(1, 41):
            a = ft_same[(ft_same.flyer == E.BASE3) & (ft_same.seed == sdb)][f'ds{w}_{j}'].iloc[0]
            ft_same.loc[(ft_same.flyer == E.OURS) & (ft_same.seed == sdb), f'ds{w}_{j}'] = a
    void['M8 e2cm5 identical to e2cm3 on one seed'] = (fl, ft_same)
    flne, ftne = fl, ft
    for s_ in of_fold(1)[:7]:
        flne, ftne = drop_entered(flne, ftne, E.ABL, s_)
    void['M9 7 non-entries of e0cm5'] = (flne, ftne)
    for name, (fl_, ft_) in void.items():
        v, _, txt = run(fl_, ft_)
        assert v == 'VOID', f'{name}: verdict {v}\n{txt}'
        assert 'ratio is read' in txt and 'G1' not in txt, f'{name}: a void gate printed a ratio'
    assert run(setrow(fl, E.OURS, sd, tilt_max=math.pi / 2), ft)[0] == 'PASS', 'the tilt limit is inclusive'
    # the ablation's identified law may sit on the sigma = 0 bound (S78_criteria Section 12), the applied flyers' may not
    assert run(setrow(fl, E.ABL, sd, law_sig=0.0), ft.assign(law_sig=np.where((ft.flyer == E.ABL) & (ft.seed == sd), 0.0, ft.law_sig)))[0] == 'PASS'
    # a clean non-entry of e2cm5 carries no law fields: it must not void the gate (it is lost at every c)
    fl_n, ft_n = drop_entered(fl, ft, E.OURS, of_fold(1)[0])
    k = (fl_n.flyer == E.OURS) & (fl_n.seed == of_fold(1)[0])
    fl_n.loc[k, ['law_present', 'n_law_app']] = [0, np.nan]
    fl_n.loc[k, ['law_sig', 'law_T', 'law_q', 'c3a_err', 'c3_move', 'v3_Tw']] = np.nan
    v, info, _ = run(fl_n, ft_n)
    assert v == 'PASS' and info['gate']['lost_pooled'] == (1, 139), 'a non-entry without law fields must not void the gate'
    assert run(setrow(fl_n, E.OURS, of_fold(0)[0], law_present=0), ft_n)[0] == 'VOID'      # an ENTERED e2cm5 flight without the law still voids it
    # a dg that rises with c is a STOP, not a number
    ft2 = ft.copy()
    k = (ft2.flyer == E.REF2) & (ft2.seed == sd)
    ft2.loc[k, 'dg20_30'] = 1.0
    assert run(fl, ft2)[0] == 'VOID'
    # a missing required column is INCOMPLETE, never PASS
    assert run(fl.drop(columns=['strap_flag']), ft)[0] == 'INCOMPLETE'
    assert run(fl.drop(columns=['tilt_max']), ft)[0] == 'INCOMPLETE'
    assert run(fl.drop(columns=['v3_flag']), ft)[0] == 'INCOMPLETE'
    assert run(fl.drop(columns=['vel_fused']), ft)[0] == 'INCOMPLETE'
    assert run(fl, ft.drop(columns=['nees60']))[0] == 'INCOMPLETE'
    old_ft = ft.drop(columns=[f'{p}{w}_{j}' for p in ('ds', 'dg') for w in (20, 50) for j in range(37, 41)])
    assert run(fl, old_ft)[0] == 'VOID'

    # ---------------- the bootstrap re-chooses every scale, reproducibly ----------------
    fl, ft = planted()
    fdsx = E.make_fds(ft, SEG)
    codes = E.S78.day_codes(SEG)
    folds = E.fold_ids(SEG)
    calls = []
    orig = D.select_idx
    D.select_idx = lambda *a, **k: (calls.append(1), orig(*a, **k))[1]
    try:
        a = E.bootstrap(fdsx, codes, folds, [(E.OURS, E.REF)], 20, reps=10)
    finally:
        D.select_idx = orig
    assert len(calls) == 10 * 5 * 2, f'select_idx ran {len(calls)} times in 10 replicates (5 flyers x 2 folds each)'
    b = E.bootstrap(fdsx, codes, folds, [(E.OURS, E.REF)], 20, reps=10)
    assert np.array_equal(a[(E.OURS, E.REF)], b[(E.OURS, E.REF)], equal_nan=True), 'the bootstrap is not reproducible'
    assert np.nanstd(a[(E.OURS, E.REF)]) > 1e-4, 'the replicates are identical: the days were not resampled'
    # the interval rule: point and lower bound above 1 and at most 1 % invalid replicates (20 of 2000)
    ok = dict(R=1.2, lo=1.1, hi=1.3, invalid=20)
    assert E.verdict_ratio(ok, 2000) and not E.verdict_ratio(dict(ok, invalid=21), 2000) and not E.verdict_ratio(dict(ok, lo=1.0), 2000) and not E.verdict_ratio(dict(ok, R=1.0), 2000)
    assert not E.verdict_ratio(dict(ok, R=np.nan), 2000) and not E.verdict_ratio(dict(ok, lo=np.nan), 2000)
    # the days of one fold are resampled inside that fold only
    dl = [D.day_lists(codes, folds == k) for k in range(2)]
    assert sum(len(x) for x in dl[0]) == 65 and sum(len(x) for x in dl[1]) == 74 and len(dl[0]) + len(dl[1]) == 84
    # the report carries every logged quantity of the brief
    v, info, txt = run(fl, ft)
    for needle in ('G1 W 20', 'G2a W 50', 'G2b W 50', 'G3 W 20', 'e2cm5 / e0cm5', 'e2cm5 / e0p:', 'by wind class', 'q2.5', 'sd(log L20)', 'nees60', 'L20 tail e2cm5 vs e0p_def',
                   'class light: ', 'W 50 lost (logged', 'velocity error 10 / 20 s after the entry is NOT in the export', 'leave-one-day-out', 'largest true tilt'):
        assert needle in txt, f'the report lacks "{needle}"\n{txt}'
    print(f'test_v5_eval: all planted cases behave as written ({time.time() - t0:.0f} s)')


if __name__ == '__main__':
    main()
