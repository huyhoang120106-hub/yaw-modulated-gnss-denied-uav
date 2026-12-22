"""Planted tests of the S7b / v5 additions (analysis/staged/env/S78_criteria.md Section 13): s78_eval.py --version v5 and s7b_merge.py. Synthetic tables only
(seed ids here are not flight seeds beyond the S7 block the mechanics guard demands); no S7b data is read.
The v3 default must stay byte-identical: the last block reproduces analysis/staged/env/S7_calib.json from the old S7 tables when they are on disk (local only; skipped in CI).
Run: python3 -I experiments/ml/test_s7b.py"""
import contextlib
import hashlib
import io
import json
import os
import sys
import tempfile

import numpy as np
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import s78_eval as S  # noqa: E402
import s7b_merge as M  # noqa: E402

FAILS = []
CF = S.CF
O5, A5 = S.OURS5, S.ABL5
FL10 = S.VERSIONS['v5']['flyers']
PXF = tuple(S.FAMILIES['PX4'])


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


def raises(exc, fn):
    try:
        fn()
    except exc:
        return True
    except Exception as e:
        print('   unexpected', type(e).__name__, e)
        return False
    return False


def segments(n=600, base=94001, per_day=8, nsrc=3):
    i = np.arange(n)
    return pd.DataFrame(dict(seed=base + i, source=[f's{(j // per_day) % nsrc}' for j in i], day=[f'd{j // per_day}' for j in i],
                             **{'class': [['light', 'moderate', 'strong'][min(j * 3 // n, 2)] for j in i]}))


def planted_v5(n=600, base=94001):
    """-> (segments, flights, export, ref e2cm3 export) of the v5 S7 shape: 10 flyers x n seeds, every check met by construction (TEST ONLY values)."""
    seg = segments(n, base)
    rng = np.random.default_rng(12)
    fl, ft = [], []
    ds = {f'ds{w}_{j + 1}': 100.0 / c for w in S.WV for j, c in enumerate(CF)}
    dg = {f'dg{w}_{j + 1}': 1.0 if c < 2.0 else 0.0 for w in S.WV for j, c in enumerate(CF)}
    for sd in seg.seed:
        for f in FL10:
            law = f in (O5, A5)
            sig, T, q = 0.5 + 0.9 * rng.random(), 5 + 20 * rng.random(), 0.01 + 0.05 * rng.random()
            fl.append(dict(tag='s7', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, wall=130.0,
                           t_loss=100, t_det=102, t_regain=140, t_f8=170, t_runup=400, t_entry=450, n_loops=4, e_first=1.0,
                           law_present=int(law), law_sig=sig if law else np.nan, law_T=T if law else np.nan, law_q=q if law else np.nan,
                           n_law_app=3 if f == O5 else 0, c3a_err=0.0, c3_move=0.5 if f == O5 else 0.0, vel_fused=0 if f in PXF else 1,
                           v_first=0.1, v3_flag=int(law), v3_Tw=4.0 if law else np.nan, tilt_max=0.4))
            ft.append(dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0, L50=200.0, cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1, r95_0=5.0,
                           law_sig=sig if law else np.nan, law_T=T if law else np.nan, law_q=q if law else np.nan,
                           wh_n=2 + 3 * rng.random(), wh_e=1 + 4 * rng.random(), **ds, **dg))
    ref = pd.DataFrame([dict(seed=sd, flyer='e2cm3', **{k: v * 0.9 if k.startswith('ds') else v for k, v in {**ds, **dg}.items()}) for sd in seg.seed])
    return seg, pd.DataFrame(fl), pd.DataFrame(ft), ref


def setr(fl, flyer, seed, **kw):
    fl = fl.copy()
    k = (fl.flyer == flyer) & (fl.seed == seed)
    assert k.sum() == 1
    for a_, b_ in kw.items():
        fl.loc[k, a_] = b_
    return fl


def mech(fl, ft, seg, ref, green=True, version='v5'):
    rep = S.mechanics(fl, ft, seg, green, version=version, ref=ref)
    return S.mech_verdict(rep), {r[0]: r[1] for r in rep.rows}


# ---- 0 constants
import v5_eval as V5  # noqa: E402
check('v5 flyer set: e2cm5, e0cm5 + the 8 competitors; e2cm3 / e0cm3 are not in it',
      S.VERSIONS['v5']['flyers'] == ('e2cm5', 'e0cm5', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'))
check('v3 constants untouched: OURS e2cm3, ABL e0cm3, ALL_FLYERS 10, calib file S7_calib.json',
      S.OURS == 'e2cm3' and S.ABL == 'e0cm3' and len(S.ALL_FLYERS) == 10 and S.VERSIONS['v3']['calib'] == 'S7_calib.json' and S.VERSIONS['v5']['calib'] == 'S7_calib_v5.json')
check('M10 tilt limit equals the V5 evaluator one (pi / 2)', S.TILT_MAX == V5.TILT_MAX and S.BASE3 == V5.BASE3 and (S.OURS5, S.ABL5) == (V5.OURS, V5.ABL))
check('unknown version refused', raises(ValueError, lambda: S.vcfg('v4')))

# ---- 1 v5 mechanics on the planted 6000 rows
sg, fl, ft, ref = planted_v5()
v_, st_ = mech(fl, ft, sg, ref)
check('v5 mechanics: clean planted 6000 rows -> PASS, M0-M8, M8s, M10 all PASS',
      len(fl) == 6000 and v_ == 'PASS' and all(x == 'PASS' for x in st_.values()) and {'M0', 'M1', 'M2', 'M3', 'M4a', 'M4b', 'M5', 'M6', 'M7', 'M8', 'M8s', 'M10'} == set(st_), (v_, st_))
SD = int(sg.seed[5])
v_, st_ = mech(fl, ft, sg, ref, green=False)
check('v5 mechanics: M3 not confirmed -> INCOMPLETE', v_ == 'INCOMPLETE', (v_, st_))
v_, st_ = mech(fl, ft, sg, None)
check('v5 mechanics: no e2cm3 reference table -> M8s NOT_EVAL, verdict INCOMPLETE (never PASS)', v_ == 'INCOMPLETE' and st_['M8s'] != 'PASS', (v_, st_))
dcol = [k for k in ft.columns if k.startswith(('ds20_', 'ds50_'))]
same_w50 = ft.copy()
same_w50.loc[(same_w50.flyer == O5) & (same_w50.seed == SD), dcol] = ref[ref.seed == SD][dcol].to_numpy()    # the e2cm3 curve, bit for bit
check('fault: e2cm5 curve identical to the e2cm3 curve on ONE seed -> M8s FAIL (old code path ran)', mech(fl, same_w50, sg, ref)[1]['M8s'] == 'FAIL' and mech(fl, same_w50, sg, ref)[0] == 'FAIL')
diff50 = ft.copy()
diff50.loc[(diff50.flyer == O5) & (diff50.seed == SD), dcol] = ref[ref.seed == SD][dcol].to_numpy()
diff50.loc[(diff50.flyer == O5) & (diff50.seed == SD), 'ds50_3'] = 123.0
check('control: W 20 identical but one W 50 value differs -> the 80-number curve differs -> M8s PASS', mech(fl, diff50, sg, ref)[1]['M8s'] == 'PASS')
check('fault: the reference shares no seed with e2cm5 -> M8s FAIL', mech(fl, ft, sg, ref.assign(seed=ref.seed + 100000))[1]['M8s'] == 'FAIL')
check('fault: M10 tilt 1.7 rad (> pi / 2) on one e0cm5 flight -> M10 FAIL', mech(setr(fl, A5, SD, tilt_max=1.7), ft, sg, ref)[1]['M10'] == 'FAIL')
check('fault: M10 tilt NaN on one e2cm5 flight -> M10 FAIL (a missing value fails)', mech(setr(fl, O5, SD, tilt_max=np.nan), ft, sg, ref)[1]['M10'] == 'FAIL')
check('control: tilt exactly pi / 2 -> M10 PASS (<=)', mech(setr(fl, O5, SD, tilt_max=float(np.pi / 2)), ft, sg, ref)[1]['M10'] == 'PASS')
check('a large tilt of a competitor is not an M10 matter (the check covers the two strapdown flyers)', mech(setr(fl, 'vb2', SD, tilt_max=2.0), ft, sg, ref)[1]['M10'] == 'PASS')
v_, st_ = mech(fl.drop(columns=['tilt_max']), ft, sg, ref)
check('no tilt_max column -> M10 NOT_EVAL, INCOMPLETE', v_ == 'INCOMPLETE' and st_['M10'] != 'PASS', (v_, st_))
check('fault: e2cm3 flights in the v5 table -> FAIL (M0, the 10 flyers of v5 only)',
      mech(pd.concat([fl, fl[fl.flyer == O5].assign(flyer='e2cm3')], ignore_index=True), ft, sg, ref)[0] == 'FAIL')
check('fault: the v3 flyer set given to the v5 mechanics -> FAIL', mech(fl.assign(flyer=fl.flyer.replace({O5: 'e2cm3', A5: 'e0cm3'})), ft, sg, ref)[1]['M0'] == 'FAIL')
check('v3 flyer set on the v3 mechanics unchanged: the v5 table is not a v3 table (M0 FAIL)', mech(fl, ft, sg, ref, version='v3')[1]['M0'] == 'FAIL')
def law0(fl, ft, flyer, val, **kw):
    """flights + export with law_sig = val on (flyer, SD) (TEST ONLY)."""
    return setr(fl, flyer, SD, law_sig=val, **kw), ft.assign(law_sig=np.where((ft.flyer == flyer) & (ft.seed == SD), val, ft.law_sig))


check('Section 14: e0cm5 law_sig 0 -> PASS (M4a, M8)', mech(*law0(fl, ft, A5, 0.0), sg, ref)[0] == 'PASS')
check('Section 14: e2cm5 law_sig 0 (law applied, em = law) -> PASS, M4a and M8 PASS', mech(*law0(fl, ft, O5, 0.0), sg, ref)[0] == 'PASS')
_v, _s = mech(*law0(fl, ft, O5, -0.01), sg, ref)
check('Section 14: e2cm5 negative law_sig -> M4a and M8 FAIL', _s['M4a'] == 'FAIL' and _s['M8'] == 'FAIL', _s)
check('Section 14: e2cm5 law_sig 0 but never applied -> M4a FAIL', mech(*law0(fl, ft, O5, 0.0, n_law_app=0), sg, ref)[1]['M4a'] == 'FAIL')
check('Section 14: e2cm5 law_sig 0 with em != law -> M4a FAIL', mech(*law0(fl, ft, O5, 0.0, c3a_err=0.5), sg, ref)[1]['M4a'] == 'FAIL')
_r3 = lambda t: t.assign(flyer=t.flyer.replace({O5: 'e2cm3', A5: 'e0cm3'}))  # noqa: E731  the planted table as a v3 table
_g3 = mech(_r3(fl), _r3(ft), sg, None, version='v3')
_z3 = mech(*(_r3(t) for t in law0(fl, ft, O5, 0.0)), sg, None, version='v3')
check('Section 14: the v3 path is unchanged (clean PASS; e2cm3 on the sig = 0 bound still fails M4a and M8)', _g3[0] == 'PASS' and _z3[1]['M4a'] == 'FAIL' and _z3[1]['M8'] == 'FAIL', (_g3, _z3))
check('fault: e2cm5 law never applied -> M4a FAIL (law applied on OURS = e2cm5)', mech(setr(fl, O5, SD, n_law_app=0), ft, sg, ref)[1]['M4a'] == 'FAIL')
check('fault: v3 flag missing on e0cm5 -> M7 FAIL', mech(setr(fl, A5, SD, v3_flag=0), ft, sg, ref)[1]['M7'] == 'FAIL')
check('fault: vb2 without GNSS velocity -> M5 FAIL', mech(setr(fl, 'vb2', SD, vel_fused=0), ft, sg, ref)[1]['M5'] == 'FAIL')
check('the mechanics refuse seeds outside 94001-94600 (ValueError)', raises(ValueError, lambda: S.mechanics(fl, ft, sg.assign(seed=sg.seed + 1), True, version='v5', ref=ref)))

# ---- 2 v5 calibration and judgement on planted tables
def table(seg, flyers, rng_seed):
    rng = np.random.default_rng(rng_seed)
    n = len(seg)
    noise = np.exp(0.25 * rng.standard_normal(n))
    rows = []
    for f, sp in flyers.items():
        r = dict(seed=seg.seed.to_numpy(), flyer=f, cls='light')
        for W in S.WV:
            for i, c in enumerate(CF):
                r[f'ds{W}_{i + 1}'] = sp['D'] * noise * (W / 20) / c
                r[f'dg{W}_{i + 1}'] = (c < sp['cs'] - 1e-9).astype(float) if hasattr(sp['cs'], 'shape') else float(c < sp['cs'] - 1e-9) * np.ones(n)
        for k, v in sp.get('feat', {}).items():
            r[k] = v
        rows.append(pd.DataFrame(r))
    return pd.concat(rows, ignore_index=True)


def fl_v5(d_ours, base, seed):
    sg_ = segments(600, base)
    fl_ = {O5: dict(D=d_ours, cs=1.0), A5: dict(D=50.0, cs=1.0)}
    for v in ('iaer2', 'vb2', 'e0p'):
        fl_[v] = dict(D=50.0, cs=1.0)
    for v in ('iaert2', 'iaer1002', 'iaert1002', 'vbt2', 'e0p_def'):
        fl_[v] = dict(D=30.0, cs=1.0)
    return sg_, table(sg_, fl_, seed)


sg7p, t7p = fl_v5(60.0, 1000, 1)
cal5 = S.calibrate(t7p, sg7p, deff=1.0, version='v5')
check('v5 calibrate: file carries version v5 and e2cm5 / e0cm5, no e2cm3', cal5['version'] == 'v5' and O5 in cal5['flyers'] and A5 in cal5['flyers'] and 'e2cm3' not in cal5['flyers'], list(cal5['flyers']))
check('v5 calibrate: c of e2cm5 estimated from the data (1.0), regime frozen for e2cm5 and e0cm5 only (skipped here: no regime columns)', abs(cal5['flyers'][O5]['W20']['c'] - 1.0) < 1e-9 and set(cal5['regime']) == {O5, A5}, cal5['regime'])
check('v5 calibrate: chosen members are the stronger ones', cal5['chosen'] == {'IAE': 'iaer2', 'VB': 'vb2', 'PX4': 'e0p'}, cal5['chosen'])
cal5j = json.loads(json.dumps(cal5))
sg8p, t8p = fl_v5(60.0, 50000, 2)
txt5, res5 = S.judge(t8p, sg8p, cal5j)
check('v5 judge reads the version from the file: verdict WIN for e2cm5 60 m vs competitors 50 m; the report names e2cm5 and never e2cm3',
      res5['verdict'] == 'C1-EQ WIN' and 'e2cm5' in txt5 and 'e2cm3' not in txt5 and 'S4 ablation R_law = e2cm5 / e0cm5' in txt5, (res5['verdict'], txt5[:300]))
check('v5 judge: e2cm5 INFEASIBLE in the file -> CalibStop (the stop line is version aware)',
      raises(S.CalibStop, lambda: S.judge(t8p, sg8p, json.loads(json.dumps(S.calibrate(table(sg7p, {O5: dict(D=50.0, cs=9.0), A5: dict(D=50.0, cs=1.0), 'vb2': dict(D=50.0, cs=1.0)}, 3), sg7p, deff=1.0, version='v5'))))))
check('v5 production calibrate refuses a table holding e2cm3 / e0cm3 (the v3 10) and seeds outside 94001-94600',
      raises(ValueError, lambda: S.calibrate(t7p, sg7p, deff=1.0, production=True, version='v5')))
t_v3 = t7p.assign(flyer=t7p.flyer.replace({O5: 'e2cm3', A5: 'e0cm3'}))
sg_blk = segments(600, 94001)
t_blk = t7p.assign(seed=t7p.seed - 1000 + 94001)
try:
    S.calibrate(t_v3.assign(seed=t_v3.seed - 1000 + 94001), sg_blk, deff=1.0, production=True, version='v5')
    refused = False
except ValueError:
    refused = True
check('production v5 refuses the v3 flyer set on the S7 block', refused)
check('production v3 still refuses the v5 flyer set', raises(ValueError, lambda: S.calibrate(t_blk, sg_blk, deff=1.0, production=True, version='v3')))
cal3 = S.calibrate(t_v3, sg7p, deff=1.0)
check('v3 default: no version key (the frozen file format is unchanged), same as version="v3"',
      'version' not in cal3 and json.dumps(cal3, sort_keys=True) == json.dumps(S.calibrate(t_v3, sg7p, deff=1.0, version='v3'), sort_keys=True))
check('v5 and v3 calibrations of the same data (flyers renamed) agree except the version key and names',
      cal3['flyers']['e2cm3']['W20'] == cal5['flyers'][O5]['W20'] and cal3['x_max'] == cal5['x_max'] and cal3['margin'] == cal5['margin'])
check('calib report lists the v5 flyers', f' {O5}: c' in S.calib_report(cal5) and 'e2cm3:' not in S.calib_report(cal5))

# ---- 3 command line (v5)
with tempfile.TemporaryDirectory() as td:
    P = {k: os.path.join(td, k) for k in ('fl.csv', 'fl_bad.csv', 'ft.csv', 'ref.csv', 'seg.csv', 'cal.json', 'S7_calib.json', 'm.txt')}
    fl.to_csv(P['fl.csv'], index=False)
    setr(fl, A5, SD, tilt_max=1.7).to_csv(P['fl_bad.csv'], index=False)
    ft.to_csv(P['ft.csv'], index=False)
    ref.to_csv(P['ref.csv'], index=False)
    sg.to_csv(P['seg.csv'], index=False)
    base = ['--features', P['ft.csv'], '--segments', P['seg.csv']]

    def cli(*a_):
        with contextlib.redirect_stdout(io.StringIO()) as buf, contextlib.redirect_stderr(io.StringIO()):
            try:
                rc = S.main(list(a_))
            except SystemExit as e:
                rc = ('exit', e.code)
        return rc, buf.getvalue()
    rc, out = cli('mechanics', *base, '--flights', P['fl.csv'], '--tests-green', '--version', 'v5', '--ref-e2cm3', P['ref.csv'], '--out', P['m.txt'])
    check('CLI v5 mechanics clean: exit 0, M8s and M10 lines printed', rc == 0 and 'S7 MECHANICS PASS' in out and ' M8s ' in out and ' M10 ' in out, (rc, out[-300:]))
    rc, out = cli('mechanics', *base, '--flights', P['fl_bad.csv'], '--tests-green', '--version', 'v5', '--ref-e2cm3', P['ref.csv'], '--out', P['m.txt'])
    check('CLI v5 mechanics with the tilt fault: exit 1', rc == 1 and 'S7 MECHANICS FAIL' in out, (rc, out[-200:]))
    rc, out = cli('calibrate', *base, '--flights', P['fl_bad.csv'], '--tests-green', '--version', 'v5', '--ref-e2cm3', P['ref.csv'], '--out', P['cal.json'])
    check('CLI v5 calibrate with the tilt fault: exit 4, nothing written, message names S7_calib_v5.json', rc == 4 and not os.path.exists(P['cal.json']) and 'S7_calib_v5.json is NOT written' in out, (rc, out[-200:]))
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--tests-green', '--version', 'v5', '--out', P['cal.json'])
    check('CLI v5 calibrate without --ref-e2cm3: exit 4 (M8s INCOMPLETE), nothing written', rc == 4 and not os.path.exists(P['cal.json']), (rc, out[-200:]))
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--tests-green', '--version', 'v5', '--ref-e2cm3', P['ref.csv'], '--out', P['S7_calib.json'])
    check('CLI v5 calibrate refuses an --out named S7_calib.json (the frozen e2cm3 file), exit 2', rc == ('exit', 2) and not os.path.exists(P['S7_calib.json']), rc)
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--tests-green', '--version', 'v5', '--ref-e2cm3', P['ref.csv'], '--out', P['cal.json'])
    cj = json.load(open(P['cal.json'])) if os.path.exists(P['cal.json']) else {}
    check('CLI v5 calibrate clean: written with version v5, the sha256 printed, mechanics lines in the report', rc in (0, 3) and cj.get('version') == 'v5' and 'sha256' in out and 'M10' in out, (rc, out[-300:]))
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--tests-green', '--version', 'v5', '--ref-e2cm3', P['ref.csv'], '--out', P['cal.json'])
    check('CLI v5 calibrate never overwrites an existing freeze file (exit 2)', rc == ('exit', 2), rc)
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--tests-green')
    check('v3 calibrate without --out is refused (exit 2)', rc == ('exit', 2), rc)

# ---- 4 the merge
def mk_old(seeds):
    fl_ = [dict(tag='s7', seed=s, flyer=f, entered='1', tilt_max='0.30', note=' 0.10') for s in seeds for f in ('e2cm3', 'e0cm3') + S.COMPETITORS]
    ft_ = [dict(seed=str(s), flyer=f, cls='light', ds20_1='1.50', dg20_1='0', ds50_1='2.5') for s in seeds for f in ('e2cm3', 'e0cm3') + S.COMPETITORS]
    return pd.DataFrame(fl_).astype(str), pd.DataFrame(ft_).astype(str)


def mk_new(seeds):
    fl_ = [dict(tag='s7', seed=s, flyer=f, entered='1', tilt_max='0.50', note='') for s in seeds for f in (O5, A5)]
    ft_ = [dict(seed=str(s), flyer=f, cls='light', ds20_1='9.0', dg20_1='0', ds50_1='7') for s in seeds for f in (O5, A5)]
    return pd.DataFrame(fl_).astype(str), pd.DataFrame(ft_).astype(str)


SEEDS = list(range(5000, 5012))
of, ox = mk_old(SEEDS)
nf, nx = mk_new(SEEDS)
r = M.merge(of, ox, nf, nx, SEEDS)
check('merge clean: 12 seeds x 10 flyers = 120 flights rows, e2cm3 / e0cm3 not in the tables, reference = 12 e2cm3 rows',
      len(r['flights']) == 120 and set(r['flights'].flyer) == set(FL10) and len(r['ref']) == 12 and set(r['ref'].flyer) == {'e2cm3'} and 'e0cm3' not in set(r['features'].flyer))
check('merge carries the cell text unchanged ("0.10", "1.50", "0.30")', set(r['flights'].note) == {' 0.10', ''} and set(r['features'][r['features'].flyer == 'vb2'].ds20_1) == {'1.50'}
      and set(r['flights'][r['flights'].flyer == 'vb2'].tilt_max) == {'0.30'} and set(r['flights'][r['flights'].flyer == O5].tilt_max) == {'0.50'})
check('merge: the reference holds only ds / dg columns', set(r['ref'].columns) == {'seed', 'flyer', 'ds20_1', 'dg20_1', 'ds50_1'})
check('merge: e2cm3 never enters the flights or export tables', 'e2cm3' not in set(r['flights'].flyer) | set(r['features'].flyer))
bad = lambda **kw: raises(M.MergeError, lambda: M.merge(kw.get('of', of), kw.get('ox', ox), kw.get('nf', nf), kw.get('nx', nx), kw.get('seeds', SEEDS)))  # noqa: E731
check('fault: a new flights row missing -> error', bad(nf=nf.iloc[1:]))
check('fault: a duplicated (seed, flyer) row in the new flights -> error', bad(nf=pd.concat([nf, nf.iloc[[3]]], ignore_index=True)))
check('fault: a duplicated row in the old flights -> error', bad(of=pd.concat([of, of.iloc[[7]]], ignore_index=True)))
check('fault: an old competitor row missing -> error (that flyer would have 599 seeds)', bad(of=of[~((of.flyer == 'iaer2') & (of.seed == '5003'))]))
check('fault: the old table lacks e2cm3 -> error', bad(of=of[of.flyer != 'e2cm3'], ox=ox[ox.flyer != 'e2cm3']))
check('fault: the new table holds a third flyer -> error', bad(nf=pd.concat([nf, nf[nf.flyer == O5].assign(flyer='e2cm3')], ignore_index=True)))
check('fault: a column only in the new flights -> error', bad(nf=nf.assign(strap_flag='1')))
check('fault: a column missing in the new export -> error', bad(nx=nx.drop(columns=['dg20_1'])))
check('fault: a tag other than s7 -> error', bad(nf=nf.assign(tag='v5')))
check('fault: an export row without a flights row -> error', bad(nx=pd.concat([nx, pd.DataFrame([dict(seed='5000', flyer='iaer2', cls='x', ds20_1='1', dg20_1='0', ds50_1='1')])], ignore_index=True), of=of[~((of.flyer == 'iaer2') & (of.seed == '5000'))]))
check('fault: a seed set differing from the expected block -> error', bad(seeds=SEEDS + [5012]) and bad(seeds=SEEDS[1:]))
check('fault: a duplicated export row -> error', bad(nx=pd.concat([nx, nx.iloc[[2]]], ignore_index=True)))
check('control: export rows of non-entered flights may be absent (non-entry)', len(M.merge(of, ox[~((ox.flyer == 'vb2') & (ox.seed == '5004'))], nf, nx, SEEDS)['features']) == 119)
with tempfile.TemporaryDirectory() as td:
    ps = {k: os.path.join(td, k) for k in ('of', 'ox', 'nf', 'nx')}
    for k, t in (('of', of), ('ox', ox), ('nf', nf), ('nx', nx)):
        t.to_csv(ps[k], index=False)
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        rc = M.main(['--old-flights', ps['of'], '--old-features', ps['ox'], '--new-flights', ps['nf'], '--new-features', ps['nx'], '--out-dir', os.path.join(td, 'o')])
    check('CLI merge on 12 synthetic seeds is refused: the command line demands the production block 94001-94600, nothing written',
          rc == 1 and 'MERGE ERROR' in buf.getvalue() and not os.path.exists(os.path.join(td, 'o')), (rc, buf.getvalue()))
    # a full production-shaped merge writes the three files, and the output reads back into the evaluator tables
    sgp, flp, ftp, refp = planted_v5()
    oldfl, oldft = flp[flp.flyer.isin(S.COMPETITORS)].copy(), ftp[ftp.flyer.isin(S.COMPETITORS)].copy()
    oldfl = pd.concat([oldfl, flp[flp.flyer == O5].assign(flyer='e2cm3'), flp[flp.flyer == A5].assign(flyer='e0cm3')], ignore_index=True)
    e3 = ftp[ftp.flyer == O5].assign(flyer='e2cm3')
    for k in [k for k in e3.columns if k.startswith('ds')]:
        e3[k] = e3[k] * 0.9                      # the v3 curve differs from the v5 one (the strapdown base took effect)
    oldft = pd.concat([oldft, e3, ftp[ftp.flyer == A5].assign(flyer='e0cm3')], ignore_index=True)
    newfl, newft = flp[flp.flyer.isin((O5, A5))], ftp[ftp.flyer.isin((O5, A5))]
    for k, t in (('of', oldfl), ('ox', oldft), ('nf', newfl), ('nx', newft)):
        t.to_csv(ps[k], index=False)
    out_d = os.path.join(td, 'o2')
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        rc = M.main(['--old-flights', ps['of'], '--old-features', ps['ox'], '--new-flights', ps['nf'], '--new-features', ps['nx'], '--out-dir', out_d])
    check('CLI merge on a production-shaped table: 6000 flights rows, 6000 export rows, 600 e2cm3 reference rows written', rc == 0 and len(pd.read_csv(os.path.join(out_d, 's7v5_flights.csv'))) == 6000
          and len(pd.read_csv(os.path.join(out_d, 's7v5_features.csv'))) == 6000 and len(pd.read_csv(os.path.join(out_d, 's7v5_ref_e2cm3.csv'))) == 600, (rc, buf.getvalue()))
    sg.to_csv(os.path.join(td, 'seg.csv'), index=False)
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        rc = S.main(['mechanics', '--features', os.path.join(out_d, 's7v5_features.csv'), '--segments', os.path.join(td, 'seg.csv'), '--flights', os.path.join(out_d, 's7v5_flights.csv'),
                     '--tests-green', '--version', 'v5', '--ref-e2cm3', os.path.join(out_d, 's7v5_ref_e2cm3.csv'), '--out', os.path.join(td, 'm.txt')])
    check('merge -> mechanics v5 on the merged files: PASS (the files are what the evaluator reads)', rc == 0, (rc, buf.getvalue()[-400:]))
    shorted = oldfl[~((oldfl.flyer == 'vb2') & (oldfl.seed == 94100))]
    shorted.to_csv(ps['of'], index=False)
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        rc = M.main(['--old-flights', ps['of'], '--old-features', ps['ox'], '--new-flights', ps['nf'], '--new-features', ps['nx'], '--out-dir', os.path.join(td, 'o3')])
    check('CLI merge with one competitor flight missing: exit 1, error names the flyer, nothing written', rc == 1 and 'vb2' in buf.getvalue() and not os.path.exists(os.path.join(td, 'o3')), (rc, buf.getvalue()))

# ---- 5 the v3 default reproduces the frozen S7_calib.json from the old S7 tables (local only: the tables are results/, not in git)
OLD = os.environ.get('S7_OLD_TABLES', '/tmp/claude-0/-home-user-yaw-modulated-gnss-denied-uav/eee23d57-c007-50cf-bca1-b5965e64a598/scratchpad/gh_s7/results/env')
FROZEN = os.path.normpath(os.path.join(HERE, '..', '..', 'analysis', 'staged', 'env', 'S7_calib.json'))
FROZEN_SHA = 'f761439106bc18fbfb07b5dad4443d1d6836f584c0e5ff8b7eaab0edb10a8a08'
oldf, oldx = os.path.join(OLD, 's7_flights.csv'), os.path.join(OLD, 's7_features.csv')
segf = os.path.normpath(os.path.join(HERE, '..', '..', 'data', 's7', 's7_segments.csv'))
if os.path.exists(oldf) and os.path.exists(oldx) and os.path.exists(FROZEN) and os.path.exists(segf):
    with tempfile.TemporaryDirectory() as td:
        outj = os.path.join(td, 'S7_calib_repro.json')
        with contextlib.redirect_stdout(io.StringIO()):
            rc = S.main(['calibrate', '--features', oldx, '--flights', oldf, '--segments', segf, '--tests-green', '--out', outj])
        sha = hashlib.sha256(open(outj, 'rb').read()).hexdigest()
        check('v3 default on the old S7 tables reproduces the frozen S7_calib.json byte for byte (sha256 f7614391...)', rc == 0 and sha == FROZEN_SHA and open(outj, 'rb').read() == open(FROZEN, 'rb').read(), (rc, sha))
        check('the committed S7_calib.json still has the frozen sha256', hashlib.sha256(open(FROZEN, 'rb').read()).hexdigest() == FROZEN_SHA)
else:
    print('SKIP v3 byte-for-byte reproduction of S7_calib.json (old S7 tables not on this machine; set S7_OLD_TABLES)')

print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == "__main__":
    sys.exit(1 if FAILS else 0)
