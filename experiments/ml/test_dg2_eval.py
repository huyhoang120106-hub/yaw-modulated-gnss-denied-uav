"""Planted-table test of dg2_eval (analysis/staged/env/DG2_criteria.md): a clean planted table PASSES; every gate and every mechanism check is violated alone
(and at its boundary) and must turn exactly the named result; a case where ONE c fails but the regime rule passes; a case where the features leak the label.
Planted tables only: no flight, no real number. Run: python -I experiments/ml/test_dg2_eval.py

Planted model (the tests' own, written by hand): segment i has a hidden regime r_i in {0, 1, 2}; its features (law_sig, law_T, law_q, wind estimate) sit in
well separated clusters per regime. A flyer on segment i has a required scale c*_i = CF[k_i] (lost at every grid c below it) and flies D_fi / c before its
stop, so S(c) = D_fi / c for c >= c*_i and 0 otherwise. E2 needs c* = 0.5 / 1.0 / 2.0 in the regimes 0 / 1 / 2, every reference flyer needs c* = 1.0.
"""
import contextlib
import hashlib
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
import dg2_eval as E  # noqa: E402
import dg2_segments as GS  # noqa: E402
import dg_eval as D  # noqa: E402

SEG_FILE = os.path.join(ROOT, 'analysis', 'staged', 'env', 'DG2_dev_segments.csv')
CFV = np.round(np.arange(1, 41) * 0.1, 1)          # TEST ONLY: the 40-scale grid, written out by hand
SEG = pd.read_csv(SEG_FILE)
SEEDS = [int(s) for s in SEG.seed]
FOLD = dict(zip(SEG.seed, SEG.fold))
REPS = 60                                          # TEST ONLY: bootstrap replicates (the gate uses 2000)
M16 = {'e2cm3': 1.6}                              # TEST ONLY: extra gain of E2 so that G1 / G3 survive the planted lost flights
KC = {0: 4, 1: 9, 2: 19}                           # TEST ONLY: grid index of E2's c* in each regime (0.5, 1.0, 2.0)
FEAT = {0: (0.5, 30.0, 0.01, 3.0, 1.0), 1: (1.2, 15.0, 0.03, 7.0, 2.0), 2: (2.5, 8.0, 0.08, 12.0, 3.0)}   # sig, T, q, wh_n, wh_e per regime


def regimes(kind='thirds'):
    """-> {seed: regime}. 'thirds': i % 3. 'small': a regime 2 of exactly 10 segments (5 in fold 1, 1 / 1 / 2 / 1 in the others), the rest alternate 0 / 1."""
    if kind == 'thirds':
        return {sd: i % 3 for i, sd in enumerate(SEEDS)}
    out = {}
    for k, n2 in enumerate((1, 5, 1, 2, 1)):
        ss = [sd for sd in SEEDS if FOLD[sd] == k]
        for j, sd in enumerate(ss):
            out[sd] = 2 if j < n2 else j % 2
    return out


def planted(mult=None, kidx=None, noise=0.08, reg=None, feat=None):
    """-> (flights table, features table). mult: {flyer: D multiplier}; kidx: {flyer: {seed: grid index of c*}} overrides; reg: {seed: regime};
    feat: {flyer: callable(seed, regime) -> (sig, T, q, wn, we)} overrides of the features."""
    mult = {f: 1.0 for f in E.FLYERS} | (mult or {})
    kidx = kidx or {}
    reg = reg or regimes()
    feat = feat or {}
    rng = np.random.default_rng(7)
    fl, ft = [], []
    for i, sd in enumerate(SEEDS):
        base = 100.0 + 5 * (i % 7)
        r = reg[sd]
        for f in E.FLYERS:
            nz = 1 + noise * rng.standard_normal()
            k = kidx.get(f, {}).get(sd, KC[r] if f == E.OURS else 9)
            law_on = f in E.LAW_APPLIED + (E.ABL,)
            sig, T, q, wn, we = (feat[f](sd, r) if f in feat else tuple(np.array(FEAT[r]) * (1 + 0.04 * np.sin(sd))))
            row = dict(tag='dg2', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, wall=130.0,
                       t_loss=100, t_det=102, t_regain=140, t_f8=170, t_runup=400, t_entry=450, n_loops=4, e_first=1.0,
                       law_present=1 if law_on else 0, law_sig=sig if law_on else np.nan, law_T=T if law_on else np.nan, law_q=q if law_on else np.nan,
                       n_law_app=3 if f in E.LAW_APPLIED else 0, c3a_err=0.0, c3_move=0.5 if f in E.LAW_APPLIED else 0.0, vel_fused=1 if f in E.V2BASE else 0,
                       v_first=0.1, v3_flag=1 if f in E.V3 else 0, v3_Tw=4.0 if f in E.V3 else np.nan)
            fl.append(row)
            x = dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0, L50=200.0, cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1, r95_0=5.0,
                     law_sig=sig if law_on else np.nan, law_T=T if law_on else np.nan, law_q=q if law_on else np.nan, wh_n=wn, wh_e=we)
            for w in (20, 50):
                for j, c in enumerate(CFV):
                    x[f'ds{w}_{j + 1}'] = base * mult[f] * nz / c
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


def run(fl, ft, seg=SEG, green=True, reps=REPS, placebo_reps=0):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        v, info = E.evaluate(fl, ft, seg, tests_green=green, reps=reps, placebo_reps=placebo_reps)
    return v, info, buf.getvalue()


def of_fold(k, reg=None, r=None):
    reg = reg or regimes()
    return [sd for sd in SEEDS if FOLD[sd] == k and (r is None or reg[sd] == r)]


def main():
    t0 = time.time()
    # ---------------- the segments: unseen, clean, flyable, balanced as far as the bank allows ----------------
    m_seeds = open(os.path.join(ROOT, 'experiments', 'p2', 'dg2_seeds.m')).read().split('s = [')[1].split('end')[0].replace('...', ' ')
    assert sorted(int(x) for x in re.findall(r'\b9\d{4}\b', m_seeds)) == sorted(SEEDS) == sorted(E.DG2_SEEDS), 'dg2_seeds.m, the csv and DG2_SEEDS disagree'
    assert len(SEEDS) == 64 and len(set(SEEDS)) == 64 and tuple(sorted(SEEDS)) == tuple(sorted(E.DG2_SEEDS))
    assert SEG['class'].value_counts().to_dict() == {'moderate': 25, 'light': 23, 'strong': 16}
    seen = set(D.S6_SEEDS) | set(E.RN_PRE)
    assert not (set(SEEDS) & seen), 'a segment already flown in 3D is in the DG2 set'
    assert not any(lo <= s <= hi for s in SEEDS for lo, hi in E.FORBIDDEN_SEEDS) and all(92651 <= s <= 92800 for s in SEEDS)
    qc = pd.read_csv(os.path.join(ROOT, 'data', 's3_qc.csv')).set_index('seed')
    assert (qc.loc[SEEDS, 'qc_ok'] == 1).all(), 'a QC-rejected segment is in the set'
    bank = pd.read_csv(os.path.join(ROOT, 'data', 's3_segments.csv')).set_index('seed')
    assert (bank.loc[SEEDS, 'class'].to_numpy() == SEG['class'].to_numpy()).all() and (bank.loc[SEEDS, 'day'].to_numpy() == SEG['day'].to_numpy()).all()
    rebuilt, cnt, salt, tried = GS.build(ROOT)          # rule H and every exclusion re-derived from the data files
    assert salt == 'dg2-fold-18' == E.FOLD_SALT and len(tried) == 18 and tried[-1][1] == [9, 17, 10, 17, 11], (salt, tried[-1])
    assert all(min(c) < 9 or max(c) > 17 for _, c in tried[:-1]), 'an earlier salt already met the fold rule'
    assert rebuilt.astype(str).equals(SEG.astype(str)), 'the committed segments file differs from the rebuild'
    assert cnt == dict(bank=150, qc_rejected=7, h_rejected_of_qc_ok=4, flown_3d=76, eligible=64), cnt
    assert (SEG.fold == E.fold_ids(SEG)).all() and SEG.fold.value_counts().sort_index().tolist() == [9, 17, 10, 17, 11]
    keys = SEG.source.astype(str) + '|' + SEG.day.astype(str)
    assert keys.nunique() == 43 and all(not (set(keys[SEG.fold == i]) & set(keys[SEG.fold == j])) for i in range(5) for j in range(i)), 'a day sits in two folds'
    assert E.fold_of('asit', 20191016) == int(hashlib.sha256(b'asit|20191016|dg2-fold-18').hexdigest(), 16) % 5
    assert all(E.K_FOLDS == 5 for _ in [0]) and all((SEG.fold == k).any() for k in range(5))
    for bad in (SEG.assign(seed=[93500] + SEEDS[1:]), SEG.assign(seed=[94001] + SEEDS[1:]), SEG.iloc[:63], SEG.assign(seed=SEEDS[:-1] + [92652]),
                SEG.assign(seed=SEEDS[:-1] + [92800])):
        try:
            E.check_segments(bad.copy())
            raise AssertionError('a wrong segment set was accepted')
        except ValueError:
            pass
    try:
        E.check_segments(SEG.assign(fold=[0] * 64))
        raise AssertionError('a wrong fold column was accepted')
    except ValueError:
        pass

    # ---------------- k-means and the regime rule ----------------
    rng = np.random.default_rng(3)
    Z = np.vstack([rng.normal(m, 0.1, (10, 2)) for m in ((0, 0), (5, 0), (0, 5))])
    c1, l1, in1, k1 = E.kmeans(Z, 3)
    c2, l2, in2, k2 = E.kmeans(Z, 3)
    assert k1 == 3 and np.array_equal(l1, l2) and np.array_equal(c1, c2) and in1 == in2, 'k-means is not deterministic'
    assert len({tuple(sorted(set(l1[i * 10:(i + 1) * 10]))) for i in range(3)}) == 3 and all(len(set(l1[i * 10:(i + 1) * 10])) == 1 for i in range(3)), 'blobs not recovered'
    assert E.kmeans(np.repeat(Z[:2], 6, axis=0), 3)[3] == 2, 'k not reduced to the number of distinct rows'
    assert E.kmeans(np.repeat(Z[:1], 6, axis=0), 3)[3] == 1
    fl0, ft0 = planted()
    fds = E.make_fds(ft0, SEG)
    XS = {f: E.feature_matrix(ft0, SEG, f, E.FEATURES) for f in E.V3}
    fold = E.fold_ids(SEG)
    rows = [np.flatnonzero(fold == k) for k in range(5)]
    sel0 = np.concatenate(rows[1:])                                           # the selection rows of held-out fold 0: the four other folds
    reg = regimes()
    m = E.fit_regime(fds[E.OURS], XS[E.OURS], sel0, E.FEATURES)
    assert m['k'] == 3 and m['n'].sum() == len(sel0) and not m['inf'].any()
    assert all(m['rank'][m['lab'][j]] == reg[SEEDS[i]] for j, i in enumerate(m['rows_ok'])), 'groups are not the planted regimes ranked by the wind estimate'
    assert [CFV[c] for c in m['cidx'][np.argsort(m['rank'])]] == [0.5, 1.0, 2.0], 'per-group scales are not the smallest feasible ones'
    # the model of fold 0 does not read fold 0 (no leakage between the held-out fold and its own selection)
    ft_b = ft0.copy()
    mb_ = ft_b.seed.isin(of_fold(0)) & (ft_b.flyer == E.OURS)
    for j in range(1, 41):
        ft_b.loc[mb_, f'ds20_{j}'] = 1e6
        ft_b.loc[mb_, f'dg20_{j}'] = 1.0 if j < 30 else 0.0
    ft_b.loc[mb_, 'law_sig'] = 99.0
    fds_b = E.make_fds(ft_b, SEG)
    XS_b = {f: E.feature_matrix(ft_b, SEG, f, E.FEATURES) for f in E.V3}
    m_b = E.fit_regime(fds_b[E.OURS], XS_b[E.OURS], sel0, E.FEATURES)
    assert np.array_equal(m_b['cidx'], m['cidx']) and np.allclose(m_b['cent'], m['cent']), 'the model of fold 0 read fold 0'
    cfa, cfb = E.onec_crossfit(fds, rows), E.onec_crossfit(fds_b, rows)
    assert cfa[E.OURS]['c'][0] == cfb[E.OURS]['c'][0], 'the one-c of fold 0 read fold 0'
    # constant features: one group, the regime rule IS the one-c rule
    Xc = np.zeros_like(XS[E.OURS])
    mc = E.fit_regime(fds[E.OURS], Xc, sel0, E.FEATURES)
    assert mc['k'] == 1 and mc['cidx'][0] == D.select_idx(fds[E.OURS], sel0)[0]
    # a non-entry has no features: it takes no part in the groups, is lost with S = 0 when judged
    X_n = XS[E.OURS].copy()
    X_n[sel0[0]] = np.nan
    mn = E.fit_regime(fds[E.OURS], X_n, sel0, E.FEATURES)
    assert mn['n_noentry'] == 1 and mn['n'].sum() == len(sel0) - 1
    S_, L_, G_ = E.judge(mn, fds[E.OURS], X_n, sel0[:2])
    assert S_[0] == 0.0 and L_[0] and G_[0] == -1 and G_[1] >= 0
    # the group gate rule (hand-computed binomial tails at 5 %: n = 10: P(X >= 3) = 0.0115, P(X >= 2) = 0.0861; n = 21: P(X >= 4) = 0.0189, P(X >= 3) = 0.0849)
    assert not E.group_fail(10, 2) and E.group_fail(10, 3) and not E.group_fail(9, 9) and not E.group_fail(10, 0)
    assert not E.group_fail(21, 3) and E.group_fail(21, 4) and not E.group_fail(20, 3) and E.group_fail(20, 4)
    assert not E.group_fail(30, 4) and E.group_fail(30, 5) and E.group_fail(40, 5) and not E.group_fail(40, 4)
    assert eq(E.eta2([1, 1, 2, 2, 3, 3], np.array(['a', 'a', 'b', 'b', 'c', 'c'])), 1.0) and E.eta2([1, 2, 1, 2], np.array(['a', 'a', 'b', 'b'])) == 0.0

    # ---------------- clean: the regime rule PASSES where ONE c FAILS ----------------
    fl, ft = planted()
    v, info, txt = run(fl, ft)
    g = info['gate']
    assert v == 'PASS', txt
    assert g['G1'] and g['G2'] and g['G3'] and g['GG'] and g['lost_pooled'] == (0, 64), g['cmp']
    one = g['cmp'][(E.OURS, 'e0p_def')]
    reg_ = g['cmp'][(E.OURS + '@R', 'e0p_def')]
    assert one['R'] < 0.6 and one['hi'] < 1.0, 'one c should lose to the reference'
    assert reg_['R'] > 1.1 and reg_['lo'] > 1.0, 'the regime rule should win'
    assert abs(sum(d['n'] for d in g['groups']) - 64) == 0 and [d['rank'] for d in g['groups']] == [0, 1, 2] and all(d['lost'] == 0 for d in g['groups'])
    assert run(fl, ft)[2] == txt, 'the report is not reproducible'
    assert run(fl, ft, green=False)[0] == 'INCOMPLETE'
    flv = fl.drop(columns=['v_first'])
    assert 'chưa có số (no v_first column)' in run(flv, ft)[2] and run(flv, ft)[0] == 'PASS'
    assert 'v at loss 0.100' in txt
    # the label is not an input: a table whose class column is shuffled gives the same verdict and the same ratios
    seg_sh = SEG.assign(**{'class': SEG['class'].sample(frac=1.0, random_state=1).to_numpy()})
    v_sh, info_sh, _ = run(fl, ft, seg=seg_sh)
    assert v_sh == 'PASS' and abs(info_sh['gate']['cmp'][(E.OURS + '@R', 'e0p_def')]['R'] - reg_['R']) < 1e-12, 'the class label changed the regime result'
    # a feature that merely CORRELATES with the label (70 % of the segments sit in the class of their regime) is a measurement, not a leak
    lab_of = {0: 'light', 1: 'moderate', 2: 'strong'}
    rr = np.random.default_rng(5)
    cl = [lab_of[reg[sd]] if rr.random() < 0.7 else lab_of[int(rr.integers(0, 3))] for sd in SEEDS]
    assert 0.3 < E.eta2(np.array([FEAT[reg[sd]][3] for sd in SEEDS]), np.array(cl)) < 0.95
    assert run(fl, ft, seg=SEG.assign(**{'class': cl}))[0] == 'PASS'

    # ---------------- the gates, one at a time ----------------
    cases = {}
    flat = {sd: 9 for sd in SEEDS}
    fl, ft = planted(noise=0.0, kidx={E.OURS: flat})                         # E2 needs 1.0 everywhere: the regime rule IS the one-c rule, R = 1: not > 1.00
    cases['no gain (R = 1)'] = ((fl, ft), 'FAIL', dict(G1=False, G2=True, G3=False, GG=True))
    fl, ft = planted(mult={'e0p': 1.7})                                      # regime gain 1.17x beats e0p_def (1.0) but not e0p (1.7)
    cases['beats PX4 drag-off, loses to drag-on'] = ((fl, ft), 'FAIL', dict(G1=True, G2=True, G3=False))
    fl, ft = planted(mult={'e0p_def': 1.7})
    cases['beats drag-on, loses to drag-off'] = ((fl, ft), 'FAIL', dict(G1=False, G2=True, G3=True))
    fl, ft = planted(noise=0.0, kidx={E.OURS: flat}, mult={E.OURS: 1.04})
    fl2, ft2 = planted(noise=0.4, kidx={E.OURS: flat}, mult={E.OURS: 1.04})   # a small gain inside the noise: the lower bound cannot clear 1
    cases['small gain, large noise'] = ((fl2, ft2), 'FAIL', dict(G1=False, G3=False))
    # G2 pooled, <= floor(0.05 * 64) = 3 lost. A judged flight is lost when its need is above the scale learned on the OTHER four folds; the raised segments
    # therefore all sit in ONE fold (each would otherwise raise the scale the others are judged with)
    FB = max(range(5), key=lambda k: min(len(of_fold(k, r=r)) for r in range(3)))
    assert min(len(of_fold(FB, r=r)) for r in range(3)) >= 4
    hi = of_fold(FB, r=0)                                                     # regime 0 needs c* 0.5; raise to 0.6 in FB: lost at the c learned on the other folds (0.5)
    kk = lambda seeds: {E.OURS: {sd: 5 for sd in seeds}}
    fl, ft = planted(mult=M16, kidx=kk(hi[:3]))
    cases['3 of 64 lost pooled (boundary)'] = ((fl, ft), 'PASS', dict(G1=True, G2=True, G3=True))
    fl, ft = planted(mult=M16, kidx=kk(hi[:4]))
    cases['4 of 64 lost pooled'] = ((fl, ft), 'FAIL', dict(G2=False))
    # a clean non-entry of E2 is lost at every c: 3 are allowed, 4 are not
    fl, ft = planted(mult=M16)
    for sd in of_fold(0)[:2] + of_fold(1)[:1]:
        fl, ft = drop_entered(fl, ft, E.OURS, sd)
    cases['3 non-entries of e2cm3'] = ((fl, ft), 'PASS', dict(G2=True))
    fl, ft = planted(mult=M16)
    for sd in of_fold(0)[:2] + of_fold(1)[:1] + of_fold(2)[:1]:
        fl, ft = drop_entered(fl, ft, E.OURS, sd)
    cases['4 non-entries of e2cm3'] = ((fl, ft), 'FAIL', dict(G2=False))
    # the group gate: judged lost in rank 2 (the high-wind group, about 21 judged): 3 lost passes, 4 fail (and G2 fails with it: 4 > 3)
    r2 = of_fold(FB, r=2)
    fl, ft = planted(mult=M16, kidx={E.OURS: {sd: 24 for sd in r2[:3]}})
    cases['3 lost in the high group'] = ((fl, ft), 'PASS', dict(G2=True, GG=True))
    fl, ft = planted(mult=M16, kidx={E.OURS: {sd: 24 for sd in r2[:4]}})
    cases['4 lost in the high group'] = ((fl, ft), 'FAIL', dict(G2=False, GG=False))
    # 2 lost in each of the three groups = 6 of 64: G2 fails, every group stays within its own limit (2 of about 21)
    sp = []
    for r in range(3):
        sp += of_fold(FB, r=r)[:2]
    fl, ft = planted(mult=M16, kidx={E.OURS: {sd: 24 for sd in sp}})
    cases['2 lost in every group'] = ((fl, ft), 'FAIL', dict(G2=False, GG=True))
    # a small regime (10 judged segments in all, 5 of them in fold 1): 3 lost there is within G2 (3 of 64) but fails the group gate (P(X >= 3 | n = 10) = 0.0115)
    regs = regimes('small')
    r2s = of_fold(1, reg=regs, r=2)
    assert len(r2s) == 5
    fl, ft = planted(mult=M16, reg=regs, kidx={E.OURS: {sd: 24 for sd in r2s[:3]}})
    cases['3 lost in a group of 10'] = ((fl, ft), 'FAIL', dict(G2=True, GG=False))
    fl, ft = planted(mult=M16, reg=regs, kidx={E.OURS: {sd: 24 for sd in r2s[:2]}})
    cases['2 lost in a group of 10'] = ((fl, ft), 'PASS', dict(G2=True, GG=True))
    for name, ((fl_, ft_), want_v, want) in cases.items():
        v, info, txt = run(fl_, ft_)
        g = info['gate']
        for gid, st in want.items():
            assert g[gid] == st, f'{name}: {gid} is {g[gid]}, want {st}\n{txt}'
        assert v == want_v, f'{name}: verdict {v}, want {want_v}\n{txt}'
    # a reference that loses flights is paid in zeros: its ratio rises, never a drop of the row
    fl, ft = planted()
    for sd in of_fold(1)[:3]:
        fl, ft = drop_entered(fl, ft, 'e0p_def', sd)
    v, info, txt = run(fl, ft)
    assert info['gate']['cmp'][(E.OURS + '@R', 'e0p_def')]['R'] > reg_['R'] and 'INFEASIBLE' in txt, txt

    # the exchangeable-null reference: one group of selection size 10 judged on 20 flights: p = 1 / 11, mean 20 / 11
    fake = dict(models=[dict(k=1, n=np.array([10]), inf=np.array([False]))], GK=[np.zeros(20, int)])
    pm = E.null_lost(fake)
    assert abs(pm.sum() - 1) < 1e-12 and abs((np.arange(len(pm)) * pm).sum() - 20 / 11) < 1e-9, 'the null reference is not 1 / (n_g + 1) per judged flight'
    assert 'reference (logged): a perfectly exchangeable regime rule' in txt and 'exchangeable one-c rule' in txt

    # ---------------- the features may not leak the label ----------------
    fl, ft = planted()
    code = {k: i for i, k in enumerate(('light', 'moderate', 'strong'))}
    lab = dict(zip(SEG.seed, SEG['class']))
    leak_sig = {f: (lambda sd, r: (1.0 + 2.0 * code[lab[sd]], 20.0 * (1 + 0.01 * np.sin(sd)), 0.02, 5.0 * (1 + 0.01 * np.cos(sd)), 1.0)) for f in E.V3 + (E.STEP,)}
    fl_l, ft_l = planted(feat=leak_sig)                                      # law_sig is the class code: 3 distinct values
    v, _, txt = run(fl_l, ft_l)
    assert v == 'VOID' and 'label-like' in txt and 'law_sig' in txt, txt
    leak_wh = {f: (lambda sd, r: (1.0 + 0.1 * np.sin(sd), 20.0 + np.cos(sd), 0.02 + 0.001 * np.sin(sd), 3.0 * (1 + code[lab[sd]]) * (1 + 1e-4 * np.sin(sd)), 1.0)) for f in E.V3 + (E.STEP,)}
    fl_w, ft_w = planted(feat=leak_wh)                                       # the wind estimate is the label up to 0.01 %: eta^2 > 0.99
    v, _, txt = run(fl_w, ft_w)
    assert v == 'VOID' and 'label-like' in txt, txt
    try:                                                                       # the feature code refuses a label column outright
        E.feature_matrix(ft, SEG, E.OURS, (('cls', 0.1),))
        raise AssertionError('a label column was accepted as a feature')
    except AssertionError as e:
        assert 'forbidden feature' in str(e) or 'label column' in str(e)
    assert not {c for c, _ in E.FEATURES + E.FEAT_COMMON} & set(E.FORBIDDEN_FEATURES)

    # ---------------- the mechanism checks: each one voids the gate ----------------
    fl, ft = planted()
    sd = SEEDS[5]
    void = {
        'M0 a row missing': (fl.iloc[1:], ft),
        'M0 wrong tag': (fl.assign(tag='dg'), ft),
        'M1 no file': (setrow(fl, 'iaer2', sd, exists=0, readable=0), ft),
        'M1 non-finite log': (setrow(fl, 'vb2', sd, log_finite=0), ft),
        'M1 unknown non-entry class': (*drop_entered(fl, ft, 'vb2', sd, cls='unknown'),),
        'M2 export row missing for an entered flight': (fl, ft[~((ft.flyer == 'e0p') & (ft.seed == sd))]),
        'M2 export row for a non-entered flight': (setrow(fl, 'e0p', sd, entered=0, nonentry_class='not_regained'), ft),
        'M2 NaN in the export': (fl, ft.assign(ds20_7=np.where((ft.flyer == 'vbt2') & (ft.seed == sd), np.nan, ft.ds20_7))),
        'M3 a simulated sensor override': (setrow(fl, 'e0p_def', sd, cfg_sim_n=1), ft),
        'M3 mode not flyer': (setrow(fl, E.OURS, sd, mode='truth'), ft),
        'M4a e2cm3 law never applied on one flight': (setrow(fl, E.OURS, sd, n_law_app=0), ft),
        'M4a e2cm3 law not moved': (setrow(fl, E.OURS, sd, c3_move=0.0), ft),
        'M4a e2cm3 law missing on an entered flight': (setrow(fl, E.OURS, sd, law_sig=np.nan, n_law_app=np.nan), ft),
        'M4a e2cm2 law never applied': (setrow(fl, E.STEP, sd, n_law_app=0), ft),
        'M4b e0cm3 applies the law': (setrow(fl, E.ABL, sd, c3_move=0.5), ft),
        'M4b a competitor carries a law': (setrow(fl, 'iaer1002', sd, law_present=1), ft),
        'M5 vb2 without GNSS velocity': (setrow(fl, 'vb2', sd, vel_fused=0), ft),
        'M5 e2cm3 without GNSS velocity': (setrow(fl, E.OURS, sd, vel_fused=0), ft),
        'M5 PX4 given the v2 base': (setrow(fl, 'e0p', sd, vel_fused=1), ft),
        'M6 event order': (setrow(fl, 'iaert2', sd, t_regain=90), ft),
        'M6 loops': (setrow(fl, 'iaert2', sd, n_loops=3), ft),
        'M6 error at the first loss': (fl.assign(e_first=5.0), ft),
        'M6 vertical runaway': (fl, ft.assign(alt_err=np.where((ft.flyer == 'e0p') & (ft.seed == sd), 20.0, 1.0))),
        'M6 wall': (setrow(fl, 'e0p', sd, wall=4000.0), ft),
        'M7 the v3 flag did not run': (setrow(fl, E.OURS, sd, v3_Tw=np.nan), ft),
        'M7 v3 not built on e0cm3': (setrow(fl, E.ABL, sd, v3_flag=0), ft),
        'M7 v3 built on e2cm2': (setrow(fl, E.STEP, sd, v3_flag=1), ft),
        'M7 v3_Tw logged for a competitor': (setrow(fl, 'iaer2', sd, v3_Tw=3.0), ft),
        'M8 a regime feature is NaN': (fl, ft.assign(wh_n=np.where((ft.flyer == E.OURS) & (ft.seed == sd), np.nan, ft.wh_n))),
        'M8 the law of the export differs from the flights table': (fl, ft.assign(law_T=np.where((ft.flyer == E.OURS) & (ft.seed == sd), 99.0, ft.law_T))),
        'M8 law_sig not positive': (setrow(fl, E.ABL, sd, law_sig=0.0), ft.assign(law_sig=np.where((ft.flyer == E.ABL) & (ft.seed == sd), 0.0, ft.law_sig))),
    }
    for name, (fl_, ft_) in void.items():
        v, _, txt = run(fl_, ft_)
        assert v == 'VOID', f'{name}: verdict {v}\n{txt}'
        assert 'ratio is read' in txt and 'G1' not in txt, f'{name}: a void gate printed a ratio'
    # a clean non-entry of e2cm3 carries no law and no features: it must not void the gate (it is lost at every c)
    fl, ft = planted(mult=M16)
    fl, ft = drop_entered(fl, ft, E.OURS, of_fold(1)[0])
    k = (fl.flyer == E.OURS) & (fl.seed == of_fold(1)[0])
    fl.loc[k, ['law_present', 'n_law_app']] = [0, np.nan]
    fl.loc[k, ['law_sig', 'law_T', 'law_q', 'c3a_err', 'c3_move', 'v3_Tw']] = np.nan
    v, info, _ = run(fl, ft)
    assert v == 'PASS' and info['gate']['lost_pooled'] == (1, 64), 'a non-entry without law fields must not void the gate'
    assert run(setrow(fl, E.OURS, of_fold(0)[0], law_present=0), ft)[0] == 'VOID'      # but an ENTERED e2cm3 flight without the law still voids it
    # a dg that rises with c is a STOP, not a number
    fl, ft = planted()
    ft2 = ft.copy()
    k = (ft2.flyer == 'e0p') & (ft2.seed == sd)
    ft2.loc[k, 'dg20_30'] = 1.0
    assert run(fl, ft2)[0] == 'VOID'
    # a missing required column is INCOMPLETE, never PASS
    assert run(fl.drop(columns=['v3_flag']), ft)[0] == 'INCOMPLETE'
    assert run(fl, ft.drop(columns=['wh_n']))[0] == 'INCOMPLETE'
    assert run(fl.drop(columns=['vel_fused']), ft)[0] == 'INCOMPLETE'
    old = ft.drop(columns=[f'{p}{w}_{j}' for p in ('ds', 'dg') for w in (20, 50) for j in range(37, 41)])
    assert run(fl, old)[0] == 'VOID'

    # ---------------- the bootstrap re-learns the groups, reproducibly ----------------
    fl, ft = planted()
    fdsx = E.make_fds(ft, SEG)
    XSx = {f: E.feature_matrix(ft, SEG, f, E.FEATURES) for f in E.V3}
    codes = E.S78.day_codes(SEG)
    calls = []
    orig = E.kmeans
    E.kmeans = lambda *a, **k: (calls.append(1), orig(*a, **k))[1]
    try:
        a = E.bootstrap(fdsx, XSx, codes, E.fold_ids(SEG), [(E.OURS + '@R', 'e0p_def')], reps=10)
    finally:
        E.kmeans = orig
    assert len(calls) == 10 * 10, f'k-means ran {len(calls)} times in 10 replicates (2 flyers x 5 folds each)'
    b = E.bootstrap(fdsx, XSx, codes, E.fold_ids(SEG), [(E.OURS + '@R', 'e0p_def')], reps=10)
    assert np.array_equal(a[(E.OURS + '@R', 'e0p_def')], b[(E.OURS + '@R', 'e0p_def')], equal_nan=True), 'the bootstrap is not reproducible'
    # every segment is judged exactly once, by a model learned on the other four folds
    gg = E.gate(fdsx, XSx, SEG, reps=10)
    sa, la = E.per_segment(gg['cf'], E.OURS + '@R', 64)
    assert np.isfinite(sa).all() and abs(sa.sum() - E.pooled(gg['cf'], E.OURS + '@R')) < 1e-9 and sorted(gg['cf'][E.OURS + '@R']['rows']) == list(range(64))
    # placebo: a real regime structure beats random groupings of the same sizes; no structure does not
    pl = E.placebo(fdsx[E.OURS], gg['cf'][E.OURS + '@R'], reps=60)
    act = E.pooled(gg['cf'], E.OURS + '@R')
    assert (pl < act).all(), 'a planted regime did not beat every random grouping'
    fl_n, ft_n = planted(feat={f: (lambda sd, r: (1.0 + 0.5 * np.sin(sd), 20.0 + 5 * np.cos(sd), 0.02 + 0.01 * np.sin(2 * sd), 5.0 + np.cos(3 * sd), 1.0 + np.sin(5 * sd)))
                               for f in E.V3 + (E.STEP,)})
    fd_n = E.make_fds(ft_n, SEG)
    XS_n = {f: E.feature_matrix(ft_n, SEG, f, E.FEATURES) for f in E.V3}
    g_n = E.gate(fd_n, XS_n, SEG, reps=10)
    pl_n = E.placebo(fd_n[E.OURS], g_n['cf'][E.OURS + '@R'], reps=60)
    act_n = E.pooled(g_n['cf'], E.OURS + '@R')
    assert (pl_n >= act_n).mean() > 0.0 and np.median(pl_n) > 0.5 * act_n, 'features unrelated to the need should look like a random grouping'
    txt_full = run(fl, ft, placebo_reps=20)[2]
    assert 'Placebo (logged)' in txt_full and 'Variant, common features' in txt_full and 'Groups x class label' in txt_full
    print(f'test_dg2_eval: all planted cases behave as written ({time.time() - t0:.0f} s)')


def eq(a, b):
    return abs(a - b) < 1e-12


if __name__ == '__main__':
    main()
