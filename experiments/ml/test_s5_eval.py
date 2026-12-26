"""Planted-table test of s5_eval (S5_criteria.md, lesson 2026-11-30: every check must fail on a planted violation).
A clean planted 5f table (3 segments x 8 flyers) and a clean 5g table (15 x 8) PASS; then each check of S5_criteria is violated alone
(and, where the criterion has a boundary, just inside it) and exactly the named check must turn to FAIL (INCOMPLETE where the input
is absent), the others staying as they were. Run: python -I experiments/ml/test_s5_eval.py"""
import contextlib
import io
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s5_eval as S  # noqa: E402

F5F = (92651, 92701, 92751)
F6 = (92652, 92654, 92656, 92659, 92661, 92664, 92666, 92668, 92671, 92673, 92676, 92678, 92681, 92683, 92685, 92687, 92690, 92693, 92695, 92698,
      92703, 92705, 92708, 92710, 92712, 92716, 92718, 92720, 92724, 92726, 92728, 92730, 92733, 92736, 92737, 92742, 92743, 92745, 92748, 92704,
      92752, 92755, 92757, 92760, 92762, 92766, 92767, 92769, 92771, 92777, 92781, 92783, 92784, 92785, 92790, 92791, 92794, 92796, 92798, 92799)  # S6_criteria Section 2
F5G = (92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702, 92751, 92763, 92775, 92788, 92800)
COLS = ['tag', 'seed', 'flyer', 'exists', 'readable', 'log_finite', 'regained', 'entered', 'nonentry_class', 'last_event', 'out', 'mode',
        'cfg_sim_n', 'commit', 'wall', 't_loss', 't_det', 't_regain', 't_back', 't_f8', 't_runup', 't_cal_end', 't_entry', 'fallback',
        'n_loops', 'cal_present', 'cal_ok', 'cal_n', 'dm_err', 'law_present', 'law_sig', 'law_T', 'law_q', 'n_law_id', 'n_law_app',
        'em_sig_h', 'em_tau_h', 'em_q_wbar', 'em_sig_v', 'em_tau_v', 'em_q_wz', 'em_P39', 'em0_sig_h', 'em0_tau_h', 'em0_q_wbar',
        'em0_sig_v', 'em0_tau_v', 'c3a_err', 'c3_move', 'v_err', 'e_first', 'e_entry', 'frac_sat', 'frac_clamp', 'tilt_max', 'det',
        'det_same_commit', 'akf_N_am', 'akf_N_b', 'akf_N_g', 'akf_rho_am', 'akf_rho_b', 'akf_rho_g', 'akf_n_iter', 'akf_alpha0', 'akf_dt',
        'akf_baro_every', 'akf_gnss_every', 'akf_Nu_am', 'akf_Nu_b', 'akf_Nu_g']
FEAT = ['seed', 'flyer', 'cls', 'vib', 'L20', 'L50', 'cen20', 'cen50', 'alt_err', 'nees60', 'nees3_60', 'dref', 'law_v_sig', 'law_v_T',
        'law_v_q', f'dg20_{S.I_C1}', f'dg50_{S.I_C1}', f'ds20_{S.I_C1}']


DT, BE, GE = 0.005, 20, 40      # TEST ONLY: the filter step (200 Hz) and the baro / GNSS steps of the planted akf settings
RHO = 1 - np.exp(-4)            # SOURCE: akf_params.m vb_rho (Sarkka & Nummenmaa 2009)


def akf_cols(f, n_epochs=None):
    """The settings an akf3 flyer logs, written out by hand (not from the evaluator's constants): iaer 20 epochs, iaert 20 s,
    iaer100 100 epochs, iaert100 100 s at dt 0.005 s, baro every 20 and GNSS every 40 steps; vb rho = 1 - e^-4, vbt that memory in seconds."""
    if f not in ('iaer', 'iaert', 'iaer100', 'iaert100', 'vb', 'vbt'):
        return {}
    n = {'iaer': (20, 20, 20), 'iaert': (4000, 200, 100), 'iaer100': (100, 100, 100), 'iaert100': (20000, 1000, 500),
         'vb': (20, 20, 20), 'vbt': (4000, 200, 100)}[f]
    rho = (RHO, RHO, RHO)
    if f in ('iaert', 'iaert100', 'vbt'):        # akf3_settings: the seconds reading sets rho of a group from its step
        rho = (RHO ** (DT / 0.1), RHO ** (BE * DT / 0.1), RHO ** (GE * DT / 0.1))
    d = dict(akf_N_am=n[0], akf_N_b=n[1], akf_N_g=n[2], akf_rho_am=rho[0], akf_rho_b=rho[1], akf_rho_g=rho[2], akf_n_iter=2, akf_alpha0=1,
             akf_dt=DT, akf_baro_every=BE, akf_gnss_every=GE)
    iae = f.startswith('iae')
    d.update(akf_Nu_am=n[0] if iae else np.nan, akf_Nu_b=n[1] if iae else np.nan, akf_Nu_g=n[2] if iae else np.nan)
    return d


def clean(tag):
    seeds = {'s5f': F5F, 's5g': F5G, 's6': F6}[tag]
    fl, ft = [], []
    for sd in seeds:
        for f in S.flyers_for(tag):
            cal = f in S.calibrating_for(tag)
            r = dict.fromkeys(COLS, np.nan)
            r.update(tag=tag, seed=sd, flyer=f, exists=1, readable=1, log_finite=1, regained=1, entered=1, nonentry_class='',
                     last_event='t_entry', out=0, mode='flyer', cfg_sim_n=0, commit='abc', wall=100.0, t_loss=100, t_det=102, t_regain=140,
                     t_back=145, t_f8=170, t_runup=400, t_cal_end=410, t_entry=450, fallback=0, n_loops=4, cal_present=int(cal),
                     cal_ok=1 if cal else np.nan, cal_n=150 if cal else np.nan, dm_err=0.0 if cal else np.nan, law_present=int(f in ('e2cm', 'e0cm')),
                     n_law_id=3 if f in ('e2cm', 'e0cm') else 0, n_law_app=3 if f == 'e2cm' else 0, c3_move=0.0, e_first=1.0, e_entry=2.0,
                     frac_sat=0.1, frac_clamp=0.2, tilt_max=0.3)
            r.update(akf_cols(f) if tag == 's6' else {})
            if f in ('e2cm', 'e0cm'):
                r.update(law_sig=1.5, law_T=20, law_q=0.05)
            if f == 'e2cm':
                r.update(c3a_err=0.0, c3_move=0.5)
            if f not in ('e0p', 'e0p_def'):
                r.update(em_q_wz=0.0, em_P39=0.0, v_err=0.0)
            fl.append(r)
            ft.append(dict.fromkeys(FEAT, np.nan) | dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0 * (1 + 0.01 * (sd % 7)), L50=200.0,
                                                      cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1, **{f'dg20_{S.I_C1}': 0.0, f'dg50_{S.I_C1}': 0.0, f'ds20_{S.I_C1}': 40.0}))
    return pd.DataFrame(fl)[COLS], pd.DataFrame(ft)[FEAT]


def two_d(ft, ratio=1.0, drop=()):
    rows = []
    for _, r in ft.iterrows():
        f = r.flyer if r.flyer in S.TWINS else ('e0p' if r.flyer == 'e0p' else None)
        if f is None:
            continue
        rows.append(dict(seed=r.seed, flyer=f, L20=r.L20 / ratio, L50=r.L50 / ratio, dref=1))
    d = pd.DataFrame(rows)
    return d[~d.apply(lambda x: (x.seed, x.flyer) in drop, axis=1)] if drop else d


def run(fl, ft, r2d=None, green=True):
    with contextlib.redirect_stdout(io.StringIO()):
        rep = S.evaluate(fl, ft, r2d, tests_green=green)
    return rep


def status(rep, cid):
    return rep.get(cid)[1]


def setrow(fl, flyer, seed, **kw):
    fl = fl.copy()
    k = (fl.flyer == flyer) & (fl.seed == seed)
    assert k.sum() == 1
    for a, b in kw.items():
        fl.loc[k, a] = b
    return fl


def expect(name, rep, want, base=None):
    """want: {check id: status}; every other required check keeps the status it has in the clean run."""
    for cid, st in want.items():
        assert status(rep, cid) == st, f'{name}: {cid} is {status(rep, cid)}, want {st}: {rep.get(cid)[2]}'
    if base is not None:
        for cid, st, text, req in base.rows:
            if cid not in want and cid not in ('C5l', 'N', 'W', 'P', 'D'):
                assert status(rep, cid) == st, f'{name}: {cid} changed to {status(rep, cid)}: {rep.get(cid)[2]}'


def main():
    # ---------------- 5f ----------------
    fl, ft = clean('s5f')
    base = run(fl, ft)
    assert base.verdict() == 'PASS', [r for r in base.rows if r[1] == 'FAIL' or r[1] == S.NOT_EVAL]
    assert run(fl, ft, green=False).verdict() == 'INCOMPLETE'            # C4a / C4b not decided here
    s0 = 92701
    cases = {
        'C0 a row missing': (fl.iloc[1:], ft, {'C0': S.FAIL}),
        'C1a no file': (setrow(fl, 'vb', s0, exists=0, readable=0), ft, {'C1a': S.FAIL}),
        'C1a non-finite log': (setrow(fl, 'iaer', s0, log_finite=0), ft, {'C1a': S.FAIL}),
        'C1a/d unknown class': (setrow(fl, 'iaer', s0, entered=0, nonentry_class='unknown', last_event='t_f8'), ft, {'C1a': S.FAIL, 'C1d': S.FAIL, 'C1b': S.FAIL}),
        'C1b one non-entry': (setrow(fl, 'vbt', s0, entered=0, nonentry_class='not_regained', last_event='t_det'), ft, {'C1b': S.FAIL}),
        'C2a window not filled': (setrow(fl, 'e2cm', s0, cal_n=99), ft, {'C2a': S.FAIL}),
        'C2a window end before run-up': (setrow(fl, 'vb', s0, t_cal_end=399), ft, {'C2a': S.FAIL}),
        'C2a window end after entry': (setrow(fl, 'vb', s0, t_cal_end=451), ft, {'C2a': S.FAIL}),
        'C2a no window end': (setrow(fl, 'e0p', s0, t_cal_end=np.nan), ft, {'C2a': S.FAIL, 'C5b': S.PASS}),
        'C2b fit not ok': (setrow(fl, 'iaert', s0, cal_ok=0, dm_err=np.nan), ft, {'C2b': S.FAIL}),
        'C2c calibration not applied': (setrow(fl, 'e2cm', s0, dm_err=1e-9), ft, {'C2c': S.FAIL}),
        'C2c not logged': (setrow(fl, 'e0p', s0, dm_err=np.nan), ft, {'C2c': S.FAIL}),
        'C2d e0p_def calibrates': (setrow(fl, 'e0p_def', s0, cal_present=1), ft, {'C2d': S.FAIL}),
        'C3a law not applied': (setrow(fl, 'e2cm', s0, n_law_app=0), ft, {'C3a': S.FAIL}),
        'C3a em did not move': (setrow(fl, 'e2cm', s0, c3_move=1e-7), ft, {'C3a': S.FAIL}),
        'C3a em differs from the law': (setrow(fl, 'e2cm', s0, c3a_err=1e-9), ft, {'C3a': S.FAIL}),
        'C3a law not finite': (setrow(fl, 'e2cm', s0, law_sig=np.nan), ft, {'C3a': S.FAIL}),
        'C3a law q negative': (setrow(fl, 'e2cm', s0, law_q=-0.1), ft, {'C3a': S.FAIL}),
        'C3a no e2cm flight entered': (fl[fl.flyer != 'e2cm'], ft[ft.flyer != 'e2cm'], {'C3a': S.FAIL, 'C0': S.FAIL}),
        'C2a window end equals run-up': (setrow(fl, 'vb', s0, t_cal_end=400), ft, {'C2a': S.FAIL}),
        'C2a window end equals entry': (setrow(fl, 'vb', s0, t_cal_end=450), ft, {'C2a': S.FAIL}),
        'C3a em barely moved': (setrow(fl, 'e2cm', s0, c3_move=5e-7), ft, {'C3a': S.FAIL}),
        'C3c e0p_def has a law': (setrow(fl, 'e0p_def', s0, law_present=1), ft, {'C3c': S.FAIL}),
        'C5a median just above 3': (fl.assign(e_first=3.05), ft, {'C5a': S.FAIL}),
        'C5b detection before the loss': (setrow(fl, 'vb', s0, t_loss=101, t_det=100), ft, {'C5b': S.FAIL}),
        'C5b two later events at the same time': (setrow(fl, 'vb', s0, t_regain=102), ft, {'C5b': S.FAIL}),
        'C5b run-up at the f8 start': (setrow(fl, 'vb', s0, t_runup=170), ft, {'C5b': S.FAIL}),
        'C5b entry before run-up': (setrow(fl, 'vb', s0, t_entry=400), ft, {'C5b': S.FAIL, 'C2a': S.FAIL}),
        'C3b e0cm filter moved': (setrow(fl, 'e0cm', s0, c3_move=1e-6), ft, {'C3b': S.FAIL}),
        'C3b e0cm law missing': (setrow(fl, 'e0cm', s0, law_present=0, law_sig=np.nan), ft, {'C3b': S.FAIL}),
        'C3c competitor has a law': (setrow(fl, 'vb', s0, law_present=1), ft, {'C3c': S.FAIL}),
        'C3c e0p has a law': (setrow(fl, 'e0p', s0, law_present=1), ft, {'C3c': S.FAIL}),
        'C4c override': (setrow(fl, 'vb', s0, cfg_sim_n=1), ft, {'C4c': S.FAIL}),
        'C4c mode': (setrow(fl, 'vb', s0, mode='truth'), ft, {'C4c': S.FAIL}),
        'C5a error at the loss': (fl.assign(e_first=3.5), ft, {'C5a': S.FAIL}),
        'C5b events not increasing': (setrow(fl, 'vb', s0, t_f8=420), ft, {'C5b': S.FAIL}),
        'C5b t_back out of range': (setrow(fl, 'vb', s0, t_back=171), ft, {'C5b': S.FAIL}),
        'C5b loops': (setrow(fl, 'vb', s0, n_loops=3), ft, {'C5b': S.FAIL}),
        'C5c L20 zero': (fl, ft.assign(L20=np.where((ft.flyer == 'vb') & (ft.seed == s0), 0.0, ft.L20)), {'C5c': S.FAIL}),
        'C5c censored': (fl, ft.assign(cen50=np.where((ft.flyer == 'vb') & (ft.seed == s0), 1, ft.cen50)), {'C5c': S.FAIL}),
        'C5c row missing': (fl, ft[~((ft.flyer == 'vb') & (ft.seed == s0))], {'C5c': S.FAIL}),
        'V1 vertical followed the law': (setrow(fl, 'e2cm', s0, v_err=1e-3), ft, {'V1': S.FAIL}),
        'V2 q_wz': (setrow(fl, 'iaer', s0, em_q_wz=1e-3), ft, {'V2': S.FAIL}),
        'V2 P39': (setrow(fl, 'iaer', s0, em_P39=1e-9), ft, {'V2': S.FAIL}),
        'V3 vertical law logged': (fl, ft.assign(law_v_sig=np.where(ft.flyer == 'e2cm', 1.0, np.nan)), {'V3': S.FAIL}),
        'V4 altitude error': (fl, ft.assign(alt_err=np.where((ft.flyer == 'vb') & (ft.seed == s0), 12.6, ft.alt_err)), {'V4': S.FAIL}),
        'W slow flight': (setrow(fl, 'vb', s0, wall=3601.0), ft, {'W': S.FAIL}),
    }
    for name, (f2, t2, want) in cases.items():
        rep = run(f2, t2)
        expect(name, rep, want, base)
        assert rep.verdict() == 'FAIL', name
    # boundaries just inside each limit stay PASS
    for name, f2, t2 in [('wall 3600', setrow(fl, 'vb', s0, wall=3600.0), ft), ('alt_err 12.5', fl, ft.assign(alt_err=12.5)),
                         ('e_first median 3', fl.assign(e_first=3.0), ft), ('cal_n 100', setrow(fl, 'e2cm', s0, cal_n=100), ft),
                         ('dm_err 1e-12', setrow(fl, 'e2cm', s0, dm_err=1e-12), ft),
                         ('L24 loss on a GNSS epoch, t_det = t_loss', setrow(fl, 'vb', s0, t_det=100), ft), ('c3_move 2e-6', setrow(fl, 'e2cm', s0, c3_move=2e-6), ft),
                         ('fallback with t_back anywhere', setrow(setrow(fl, 'vb', s0, fallback=1), 'vb', s0, t_back=500), ft)]:
        assert run(f2, t2).verdict() == 'PASS', name
    # the non-entry of a flight leaves the other checks on the rest unchanged and is listed with its class
    rep = run(setrow(fl, 'vbt', s0, entered=0, nonentry_class='ended_early', last_event='t_det', e_first=1.0), ft.iloc[:0])
    assert 'ended_early' in rep.get('C1b')[2] and 'vbt/92701' in rep.get('C1b')[2]
    # P in 5f: logged only, never a FAIL
    d2 = two_d(ft, ratio=5.0)
    rp = run(fl, ft, d2)
    assert status(rp, 'P') == S.LOGGED and rp.verdict() == 'PASS'
    # ---------------- 5g ----------------
    fg, tg = clean('s5g')
    d2 = two_d(tg)
    base = run(fg, tg, d2)
    assert base.verdict() == 'PASS', [r for r in base.rows if r[1] in (S.FAIL, S.NOT_EVAL)]
    assert run(fg, tg, None).verdict() == 'INCOMPLETE' and status(run(fg, tg, None), 'P') == S.NOT_EVAL
    sg = 92700
    nonent = dict(entered=0, nonentry_class='not_regained', last_event='t_det')
    gcases = {
        'C1c e2cm non-entry': (setrow(fg, 'e2cm', sg, **nonent), tg[~((tg.flyer == 'e2cm') & (tg.seed == sg))], {'C1c': S.FAIL}),
        'C1c e0cm non-entry': (setrow(fg, 'e0cm', sg, **nonent), tg[~((tg.flyer == 'e0cm') & (tg.seed == sg))], {'C1c': S.FAIL}),
        'C1c three competitor non-entries': (setrow(setrow(setrow(fg, 'vb', sg, **nonent), 'iaer', sg, **nonent), 'e0p', sg, **nonent),
                                             tg[~(tg.flyer.isin(['vb', 'iaer', 'e0p']) & (tg.seed == sg))], {'C1c': S.FAIL}),
        'C1d unknown': (setrow(fg, 'vb', sg, entered=0, nonentry_class='unknown'), tg[~((tg.flyer == 'vb') & (tg.seed == sg))], {'C1d': S.FAIL, 'C1a': S.FAIL}),
        'C2b two flights not ok': (setrow(setrow(fg, 'vb', sg, cal_ok=0, dm_err=np.nan), 'vb', 92701, cal_ok=0, dm_err=np.nan), tg, {'C2b': S.FAIL}),
        'D differs on the same commit': (setrow(setrow(fg, 'e2cm', sg, det=0, det_same_commit=1), 'e0cm', sg, det=1, det_same_commit=1), tg, {'D': S.FAIL}),
    }
    for name, (f2, t2, want) in gcases.items():
        rep = run(f2, t2, d2)
        expect(name, rep, want, base)
        assert rep.verdict() == 'FAIL', name
    # at the limits: two competitor non-entries, one flight not ok, are allowed
    two = setrow(setrow(fg, 'vb', sg, **nonent), 'iaer', sg, **nonent)
    rep = run(two, tg[~(tg.flyer.isin(['vb', 'iaer']) & (tg.seed == sg))], d2)
    assert status(rep, 'C1c') == S.PASS, rep.get('C1c')
    one = setrow(fg, 'vb', sg, cal_ok=0, dm_err=np.nan)
    assert status(run(one, tg, d2), 'C2b') == S.PASS
    # D: another commit is not evaluated and does not fail; the same commit and equal passes
    dd = fg.copy()
    dd.loc[dd.seed.isin(F5F) & (dd.flyer.isin(S.FLYERS)), ['det', 'det_same_commit']] = [1, 0]
    rep = run(dd, tg, d2)
    assert status(rep, 'D') == S.NOT_EVAL and rep.verdict() == 'PASS'
    dd.loc[:, 'det_same_commit'] = np.where(dd.det.notna(), 1, np.nan)
    assert status(run(dd, tg, d2), 'D') == S.PASS
    # P: the band at W 20 (just inside and outside, both sides), paired count, dref, the W 50 value outside is not a FAIL
    for ratio, want in [(3.0, S.PASS), (3.01, S.FAIL), (1 / 3, S.PASS), (1 / 3.01, S.FAIL), (0.5, S.PASS)]:
        r = run(fg, tg, two_d(tg, ratio=ratio))
        assert status(r, 'P') == want, (ratio, r.get('P')[2])
    r = run(fg, tg, two_d(tg).assign(L50=lambda d: d.L50 * 10))
    assert status(r, 'P') == S.PASS and 'W 50 outside band' in r.get('P')[2]
    drop = tuple((sd, 'vb') for sd in F5G[:3])                      # 12 paired of 15 < 13: not evaluable
    r = run(fg, tg, two_d(tg, drop=drop))
    assert status(r, 'P') == S.FAIL and 'not evaluable' in r.get('P')[2]
    drop = tuple((sd, 'vb') for sd in F5G[:2])                      # 13 paired: evaluable
    assert status(run(fg, tg, two_d(tg, drop=drop)), 'P') == S.PASS
    r = run(fg, tg.assign(dref=0), d2)
    assert status(r, 'P') == S.FAIL
    # one flyer's own ratio, per flyer: a single flyer outside fails and is named
    tb = tg.assign(L20=np.where(tg.flyer == 'iaert', tg.L20 * 4, tg.L20))
    r = run(fg, tb, d2)
    assert status(r, 'P') == S.FAIL and 'iaert' in r.get('P')[2]
    # the e0p / e0p_def ratio is logged, never banded
    tc = tg.assign(L20=np.where(tg.flyer.isin(['e0p', 'e0p_def']), tg.L20 * 9, tg.L20))
    r = run(fg, tc, d2)
    assert status(r, 'P') == S.PASS and r.verdict() == 'PASS'
    # N is a number with the RN reference next to it
    assert 'reference' in base.get('N')[2]
    # ---------------- S6 (S6_criteria.md Sections 2-3) ----------------
    f6, t6 = clean('s6')
    assert len(f6) == 600 and len(S.flyers_for('s6')) == 10 and S.EXPECTED_SEEDS['s6'] == 60 and len(set(F6)) == 60
    b6 = run(f6, t6)
    assert b6.verdict() == 'PASS', [r for r in b6.rows if r[1] in (S.FAIL, S.NOT_EVAL)]
    assert status(b6, 'A') == S.PASS and status(b6, 'P') == S.NOT_EVAL and status(b6, 'D') == S.NOT_EVAL
    assert run(f6, t6, green=False).verdict() == 'INCOMPLETE'
    # the 5f / 5g sets stay the eight flyers: no check A row, no iaer100 in their lists
    assert 'A' not in [r[0] for r in base.rows] and S.flyers_for('s5g') == S.FLYERS and 'iaer100' not in S.flyers_for('s5f')
    assert S.flyers_for('s6') == S.FLYERS[:4] + ('iaer100', 'iaert100') + S.FLYERS[4:]
    q = F6[7]
    nonent6 = dict(entered=0, nonentry_class='not_regained', last_event='t_det')

    def drop6(fl_, ft_, flyers, seed):
        return ft_[~(ft_.flyer.isin(flyers) & (ft_.seed == seed))]
    c6 = {
        'C0 seeds missing': (f6[f6.seed != F6[0]], t6, {'C0': S.FAIL}),
        'C0 iaer100 missing': (f6[f6.flyer != 'iaer100'], t6, {'C0': S.FAIL, 'C2b': S.FAIL, 'A': S.FAIL}),
        'C1c e0cm non-entry': (setrow(f6, 'e0cm', q, **nonent6), drop6(f6, t6, ['e0cm'], q), {'C1c': S.FAIL}),
        'iaer100 no law': (setrow(f6, 'iaer100', q, law_present=1), t6, {'C3c': S.FAIL}),
        'W slow iaert100': (setrow(f6, 'iaert100', q, wall=3601.0), t6, {'W': S.FAIL}),
    }
    for name, (f2, t2, want) in c6.items():
        rep = run(f2, t2)
        expect(name, rep, want, b6)
        assert rep.verdict() == 'FAIL', name
    # C1c: <= 6 non-entries of the other 8 flyers stay PASS (on distinct seeds so the envelope rule does not fire), 7 FAIL
    def nonents(n):
        fx_, tx_ = f6, t6
        for i in range(n):
            sd_ = F6[3 * i]
            fn_ = ('vb', 'vbt', 'iaer', 'iaert', 'iaer100', 'iaert100', 'e0p')[i]      # spread, so C2b (56 of 60 ok) is not the check that trips
            fx_ = setrow(fx_, fn_, sd_, **nonent6)
            tx_ = drop6(fx_, tx_, [fn_], sd_)
        return fx_, tx_
    r6 = run(*nonents(6))
    assert status(r6, 'C1c') == S.PASS and r6.verdict() == 'PASS', r6.get('C1c')[2]
    r7 = run(*nonents(7))
    assert status(r7, 'C1c') == S.FAIL
    # envelope rule: all non-entries on one seed and >= 4 flyers fail there -> STOP (C1e FAIL) although C1c holds; 3 flyers do not fire it
    f4, t4 = f6, t6
    for fn in ('vb', 'vbt', 'iaer', 'iaert'):
        f4 = setrow(f4, fn, q, **nonent6)
        t4 = drop6(f4, t4, [fn], q)
    r4 = run(f4, t4)
    assert status(r4, 'C1c') == S.PASS and status(r4, 'C1e') == S.FAIL and str(q) in r4.get('C1e')[2] and r4.verdict() == 'FAIL'
    f3, t3 = f6, t6
    for fn in ('vb', 'vbt', 'iaer'):
        f3 = setrow(f3, fn, q, **nonent6)
        t3 = drop6(f3, t3, [fn], q)
    assert status(run(f3, t3), 'C1e') == S.PASS
    # C2b: 56 of 60 per calibrating flyer
    def notok(fn, n):
        fx_ = f6
        for sd_ in F6[:n]:
            fx_ = setrow(fx_, fn, sd_, cal_ok=0, dm_err=np.nan)
        return fx_
    assert status(run(notok('iaert100', 4), t6), 'C2b') == S.PASS
    assert status(run(notok('iaert100', 5), t6), 'C2b') == S.FAIL
    # the six twinned medians are logged, never banded
    rp6 = run(f6, t6, two_d(t6, ratio=50.0))
    assert status(rp6, 'P') == S.LOGGED and rp6.verdict() == 'PASS'
    # ---- check A: the settings of the akf flyers as logged at build ----
    def seta(fl_, flyer, seed=q, **kw):
        return setrow(fl_, flyer, seed, **kw)
    a_cases = {
        'iaer100 N = 20 (the planted wrong N)': seta(f6, 'iaer100', akf_N_am=20, akf_N_b=20, akf_N_g=20, akf_Nu_am=20, akf_Nu_b=20, akf_Nu_g=20),
        'iaer100 N = 50': seta(f6, 'iaer100', akf_N_am=50, akf_N_b=50, akf_N_g=50),
        'iaer100 one group 99': seta(f6, 'iaer100', akf_N_g=99),
        'iaer100 window in the state is 20 while the setting says 100': seta(f6, 'iaer100', akf_Nu_b=20),
        'iaert100 read in epochs (N = 100)': seta(f6, 'iaert100', akf_N_am=100, akf_N_b=100, akf_N_g=100),
        'iaert100 read with the iaert window (20 s)': seta(f6, 'iaert100', akf_N_am=4000, akf_N_b=200, akf_N_g=100),
        'iaert100 baro group in epochs of 1 step': seta(f6, 'iaert100', akf_N_b=20000),
        'iaert100 rho changed': seta(f6, 'iaert100', akf_rho_g=0.5),
        'iaer100 rho scaled by akf_memory': seta(f6, 'iaer100', akf_rho_g=1 - (1 - RHO) / 5),
        'iaer N changed': seta(f6, 'iaer', akf_N_am=100, akf_N_b=100, akf_N_g=100),
        'iaert N changed': seta(f6, 'iaert', akf_N_am=20000, akf_N_b=1000, akf_N_g=500),
        'vb rho changed': seta(f6, 'vb', akf_rho_am=0.9),
        'vbt n_iter changed': seta(f6, 'vbt', akf_n_iter=1),
        'vb alpha0 changed': seta(f6, 'vb', akf_alpha0=2),
        'settings not logged': seta(f6, 'iaer100', akf_N_am=np.nan, akf_N_b=np.nan, akf_N_g=np.nan, akf_Nu_am=np.nan, akf_Nu_b=np.nan, akf_Nu_g=np.nan),
        'dt not logged': seta(f6, 'iaert100', akf_dt=np.nan),
    }
    for name, f2 in a_cases.items():
        rep = run(f2, t6)
        assert status(rep, 'A') == S.FAIL and rep.verdict() == 'FAIL', (name, rep.get('A')[2])
        assert 'iaer' in rep.get('A')[2] or 'vb' in rep.get('A')[2], name
        expect(name, rep, {'A': S.FAIL}, b6)
    # an akf column on a flyer without akf settings is not read; a non-akf flyer with settings logged does not break A
    assert status(run(seta(f6, 'e2cm', akf_N_am=7), t6), 'A') == S.PASS
    # a different dt is read from the row itself (the seconds reading follows the logged step)
    d2 = 0.01
    alt = seta(f6, 'iaert100', akf_dt=d2, akf_N_am=10000, akf_N_b=500, akf_N_g=250, akf_rho_am=RHO ** (d2 / 0.1), akf_rho_b=RHO ** (BE * d2 / 0.1),
               akf_rho_g=RHO ** (GE * d2 / 0.1), akf_Nu_am=10000, akf_Nu_b=500, akf_Nu_g=250)
    assert status(run(alt, t6), 'A') == S.PASS
    # an unknown tag fails loudly
    try:
        run(f6.assign(tag='s7'), t6)
        raise RuntimeError('unknown tag accepted')
    except AssertionError:
        pass
    # the CLI path: CSVs in, exit code out
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        fl.to_csv(os.path.join(td, 'a_flights.csv'), index=False)
        ft.to_csv(os.path.join(td, 'a_features.csv'), index=False)
        with contextlib.redirect_stdout(io.StringIO()):
            assert S.main([os.path.join(td, 'a_flights.csv'), os.path.join(td, 'a_features.csv'), '--tests-green']) == 0
            assert S.main([os.path.join(td, 'a_flights.csv'), os.path.join(td, 'a_features.csv')]) == 2
            setrow(fl, 'vb', s0, wall=4000.0).to_csv(os.path.join(td, 'b_flights.csv'), index=False)
            assert S.main([os.path.join(td, 'b_flights.csv'), os.path.join(td, 'a_features.csv'), '--tests-green']) == 1
    print('s5_eval planted tests: PASS')


if __name__ == '__main__':
    main()
