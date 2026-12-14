"""Planted-table tests of the stage evaluators (CLAUDE.md rule 6): lh_eval, ks_eval, br_eval, os_eval, yd_eval,
dm_eval. Every flyer's L* is a planted multiple of one per-segment base with small noise; the stop distances are
L* x c / 4 with no danger, so the fair stop recovers L*. Expected labels follow from the planted multiples.
Run: python -I experiments/ml/test_evaluators.py"""
import contextlib
import io
import os
import sys
import tempfile

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import br_eval  # noqa: E402
import dm_eval  # noqa: E402
import ks_eval  # noqa: E402
import lh_eval  # noqa: E402
import os_eval  # noqa: E402
import rn_eval  # noqa: E402
import rn_sweep_eval  # noqa: E402
import cf_eval  # noqa: E402
import yd_eval  # noqa: E402
from ap_predict import COMP  # noqa: E402

MULT = {'e0p': 0.5, 'iaer': 1.0, 'iaert': 1.0, 'vb': 1.0, 'vbt': 1.0, 'e2o': 1.3, 'e2c': 1.35, 'e2k8': 1.0,
        'e2k4': 1.3, 'e2cf': 1.6, 'e2k1': 1.8, 'e2b1': 2.2, 'e2b2': 2.0, 'e2b8': 1.2, 'e2od': 1.8, 'e2ow': 1.0,
        'e2oi': 1.9, 'e2oy': 1.4, 'e2bc': 2.2, 'e2cm': 2.0, 'e2c60': 1.5, 'e2cm20': 1.6,
        'e0cm': 1.4, 'e0p60': 0.6, 'iaer60': 1.2, 'iaert60': 1.2, 'vb60': 1.2, 'vbt60': 1.2, 'e2o60': 1.5,
        'iaer60m05': 1.1, 'iaert60m05': 1.1, 'vb60m05': 1.1, 'vbt60m05': 1.1,
        'iaer60m2': 1.25, 'iaert60m2': 1.25, 'vb60m2': 1.25, 'vbt60m2': 1.25,
        'e0pq5': 0.55, 'e0p60q5': 0.65, 'e0cmq5': 1.3,
        'iaerq5': 1.05, 'iaertq5': 1.05, 'vbq5': 1.05, 'vbtq5': 1.05,
        'iaer60q5': 1.15, 'iaert60q5': 1.15, 'vb60q5': 1.15, 'vbt60q5': 1.15}


def rn_files(d, td, name):
    """RN's tables as summaryrn writes them: NM flyers in <name>, each extra set's flyers (names without the suffix)
    in lh_features_<set>.csv next to it."""
    f = os.path.join(td, name)
    taken = np.zeros(len(d), bool)
    for st, (suf, fl) in rn_eval.EXTRA_SETS.items():   # by full name: e2c60 is an NM-table flyer, not e2c on our path
        k = d.flyer.isin([x + suf for x in fl]).to_numpy()
        dw = d[k].copy()
        dw['flyer'] = dw.flyer.str[:-len(suf)]
        dw.to_csv(os.path.join(td, f'lh_features_{st}.csv'), index=False)
        taken |= k
    d[~taken].to_csv(f, index=False)
    return f


def planted(n=60, seed=5, drop=()):
    rng = np.random.default_rng(seed)
    cls = np.array(['light', 'moderate', 'strong'])[np.arange(n) % 3]
    rows = []
    for i in range(n):
        base = np.exp(4.5 + 0.4 * rng.standard_normal())
        for f, m in MULT.items():
            if (f, i) in drop:
                continue
            r = {'seed': 92651 + i, 'flyer': f, 'cls': cls[i], 'vib': 'vrlo'}
            L = base * m * np.exp(0.03 * rng.standard_normal())
            for W, s in ((20, 0.5), (50, 1.0), (100, 1.6), (200, 2.5)):
                r[f'L{W}'] = s * L
                r[f'cen{W}'] = 0
                for j in range(1, len(lh_eval.CF) + 1):
                    r[f'ds{W}_{j}'] = s * L * lh_eval.CF[j - 1] / 4
                    r[f'dg{W}_{j}'] = 0
            r['nees60'] = rng.chisquare(2)
            r['dref'] = 0
            rows.append(r)
    return pd.DataFrame(rows)


def quiet(fn, *a, **k):
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        out = fn(*a, **k)
    return out, buf.getvalue()


def main():
    d = planted()
    with tempfile.TemporaryDirectory() as td:
        f = os.path.join(td, 'lh.csv')
        d.to_csv(f, index=False)
        # LH: E2 v2 (1.3x every competitor but E0) beats all at W 100 / 200
        seeds, cls, res = lh_eval.evaluate(d, reps=2)
        out, txt = quiet(lh_eval.report, seeds, cls, res)
        assert out['labels'][200]['all'] and out['labels'][100]['all'], 'LH: beats ALL expected'
        assert 'E2 v2 / each' in txt and 'LH decision' in txt
        # the same with another flyer passed as a parameter, and no module state left behind
        seeds2, cls2, res2 = lh_eval.evaluate(d, reps=2, ours='e2k1')
        _, txt2 = quiet(lh_eval.report, seeds2, cls2, res2, ours='e2k1', name='K1', decide=False)
        assert 'K1 / each' in txt2 and 'LH decision' not in txt2 and lh_eval.OURS == 'e2o'
        # KS: 8 -> 4 -> 2 % rising (H-con), 1 % still above 2 % (still rising)
        (hcon, turn, adm), _ = quiet(ks_eval.main, f)
        assert hcon and turn == 'still rising at 1 %', (hcon, turn)
        # BR: e2b1 / e2k1 = 2.2 / 1.8 = 1.22 -> B-gain; safe (no danger); beats all
        (gain, safe, alll), txt = quiet(br_eval.main, f)
        assert gain and safe and alll and 'drop 0' in txt, (gain, safe, alll)
        # BR with e2b1 missing on 25 segments where e2k1 entered: counted as failures -> B-gain fails
        db = planted(drop={('e2b1', i) for i in range(25)})
        fb = os.path.join(td, 'lhb.csv')
        db.to_csv(fb, index=False)
        (gain_b, _, _), _ = quiet(br_eval.main, fb)
        assert not gain_b, 'BR: missing e2b1 flights must count as failures'
        # BR refuses mixed distance references
        dm_ = d.copy()
        dm_.loc[dm_.flyer == 'e2b1', 'dref'] = 1
        fm = os.path.join(td, 'lhm.csv')
        dm_.to_csv(fm, index=False)
        try:
            quiet(br_eval.main, fm)
            raise AssertionError('BR: mixed dref must be refused')
        except AssertionError as e:
            assert 'distance references' in str(e), e
        # OS: O-drag 1.8 / 1.3 carries most of O-init's 1.9 / 1.3 gain -> DRAG
        lab, _ = quiet(os_eval.main, f)
        assert lab[(200, 'strong')] == 'DRAG', lab[(200, 'strong')]
        # YD: e2cf / e2c = 1.19 >= 1.10 and e2cf / e2o = 1.23 >= 1.15 -> SIG
        (sig, mis), _ = quiet(yd_eval.main, f)
        assert sig and not mis
        # DM: e2c / e2o = 1.04 -> no G-gain; drag medians 1.0 -> G-drag PASS
        dc = os.path.join(td, 'dc.csv')
        pd.DataFrame({'form': ['M'] * 10, 'rx5': 1.0, 'ry5': 1.0, 'rx8': 1.0, 'ry8': 1.0}).to_csv(dc, index=False)
        (gd, gg, nl), _ = quiet(dm_eval.main, f, dc, 'e2c')
        assert gd and not gg and nl, (gd, gg, nl)
        # RN: e2bc (2.2) has the largest W 200 ratio among the safe, ahead-of-all candidates; claim matters (1.8 / 1.0);
        # e2bc / e2c = 1.63 -> BR; a set 1 % (1.8) beats the own claim (1.35) -> OWN-SHORT
        # revision 3: e2cm / e2c60 = 2.0 / 1.5 -> KM
        (ours, lab, claim, br, short, km, law, method, m60), _ = quiet(rn_eval.main, rn_files(d, td, 'lh_rn0.csv'), 2)
        # revision 7: OURS is e2cm (frozen), not e2bc although e2bc's ratio is larger
        # revision 11: CLAIM, BR, OWN-SHORT not evaluated (e2k1, e2k8, e2bc not flown; rows in the table are ignored)
        assert ours == 'e2cm' and claim is None and br is None and short is None and km and law and method and m60, \
            (ours, claim, br, short, km, law, method, m60)
        assert abs(lab['e2cm']['w200'] - 2.0 / 1.25) < 0.1, lab['e2cm']   # the smallest ratio: a tuned competitor (x 2)
        # ... with e2cm at 2.5 it stays OURS; with e2cm at e2c60's level (1.5, still above 1.25), KM is false
        for m, want_ours, want_km in ((2.5 / 2.0, 'e2cm', True), (1.5 / 2.0, 'e2cm', False)):
            dk = d.copy()
            cols = [c for c in dk.columns if c[:1] == 'L' or c.startswith('ds')]
            dk.loc[dk.flyer == 'e2cm', cols] *= m
            fk = rn_files(dk, td, 'lh_km.csv')
            (ours_k, _, _, _, _, km_k, _, _, _), _ = quiet(rn_eval.main, fk, 2)
            assert ours_k == want_ours and km_k == want_km, (m, ours_k, km_k)
        # revision 4: e0cm at e2cm's level -> LAW false -> no OURS; e2o below the competitors -> METHOD false (logged)
        # revision 5: e2o60 below the 60 m competitors -> METHOD60 false (logged); the 60 m competitors above every
        # candidate -> no OURS; revision 7: one tuned competitor (vbt, memory x 2) above e2cm -> no OURS
        for fl, m, want in (('e0cm', 2.0 / 1.4, 'law'), ('e2o', 0.8 / 1.3, 'method'), ('e2o60', 1.0 / 1.5, 'm60'),
                            (('iaer60', 'iaert60', 'vb60', 'vbt60'), 3.0 / 1.2, 'wide'),
                            ('vbt60m2', 2.6 / 1.25, 'tuned'), ('e0cm', 2.0 / 1.4, 'calm'),
                            ('e0cmq5', 2.0 / 1.3, 'law'),        # revision 10: LAW must also hold against e0cm at PX4's q
                            ('e0p60q5', 2.6 / 0.65, 'tuned'),    # ... and e0p at PX4's q is a competitor flight
                            ('vbtq5', 2.6 / 1.05, 'tuned')):     # revision 11: so is vbt at PX4's q (NM)
            dk = d.copy()
            cols = [c for c in dk.columns if c[:1] == 'L' or c.startswith('ds')]
            dk.loc[dk.flyer.isin([fl] if isinstance(fl, str) else fl), cols] *= m
            if want == 'calm':
                # revision 9: e0cm as accurate as e2cm (L* tie) but its own bound over-confident: its own-bound stop
                # (c = 1) and the next two scales end beyond the true exit -> LAW-SAFE true, LAW-ACC true -> LAW
                for W in (20, 50, 100, 200):
                    for j in range(lh_eval.I_C1 + 1, len(lh_eval.CF) + 1):
                        dk.loc[dk.flyer == 'e0cm', f'dg{W}_{j}'] = 1
            fk = rn_files(dk, td, 'lh_law.csv')
            (ours_k, _, _, _, _, _, law_k, method_k, m60_k), _ = quiet(rn_eval.main, fk, 2)
            if want == 'law':
                assert ours_k is None and not law_k and method_k and m60_k, (fl, ours_k, law_k, method_k, m60_k)
            elif want == 'tuned' and fl == 'e0p60q5':
                assert ours_k is None and law_k and method_k and not m60_k, (fl, ours_k, law_k, method_k, m60_k)
            elif want == 'tuned' and fl == 'vbtq5':
                assert ours_k is None and law_k and not method_k and m60_k, (fl, ours_k, law_k, method_k, m60_k)
            elif want == 'method':
                assert ours_k == 'e2cm' and law_k and not method_k and m60_k, (ours_k, law_k, method_k, m60_k)
            elif want == 'm60':
                assert ours_k == 'e2cm' and law_k and method_k and not m60_k, (ours_k, law_k, method_k, m60_k)
            elif want == 'tuned':
                assert ours_k is None and law_k and method_k and m60_k, (ours_k, law_k, method_k, m60_k)
            elif want == 'calm':
                assert ours_k == 'e2cm' and law_k and method_k and m60_k, (ours_k, law_k, method_k, m60_k)
            else:
                assert ours_k is None and law_k and method_k and not m60_k, (ours_k, law_k, method_k, m60_k)
        # RN sweep (ours = e2cm since revision 3): e2cm 2.0x vbt at every value -> ROBUST; at 0.05 m/s^2 e2cm
        # over-confident (nees x 20) -> out of BAND.
        # NEES set to chi-square(2)'s median (rho = 1) so HONEST does not hang on the random draws
        dh = d.copy()
        dh['nees60'] = rn_sweep_eval.rn_eval.NEES_MEDIAN_2DOF
        f = os.path.join(td, 'lh_rn.csv')
        dh.to_csv(f, index=False)
        for v in rn_sweep_eval.VALUES:
            dv = dh[dh.flyer.isin([rn_sweep_eval.OURS, 'vbt'])].copy()
            if v == 0.05:
                dv.loc[dv.flyer == rn_sweep_eval.OURS, 'nees60'] *= 20
            dv.to_csv(os.path.join(td, f'lh_features_rn{round(100 * v):03d}.csv'), index=False)
        (robust, band, admit, _, stop), _ = quiet(rn_sweep_eval.main, f, td, 2)
        assert robust and not stop and 0.05 not in band and len(band) == len(rn_sweep_eval.VALUES), (robust, band)
        assert set(admit) == {'1 %', '2 %', '4 %', '8 %', 'own', 'own KM'}, admit
        # ... and with ours behind vbt at one value (0.5x) -> not ROBUST
        dv = dh[dh.flyer.isin([rn_sweep_eval.OURS, 'vbt'])].copy()
        cols = [c for c in dv.columns if c[:1] == 'L' or c.startswith('ds')]
        dv.loc[dv.flyer == rn_sweep_eval.OURS, cols] *= 0.5 / MULT[rn_sweep_eval.OURS]
        dv.to_csv(os.path.join(td, 'lh_features_rn100.csv'), index=False)
        (robust2, _, _, _, _), _ = quiet(rn_sweep_eval.main, f, td, 2)
        assert not robust2, 'RN sweep: ours behind vbt at one value must break ROBUST'
        # ... and with ours over-confident at PX4's value (the main file) -> STOP
        dh.loc[dh.flyer == rn_sweep_eval.OURS, 'nees60'] *= 20
        dh.to_csv(f, index=False)
        (_, _, _, _, stop3), _ = quiet(rn_sweep_eval.main, f, td, 2)
        assert stop3, 'RN sweep: PX4 value outside BAND must STOP'
    # CF: V0 off by 40 % on 1 in 3 strong flights claiming 2 %; V2 same fits, honest claims (fails C-acc); V3 right
    # drag on all but 1 of 20 strong flights, honest claims (passes) -> choice V3; V1 like V0
    rows = []
    rng = np.random.default_rng(3)
    for i in range(60):
        cls = ('light', 'moderate', 'strong')[i % 3]
        off = cls == 'strong' and i % 9 == 2
        e0 = 0.4 if off else abs(rng.normal(0, 0.03))
        for v, e, s in (('V0', e0, 0.02), ('V1', e0, 0.02), ('V2', e0, max(e0, 0.02)),
                        ('V3', 0.4 if (off and i == 2) else abs(rng.normal(0, 0.03)), 0.05)):
            s3 = 0.25 if (v == 'V3' and e >= 0.3) else s
            rows.append(dict(seed=92651 + i, cls=cls, variant=v, form='L', rx5=1 + e, ry5=1, rx8=1 + e, ry8=1,
                             sx=s3, sy=s3, ok=1))
    with tempfile.TemporaryDirectory() as td:
        fc = os.path.join(td, 'cf.csv')
        pd.DataFrame(rows).to_csv(fc, index=False)
        (choice, res, _), _ = quiet(cf_eval.main, fc)
        assert choice == 'V3' and not res['V1']['pass'] and not res['V2']['acc'] and res['V2']['honest'], (choice, res)
    # RN revision 6: the bootstrap by wind day. 10 days x 10 identical segments: the day-drawn CI is wider than the
    # i.i.d. one (which treats 100 copies as 100 independent segments); one group per segment gives the i.i.d. width
    from ap_predict import boot_ratio, cluster_draw, group_index
    rng = np.random.default_rng(4)
    a = np.repeat(np.exp(rng.normal(0, 0.5, 10)), 10)
    b = np.ones(100)
    days = np.repeat(np.arange(10), 10)
    r_iid, r_day = boot_ratio(a, b), boot_ratio(a, b, groups=days)
    assert r_day[2] - r_day[1] > 2 * (r_iid[2] - r_iid[1]), (r_iid, r_day)
    assert np.allclose(boot_ratio(a, b, groups=np.arange(100))[1:], r_iid[1:], rtol=0.15)
    k = cluster_draw(np.random.default_rng(0), 100, group_index(days))
    assert all(np.isin(np.flatnonzero(days == days[i]), k).all() for i in k), 'a drawn day must come whole'
    l_iid, l_day = os_eval.hl(a, b), os_eval.hl(a, b, groups=days)
    assert l_day[2] - l_day[1] > 2 * (l_iid[2] - l_iid[1]), (l_iid, l_day)
    G = rn_eval.day_groups()
    assert len(G) == 150 and len(set(G.values())) == 88, (len(G), len(set(G.values())))
    # E2 theory script (E2_theory.md): runs on a planted table (e2cm 2.0, e0cm 1.4; law_q planted) and returns P1-P5
    import e2_theory_eval
    dq = planted()
    dq['law_q'] = np.where(dq.flyer == 'e2cm', 0.02, np.nan)
    with tempfile.TemporaryDirectory() as td:
        fq = os.path.join(td, 'lh_q.csv')
        dq.to_csv(fq, index=False)
        pq, _ = quiet(e2_theory_eval.main, fq, 2)
        assert set(pq) == {'P1', 'P2', 'P3', 'P4', 'P5'} and not pq['P1'], pq   # 2.0 / 1.4 = 1.43 is outside P1's band
    print('test_evaluators: pass')


if __name__ == '__main__':
    main()
