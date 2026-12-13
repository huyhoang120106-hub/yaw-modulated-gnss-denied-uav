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
F5G = (92651, 92663, 92675, 92688, 92700, 92701, 92713, 92725, 92738, 92702, 92751, 92763, 92775, 92788, 92800)
COLS = ['tag', 'seed', 'flyer', 'exists', 'readable', 'log_finite', 'regained', 'entered', 'nonentry_class', 'last_event', 'out', 'mode',
        'cfg_sim_n', 'commit', 'wall', 't_loss', 't_det', 't_regain', 't_back', 't_f8', 't_runup', 't_cal_end', 't_entry', 'fallback',
        'n_loops', 'cal_present', 'cal_ok', 'cal_n', 'dm_err', 'law_present', 'law_sig', 'law_T', 'law_q', 'n_law_id', 'n_law_app',
        'em_sig_h', 'em_tau_h', 'em_q_wbar', 'em_sig_v', 'em_tau_v', 'em_q_wz', 'em_P39', 'em0_sig_h', 'em0_tau_h', 'em0_q_wbar',
        'em0_sig_v', 'em0_tau_v', 'c3a_err', 'c3_move', 'v_err', 'e_first', 'e_entry', 'frac_sat', 'frac_clamp', 'tilt_max', 'det',
        'det_same_commit']
FEAT = ['seed', 'flyer', 'cls', 'vib', 'L20', 'L50', 'cen20', 'cen50', 'alt_err', 'nees60', 'nees3_60', 'dref', 'law_v_sig', 'law_v_T',
        'law_v_q', 'dg20_6', 'dg50_6', 'ds20_6']


def clean(tag):
    seeds = F5F if tag == 's5f' else F5G
    fl, ft = [], []
    for sd in seeds:
        for f in S.FLYERS:
            cal = f in S.CALIBRATING
            r = dict.fromkeys(COLS, np.nan)
            r.update(tag=tag, seed=sd, flyer=f, exists=1, readable=1, log_finite=1, regained=1, entered=1, nonentry_class='',
                     last_event='t_entry', out=0, mode='flyer', cfg_sim_n=0, commit='abc', wall=100.0, t_loss=100, t_det=102, t_regain=140,
                     t_back=145, t_f8=170, t_runup=400, t_cal_end=410, t_entry=450, fallback=0, n_loops=4, cal_present=int(cal),
                     cal_ok=1 if cal else np.nan, cal_n=150 if cal else np.nan, dm_err=0.0 if cal else np.nan, law_present=int(f in ('e2cm', 'e0cm')),
                     n_law_id=3 if f in ('e2cm', 'e0cm') else 0, n_law_app=3 if f == 'e2cm' else 0, c3_move=0.0, e_first=1.0, e_entry=2.0,
                     frac_sat=0.1, frac_clamp=0.2, tilt_max=0.3)
            if f in ('e2cm', 'e0cm'):
                r.update(law_sig=1.5, law_T=20, law_q=0.05)
            if f == 'e2cm':
                r.update(c3a_err=0.0, c3_move=0.5)
            if f not in ('e0p', 'e0p_def'):
                r.update(em_q_wz=0.0, em_P39=0.0, v_err=0.0)
            fl.append(r)
            ft.append(dict.fromkeys(FEAT, np.nan) | dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0 * (1 + 0.01 * (sd % 7)), L50=200.0,
                                                      cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1, dg20_6=0.0, dg50_6=0.0, ds20_6=40.0))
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
        'C5b two events at the same time': (setrow(fl, 'vb', s0, t_det=100), ft, {'C5b': S.FAIL}),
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
                         ('dm_err 1e-12', setrow(fl, 'e2cm', s0, dm_err=1e-12), ft), ('c3_move 2e-6', setrow(fl, 'e2cm', s0, c3_move=2e-6), ft),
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
