"""Planted tests of s78_eval.py on synthetic tables (seeds here are synthetic ids, not flight seeds). Each planted fault must flip its verdict.
Run: python3 -I experiments/ml/test_s78_eval.py"""
import json
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as S  # noqa: E402

CF = S.CF
FAILS = []
OURS, ABL = S.OURS, S.ABL


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


def raises(exc, fn):
    try:
        fn()
    except exc:
        return True
    except Exception as e:  # a different error is a failed test, not a pass
        print('   unexpected', type(e).__name__, e)
        return False
    return False


def segments(n=600, per_day=8, nsrc=3, base=1000):
    i = np.arange(n)
    return pd.DataFrame(dict(seed=base + i, source=[f's{(j // per_day) % nsrc}' for j in i], day=[f'd{j // per_day}' for j in i],
                             **{'class': [['light', 'moderate', 'strong'][min(j * 3 // n, 2)] for j in i]}))


def table(seg, flyers, rng_seed, drop=None):
    """flyers: name -> dict(D=base distance [m] at c = 1 (ds = D / c * noise), cstar=array, feat=dict col -> array, cls=label array).
    ds(c) = D * noise_i / c; dg(c) = 1 if c < cstar_i else 0 (monotone by construction). Noise is shared by all flyers (paired)."""
    rng = np.random.default_rng(rng_seed)
    n = len(seg)
    noise = np.exp(0.25 * rng.standard_normal(n))
    rows = []
    for f, sp in flyers.items():
        cs = np.asarray(sp['cstar'], float)
        r = dict(seed=seg.seed.to_numpy(), flyer=f, cls=sp.get('cls', 'light'))
        for W in S.WV:
            for i, c in enumerate(CF):
                r[f'ds{W}_{i + 1}'] = sp['D'] * noise * (W / 20) / c
                r[f'dg{W}_{i + 1}'] = (c < cs - 1e-9).astype(float)
        for k, v in sp.get('feat', {}).items():
            r[k] = v
        d = pd.DataFrame(r)
        if drop and f in drop:
            d = d.drop(index=drop[f])
        rows.append(d)
    return pd.concat(rows, ignore_index=True)


def fixed_cstar(n, n_hi, lo=1.0, hi=3.0):
    c = np.full(n, lo)
    c[:n_hi] = hi
    return c


# ---- 0 the pre-registered flyer set and families
check('10 flyers: e2cm3, e0cm3 + 8 competitors on the v2 base / PX4',
      S.ALL_FLYERS == ('e2cm3', 'e0cm3', 'iaer2', 'iaert2', 'iaer1002', 'iaert1002', 'vb2', 'vbt2', 'e0p', 'e0p_def'))
check('3 families: IAE (4 members), VB (2), PX4 (2)', {k: len(v) for k, v in S.FAMILIES.items()} == {'IAE': 4, 'VB': 2, 'PX4': 2})
check('grid is CF = 0.1:0.1:4 (40) and c = 1 is index 9', len(CF) == 40 and S.I_C1 == 9 and CF[0] == 0.1 and CF[-1] == 4.0)

# ---- 1 margin rule against the criteria table (3.4)
tabl = {1: 580, 1.5: 388, 2: 292, 3: 196, 4: 148}
check('margin table k of 600 (criteria 3.4)', all(S.margin(600, d)['k_eff'] == k for d, k in tabl.items()))
check('S7 lost allowed 20 of 600 at DEFF 1 (3.33 %)', S.margin(600, 1)['a'] == 20)
check('x_max 32 of 600 at DEFF 1 (5.33 %)', S.x_max(S.margin(600, 1)) == 32)
check('fault: no margin (delta 0.5) gives k 571 not 580', S.k_rule(600, 600, 0.05, 0.5) == 571)

# ---- 2 c picked at the target lost, and the planted off-by-one flips it
seg = segments()
n = len(seg)
for n_hi, want in ((20, 1.0), (21, 3.0)):
    df = table(seg, {OURS: dict(D=50, cstar=fixed_cstar(n, n_hi))}, 1)
    cal = S.calibrate(df, seg, deff=1.0)
    c = cal['flyers'][OURS]['W20']['c']
    check(f'c at target lost: {n_hi} of 600 needing c 3 -> c = {want}', abs(c - want) < 1e-9, c)
check('lost count of the pick <= 20', cal['flyers'][OURS]['W20']['lost_n'] <= 20 or cal['flyers'][OURS]['W20']['c'] == 3.0)

# ---- 3 c can be below 1 (and the floor is flagged at 0.1)
df = table(seg, {OURS: dict(D=50, cstar=np.full(n, 0.3))}, 2)
r = S.calibrate(df, seg, deff=1.0)['flyers'][OURS]['W20']
check('c < 1 allowed: need 0.3 -> c 0.3', abs(r['c'] - 0.3) < 1e-9 and not r['floor'], r)
df = table(seg, {OURS: dict(D=50, cstar=np.full(n, 0.05))}, 2)
r = S.calibrate(df, seg, deff=1.0)['flyers'][OURS]['W20']
check('floor flagged at c = 0.1', abs(r['c'] - 0.1) < 1e-9 and r['floor'], r)
df = table(seg, {OURS: dict(D=50, cstar=np.full(n, 9.0))}, 2)
cal_inf = S.calibrate(df, seg, deff=1.0)
r = cal_inf['flyers'][OURS]['W20']
check('INFEASIBLE when no c <= 4 meets the target', r['infeasible'] and r['c'] == 4.0, r)
check('INFEASIBLE e2cm3 puts a STOP line in the calibration', len(S.stop_lines(cal_inf)) == 1, cal_inf['stop'])

# ---- 4 stronger member per family (4 IAE members, ties by list order)
glob = lambda **kw: {k: dict(infeasible=v[0], mean_S=v[1]) for k, v in kw.items()}  # noqa: E731
check('pick: larger score wins', S.pick_versions(glob(iaer2=(False, 40.0), iaert2=(False, 41.0), iaer1002=(False, 45.0), iaert1002=(False, 44.0)))['IAE'] == 'iaer1002')
check('pick: tie within 0.1 m goes to the first in the list (shorter window)',
      S.pick_versions(glob(iaer2=(False, 40.0), iaert1002=(False, 40.05)))['IAE'] == 'iaer2'
      and S.pick_versions(glob(e0p=(False, 30.0), e0p_def=(False, 30.09)))['PX4'] == 'e0p')
check('pick: three-way tie goes to the first in the list', S.pick_versions(glob(iaert2=(False, 40.0), iaer1002=(False, 40.0), iaert1002=(False, 40.0)))['IAE'] == 'iaert2')
check('pick: just above the tie band the larger wins', S.pick_versions(glob(e0p=(False, 30.0), e0p_def=(False, 30.2)))['PX4'] == 'e0p_def')
check('pick: INFEASIBLE loses to feasible', S.pick_versions(glob(vb2=(True, 99.0), vbt2=(False, 10.0)))['VB'] == 'vbt2')
check('pick: all INFEASIBLE, larger score', S.pick_versions(glob(vb2=(True, 5.0), vbt2=(True, 7.0)))['VB'] == 'vbt2')
check('pick: a family with no data is skipped', set(S.pick_versions(glob(vb2=(False, 5.0)))) == {'VB'})

# ---- 5 non-entry counted as lost
df = table(seg, {OURS: dict(D=50, cstar=np.full(n, 1.0))}, 4)
c0 = S.calibrate(df, seg, deff=1.0)['flyers'][OURS]['W20']
d21 = table(seg, {OURS: dict(D=50, cstar=np.full(n, 1.0))}, 4, drop={OURS: list(range(21))})
c21 = S.calibrate(d21, seg, deff=1.0)['flyers'][OURS]['W20']
d20 = table(seg, {OURS: dict(D=50, cstar=np.full(n, 1.0))}, 4, drop={OURS: list(range(20))})
c20 = S.calibrate(d20, seg, deff=1.0)['flyers'][OURS]['W20']
check('20 non-entries are tolerated (c = 1.0 as without)', abs(c20['c'] - c0['c']) < 1e-9 and c20['lost_n'] == 20, c20)
check('21 non-entries make the flyer INFEASIBLE (counted lost at every c)', c21['infeasible'], c21)
check('non-entry earns S = 0', c20['mean_S'] < c0['mean_S'] - 0.5, (c20['mean_S'], c0['mean_S']))
check('extra seed refused', raises(ValueError, lambda: S.FlyerData(pd.concat([df, df.assign(seed=df.seed + 99999)]), seg, OURS)))
bad = df.copy()
bad.loc[0, 'dg20_5'] = 1.0
bad.loc[0, 'dg20_6'] = 0.0
bad.loc[0, 'dg20_4'] = 0.0
check('non-monotone dg row stops (MonotoneError)', raises(S.MonotoneError, lambda: S.FlyerData(bad, seg, OURS)))

# ---- 6 DEFF margin
codes = S.day_codes(seg)
rng = np.random.default_rng(7)
lost_iid = (rng.random(n) < 0.05).astype(float)
day_lost = np.repeat(rng.random(n // 8) < 0.05, 8).astype(float)    # a whole day lost together: rho = 1
check('rho of independent lost near 0', S.rho_anova(lost_iid, codes) < 0.1)
check('rho of day-clustered lost near 1', S.rho_anova(day_lost, codes) > 0.9)


def clustered(seed):
    r = np.random.default_rng(seed)
    hit = np.zeros(n // 8, bool)
    hit[r.choice(n // 8, 3, replace=False)] = True      # 3 of 75 days (24 of 600 = 4 %, below 5 %) need c 3
    return np.where(np.repeat(hit, 8), 3.0, 1.0)


df = table(seg, {OURS: dict(D=50, cstar=clustered(5))}, 5)
cal_c = S.calibrate(df, seg)
check('clustered lost -> DEFF > 1 and DEFF <= 4', 1.0 < cal_c['deff'] <= S.DEFF_MAX, cal_c['deff'])
mg1, mg2 = S.margin(600, 1.0), S.margin(600, cal_c['deff'])
check('DEFF margin lowers the lost target', mg2['a'] < mg1['a'], (mg1['a'], mg2['a']))
cs = np.full(n, 1.0)
cs[:19] = 3.0                                    # 19 lost at c 1: fine at DEFF 1 (a = 20), higher with a = 12 (DEFF 3)
df = table(seg, {OURS: dict(D=50, cstar=cs)}, 6)
ca = S.calibrate(df, seg, deff=1.0)['flyers'][OURS]['W20']['c']
cb = S.calibrate(df, seg, deff=3.0)['flyers'][OURS]['W20']['c']
check('same data: DEFF 1 -> c 1.0, DEFF 3 -> c 3.0 (margin applied)', abs(ca - 1.0) < 1e-9 and abs(cb - 3.0) < 1e-9, (ca, cb))

# ---- 7 the 90 % interval and the WIN label
num = np.full(75, 50.0)
den = np.full(75, 50.0)
r8 = np.random.default_rng(3).standard_normal(75)
cd = np.arange(75)
found = None
for shift in np.arange(0.0, 0.3, 0.001):
    nm = 50.0 * (1 + shift + 0.08 * r8)
    pt, lo, hi = S.day_boot(nm, den, cd)
    if lo > 1.0:
        found = (shift, nm)
        break
pt, lo90, hi90 = S.day_boot(found[1], den, cd)
_, lo95, hi95 = S.day_boot(found[1], den, cd, pct=(S.BOOT_LO95, S.BOOT_HI95))
check('90 % interval lies inside the 95 % one', lo90 >= lo95 and hi90 <= hi95)
check('planted: lower end of the 90 % interval > 1 gives WIN while the 95 % one still holds 1', S.label(lo90, hi90) == 'WIN' and lo95 <= 1.0 < lo90, (lo90, lo95))
check('label: lower = 1.0 exactly is PAR, upper < 1 is LOSE', S.label(1.0, 1.5) == 'PAR' and S.label(0.7, 0.99) == 'LOSE' and S.label(1.0001, 1.5) == 'WIN')
check('day bootstrap is deterministic', S.day_boot(found[1], den, cd) == (pt, lo90, hi90))

# ---- 8 end-to-end S7 -> JSON -> S8 on constructed tables
FAMS = {'IAE': 'iaer2', 'VB': 'vb2', 'PX4': 'e0p'}


def mk(d_e2=60.0, d_comp=None, cs_e2=1.0, cs_comp=1.0, s8_hi_e2=0, seed=0, comp_over=None, extra=False):
    """S7 and S8 tables; e2cm3 needs c cs_e2 (hi fraction on S8 breaks the transfer), competitors c cs_comp at distance d_comp[f]."""
    d_comp = d_comp or {v: 50.0 for v in FAMS.values()}
    s7, s8 = segments(600, base=1000), segments(600, base=50000)
    out = []
    for sg, seed2, hi in ((s7, 1 + seed, 0), (s8, 2 + seed, s8_hi_e2)):
        fl = {OURS: dict(D=d_e2, cstar=fixed_cstar(600, hi, cs_e2, 3.0)), ABL: dict(D=50.0, cstar=np.full(600, 1.0))}
        for v in FAMS.values():
            fl[v] = dict(D=d_comp[v], cstar=np.full(600, (comp_over or {}).get(v, cs_comp)))
        if extra:   # weaker second members: the chosen one must stay the first
            fl['iaert2'] = dict(D=30.0, cstar=np.full(600, 1.0))
            fl['vbt2'] = dict(D=30.0, cstar=np.full(600, 1.0))
            fl['e0p_def'] = dict(D=30.0, cstar=np.full(600, 1.0))
        out.append((sg, table(sg, fl, seed2)))
    return out


def run(**kw):
    (sg7, t7), (sg8, t8) = mk(**kw)
    cal = S.calibrate(t7, sg7, deff=1.0)
    cal = json.loads(json.dumps(cal))                     # the frozen file, as S8 reads it
    txt, res = S.judge(t8, sg8, cal)
    return cal, txt, res


cal, txt, res = run(extra=True)
check('verdict WIN: E2 60 m vs competitors 50 m, all lost 0, three families', res['verdict'] == 'C1-EQ WIN' and set(res['labels']) == {'IAE', 'VB', 'PX4'}
      and set(res['labels'].values()) == {'WIN'}, res)
check('chosen members are the stronger member of each family', cal['chosen'] == FAMS, cal['chosen'])
check('c(E2) is estimated from S7 (needs 1.0) not set', abs(cal['flyers'][OURS]['W20']['c'] - 1.0) < 1e-9)
check('calibration file carries format, seed block, margin and regime constants', cal['format'] == 's78-calib-v1' and cal['seed_min'] == 1000 and 'regime_consts' in cal and cal['margin']['k_eff'] == 580)
_, _, r = run(d_e2=50.0)
check('verdict PAR: equal flyers (fault of the WIN case: E2 distance 60 -> 50)', r['verdict'] == 'C1-EQ PAR' and r['p2'], r)
_, _, r = run(d_e2=40.0)
check('verdict LOSE: E2 shorter than all', r['verdict'] == 'C1-EQ LOSE', r)
dc = {v: 50.0 for v in FAMS.values()}
dc['vb2'] = 60.0
_, _, r = run(d_comp=dc)
check('verdict PARTIAL: one family equal, two beaten', r['verdict'] == 'C1-EQ PARTIAL' and r['labels']['VB'] == 'PAR', r)
dc['vb2'] = 70.0
_, _, r = run(d_comp=dc)
check('verdict LOSE precedes PARTIAL when one family flies farther', r['verdict'] == 'C1-EQ LOSE' and r['labels']['VB'] == 'LOSE', r)
_, _, r = run(s8_hi_e2=45)
check('verdict CAL-FAIL: S8 lost 45 of 600 for E2 (7.5 %), whatever the distances', r['verdict'] == 'CAL-FAIL' and not r['p2'], r)
_, _, r = run(s8_hi_e2=30)
check('no CAL-FAIL at 30 of 600 lost (inside the x_max band; fault control)', r['p2'] and r['verdict'] == 'C1-EQ WIN', r)
# overconfident competitor needing c = 2: calibrated c near 2, honest E2 near 1
cal, _, r = run(d_e2=60.0, comp_over={'iaer2': 2.0}, d_comp={**{v: 50.0 for v in FAMS.values()}, 'iaer2': 100.0})
check('competitor needing c = 2 gets c = 2, E2 stays at 1', abs(cal['flyers']['iaer2']['W20']['c'] - 2.0) < 1e-9 and abs(cal['flyers'][OURS]['W20']['c'] - 1.0) < 1e-9)
(sg7, t7), (sg8, t8) = mk()
cal = json.loads(json.dumps(S.calibrate(t7, sg7, deff=1.0)))
t8d = t8[~((t8.flyer == OURS) & (t8.seed < 50000 + 40))]
_, r = S.judge(t8d, sg8, cal)
check('40 E2 non-entries at S8 -> CAL-FAIL (non-entry = lost)', r['verdict'] == 'CAL-FAIL' and not r['p2'], r)
_, r = S.judge(t8[~((t8.flyer == OURS) & (t8.seed < 50000 + 20))], sg8, cal)
check('20 E2 non-entries at S8 stay inside the band (fault control)', r['p2'], r)
txt, _ = S.judge(t8, sg8, cal)
check('report holds P1, P2, VERDICT, own bound, W 50, ablation, class and regime lines',
      all(k in txt for k in ('P1 farther', 'P2 careful', 'VERDICT', 'S2 own bound', 'S3 W 50', 'S4 ablation', 'S5 by wind class', 'S6 regime scale')))
check('ablation line says LAW-EQ for E2 60 m vs E0 50 m', 'LAW-EQ' in txt and 'not LAW-EQ' not in txt, txt)
# STOP and guards
(sg7, t7i) = (mk()[0][0], table(mk()[0][0], {OURS: dict(D=50, cstar=np.full(600, 9.0)), ABL: dict(D=50, cstar=np.full(600, 1.0))}, 9))
cal_i = json.loads(json.dumps(S.calibrate(t7i, sg7, deff=1.0)))
check('judge refuses a calibration where e2cm3 is INFEASIBLE (CalibStop)', raises(S.CalibStop, lambda: S.judge(t8, sg8, cal_i)))
check('judge refuses another file format', raises(ValueError, lambda: S.judge(t8, sg8, {**cal, 'format': 'x'})))
check('judge refuses S8 seeds inside the S7 seed block', raises(ValueError, lambda: S.judge(t8, sg8.assign(seed=sg8.seed - 49000), cal)))
check('production calibrate refuses seeds outside 94001-94600', raises(ValueError, lambda: S.calibrate(t7, sg7, deff=1.0, production=True)))
check('production judge refuses seeds outside 93201-93800', raises(ValueError, lambda: S.judge(t8, sg8, cal, production=True)))
check('seed block check accepts exactly the S7 block and refuses a shifted one',
      raises(ValueError, lambda: S.check_seeds(pd.DataFrame(dict(seed=np.arange(94002, 94602))), S.S7_RANGE, 'S7'))
      and S.check_seeds(pd.DataFrame(dict(seed=np.arange(94001, 94601))), S.S7_RANGE, 'S7') is None)
check('flyer set check: 10 required, a missing flyer refused', raises(ValueError, lambda: S.check_flyers(t8, S.ALL_FLYERS)))
dfull = pd.DataFrame(dict(flyer=list(S.ALL_FLYERS)))
check('flyer set check passes on the 10', S.check_flyers(dfull, S.ALL_FLYERS) is None)

# ---- 9 regime secondary: the DG2 rule, learned on S7, frozen, judged on S8
def regime_flyers(sg, windy_frac, seed, ours_cs=(0.5, 2.0), noentry=()):
    r = np.random.default_rng(seed)
    m = len(sg)
    windy = r.random(m) < windy_frac
    wind = np.where(windy, 8.0, 1.5) * np.exp(0.15 * r.standard_normal(m))
    ang = r.uniform(0, 2 * np.pi, m)
    feat = dict(law_sig=np.where(windy, 1.2, 0.3) * np.exp(0.1 * r.standard_normal(m)), law_T=np.where(windy, 8.0, 4.0) * np.exp(0.1 * r.standard_normal(m)),
                law_q=np.where(windy, 0.05, 0.01) * np.exp(0.1 * r.standard_normal(m)), wh_n=wind * np.cos(ang), wh_e=wind * np.sin(ang))
    cs = np.where(windy, ours_cs[1], ours_cs[0])
    fl = {OURS: dict(D=60.0, cstar=cs, feat=feat), ABL: dict(D=50.0, cstar=cs, feat=feat)}
    for v in FAMS.values():
        fl[v] = dict(D=50.0, cstar=np.full(m, 2.0))
    return fl, windy


s7g, s8g = segments(600, base=1000), segments(600, base=50000)
fl7, w7 = regime_flyers(s7g, 0.3, 21)
t7r = table(s7g, fl7, 31)
cal_r = json.loads(json.dumps(S.calibrate(t7r, s7g, deff=1.0)))
rg = cal_r['regime'][OURS]
check('regime learned on S7: 3 groups, the calm group gets a small c and the windy one a large c (c 0.5 and 2.0 among them)',
      rg['k'] == 3 and min(rg['c']) <= 0.5 + 1e-9 and max(rg['c']) >= 2.0 - 1e-9, rg)
check('regime in-sample on S7 flies farther than the one-c rule at the same data (planted regime-dependent need)',
      rg['s7_in_sample']['mean_S'] > cal_r['flyers'][OURS]['W20']['mean_S'] * 1.1, (rg['s7_in_sample'], cal_r['flyers'][OURS]['W20']['mean_S']))
fl8, w8 = regime_flyers(s8g, 0.3, 22)
t8r = table(s8g, fl8, 32)
txt, rr = S.judge(t8r, s8g, cal_r)
sR, lR, _ = rr['regime'][OURS]['S'], rr['regime'][OURS]['lost'], None
S_one, L_one = S.S_at(S.FlyerData(t8r, s8g, OURS), 20, cal_r['flyers'][OURS]['W20']['idx'])
check('regime on S8: no lost (each group c is above its need) and a larger mean S than the frozen one-c', lR.sum() == 0 and sR.mean() > S_one.mean() * 1.1, (lR.sum(), sR.mean(), S_one.mean()))
check('regime line of e2cm3 present in the report', f'{OURS}@regime' in txt and 'NO finite-sample margin' in txt)
# the class label and every label-like column play no part: scramble cls / class, same regime numbers
t8s = t8r.copy()
t8s['cls'] = np.random.default_rng(5).permutation(t8s['cls'].astype(str) + '_x')
s8s = s8g.copy()
s8s['class'] = np.random.default_rng(6).permutation(s8s['class'])
_, rr2 = S.judge(t8s, s8s, cal_r)
check('regime result is identical to 1e-12 when the class labels are scrambled', np.abs(rr2['regime'][OURS]['S'] - sR).max() < 1e-12 and (rr2['regime'][OURS]['lost'] == lR).all())
# a non-entry takes no group and counts lost
t8n = t8r[~((t8r.flyer == OURS) & (t8r.seed < 50000 + 7))]
_, rrn = S.judge(t8n, s8g, cal_r)
check('7 e2cm3 non-entries at S8: regime lost = 7 and S = 0 there', rrn['regime'][OURS]['lost'].sum() == 7 and (rrn['regime'][OURS]['S'][:7] == 0).all())
# the frozen model is not refitted on S8: S8 data with another mix gives the same group scales
fl8b, _ = regime_flyers(s8g, 0.6, 23)
_, rrb = S.judge(table(s8g, fl8b, 33), s8g, cal_r)
check('S8 judgement uses the S7 groups only (c per group unchanged whatever the S8 mix)', cal_r['regime'][OURS]['c'] == rg['c'] and rrb['regime'][OURS]['lost'].sum() == 0)
# constants guard: a changed DG2 implementation constant is refused
cal_bad = json.loads(json.dumps(cal_r))
cal_bad['regime_consts']['K_GROUPS'] = 4
check('judge refuses when the DG2 regime constants differ from the frozen ones', raises(ValueError, lambda: S.judge(t8r, s8g, cal_bad)))
# missing regime columns: skipped outside production, refused in production
t7c = t7r.drop(columns=['wh_n', 'wh_e'])
cal_sk = S.calibrate(t7c, s7g, deff=1.0)
check('without wh_n / wh_e the regime secondary is skipped (not production) and the main result is untouched',
      'skipped' in cal_sk['regime'][OURS] and cal_sk['flyers'][OURS]['W20']['c'] == cal_r['flyers'][OURS]['W20']['c'])
txt_sk, _ = S.judge(table(s8g, regime_flyers(s8g, 0.3, 22)[0], 32), s8g, json.loads(json.dumps(cal_sk)))
check('judge with a skipped regime prints "not evaluated" and still gives a verdict', 'not evaluated' in txt_sk and 'VERDICT' in txt_sk)
check('calibration report is printable and names the chosen members', 'chosen member per family' in S.calib_report(cal_r) and 'regime e2cm3' in S.calib_report(cal_r))

# ---- 8 S7 mechanism checks (M0-M8 of DG2 for 6000 rows, S78_criteria.md Section 11): clean passes, every fault flips its own check
import contextlib  # noqa: E402
import io  # noqa: E402
import tempfile  # noqa: E402
S7LO, S7HI = S.S7_RANGE
FL10 = S.ALL_FLYERS
PXF = tuple(S.FAMILIES['PX4'])


def planted_s7(n=600):
    """-> (segments, flights table, export table) of the S7 shape (n x 10 rows). TEST ONLY values: every flight enters, every check is met by construction."""
    seg = segments(n, base=S7LO)
    rng = np.random.default_rng(11)
    fl, ft = [], []
    ds = {f'ds{w}_{j + 1}': 100.0 / c for w in S.WV for j, c in enumerate(CF)}
    dg = {f'dg{w}_{j + 1}': 1.0 if c < 2.0 else 0.0 for w in S.WV for j, c in enumerate(CF)}
    for i, sd in enumerate(seg.seed):
        for f in FL10:
            law = f in (OURS, ABL)
            sig, T, q = 0.5 + 0.9 * rng.random(), 5 + 20 * rng.random(), 0.01 + 0.05 * rng.random()
            fl.append(dict(tag='s7', seed=sd, flyer=f, exists=1, readable=1, log_finite=1, entered=1, nonentry_class='', mode='flyer', cfg_sim_n=0, wall=130.0,
                           t_loss=100, t_det=102, t_regain=140, t_f8=170, t_runup=400, t_entry=450, n_loops=4, e_first=1.0,
                           law_present=int(law), law_sig=sig if law else np.nan, law_T=T if law else np.nan, law_q=q if law else np.nan,
                           n_law_app=3 if f == OURS else 0, c3a_err=0.0, c3_move=0.5 if f == OURS else 0.0, vel_fused=0 if f in PXF else 1,
                           v_first=0.1, v3_flag=int(law), v3_Tw=4.0 if law else np.nan))
            ft.append(dict(seed=sd, flyer=f, cls='light', vib='vrlo', L20=100.0, L50=200.0, cen20=0, cen50=0, alt_err=1.0, nees60=2.0, nees3_60=3.0, dref=1, r95_0=5.0,
                           law_sig=sig if law else np.nan, law_T=T if law else np.nan, law_q=q if law else np.nan,
                           wh_n=2 + 3 * rng.random(), wh_e=1 + 4 * rng.random(), **ds, **dg))
    return seg, pd.DataFrame(fl), pd.DataFrame(ft)


def mech(fl, ft, seg, green=True):
    rep = S.mechanics(fl, ft, seg, green)
    return S.mech_verdict(rep), {r[0]: r[1] for r in rep.rows}


def setr(fl, flyer, seed, **kw):
    fl = fl.copy()
    k = (fl.flyer == flyer) & (fl.seed == seed)
    assert k.sum() == 1
    for a_, b_ in kw.items():
        fl.loc[k, a_] = b_
    return fl


sg7, fl7, ft7 = planted_s7()
v_, st_ = mech(fl7, ft7, sg7)
check('S7 mechanics: clean planted 6000 rows (600 x 10) -> PASS, M0-M8 all PASS', len(fl7) == 6000 and v_ == 'PASS' and all(x == 'PASS' for x in st_.values()) and set(st_) == {f'M{i}' for i in (0, 1, 2, 3, 6, 7, 8)} | {'M4a', 'M4b', 'M5'} - {'M4'}, (v_, st_))
v_, st_ = mech(fl7, ft7, sg7, green=False)
check('S7 mechanics: M3 not confirmed (no --tests-green) -> INCOMPLETE, not PASS', v_ == 'INCOMPLETE', (v_, st_))
SD = int(sg7.seed[5])
OTH = lambda t: (t[0], t[1])  # noqa: E731
faults = {
    'M0 a row missing': ('M0', fl7.iloc[1:], ft7),
    'M0 wrong tag (dg2)': ('M0', fl7.assign(tag='dg2'), ft7),
    'M0 duplicate row replaces another': ('M0', pd.concat([fl7.iloc[1:], fl7.iloc[[1]]], ignore_index=True), ft7),
    'M1 no file': ('M1', setr(fl7, 'iaer2', SD, exists=0, readable=0), ft7),
    'M1 non-finite log': ('M1', setr(fl7, 'vb2', SD, log_finite=0), ft7),
    'M2 export row missing for an entered flight': ('M2', fl7, ft7[~((ft7.flyer == 'e0p') & (ft7.seed == SD))]),
    'M2 NaN in the export': ('M2', fl7, ft7.assign(ds20_7=np.where((ft7.flyer == 'vbt2') & (ft7.seed == SD), np.nan, ft7.ds20_7))),
    'M3 a simulated sensor override': ('M3', setr(fl7, 'e0p_def', SD, cfg_sim_n=1), ft7),
    'M3 mode not flyer': ('M3', setr(fl7, OURS, SD, mode='truth'), ft7),
    'M4a e2cm3 law never applied on one flight': ('M4a', setr(fl7, OURS, SD, n_law_app=0), ft7),
    'M4a e2cm3 law not moved': ('M4a', setr(fl7, OURS, SD, c3_move=0.0), ft7),
    'M4b e0cm3 applies the law': ('M4b', setr(fl7, ABL, SD, c3_move=0.5), ft7),
    'M4b a competitor carries a law': ('M4b', setr(fl7, 'iaer1002', SD, law_present=1), ft7),
    'M5 vb2 without GNSS velocity': ('M5', setr(fl7, 'vb2', SD, vel_fused=0), ft7),
    'M5 PX4 given the v2 base': ('M5', setr(fl7, 'e0p', SD, vel_fused=1), ft7),
    'M6 event order': ('M6', setr(fl7, 'iaert2', SD, t_regain=90), ft7),
    'M6 loops': ('M6', setr(fl7, 'iaert2', SD, n_loops=3), ft7),
    'M6 error at the first loss': ('M6', fl7.assign(e_first=5.0), ft7),
    'M6 vertical runaway': ('M6', fl7, ft7.assign(alt_err=np.where((ft7.flyer == 'e0p') & (ft7.seed == SD), 20.0, 1.0))),
    'M6 wall': ('M6', setr(fl7, 'e0p', SD, wall=4000.0), ft7),
    'M7 the v3 flag did not run': ('M7', setr(fl7, OURS, SD, v3_Tw=np.nan), ft7),
    'M7 v3 not built on e0cm3': ('M7', setr(fl7, ABL, SD, v3_flag=0), ft7),
    'M7 v3_Tw logged for a competitor': ('M7', setr(fl7, 'iaer2', SD, v3_Tw=3.0), ft7),
    'M8 a regime feature is NaN': ('M8', fl7, ft7.assign(wh_n=np.where((ft7.flyer == OURS) & (ft7.seed == SD), np.nan, ft7.wh_n))),
    'M8 the export law differs from the flights table': ('M8', fl7, ft7.assign(law_T=np.where((ft7.flyer == OURS) & (ft7.seed == SD), 99.0, ft7.law_T))),
    'M8 a feature is a copy of the class label': ('M8', fl7, ft7.assign(wh_e=np.where(ft7.flyer == ABL, 0.0, ft7.wh_e), wh_n=np.where(ft7.flyer == ABL, ft7.seed.map(dict(zip(sg7.seed, sg7['class'].map({'light': 1.0, 'moderate': 2.0, 'strong': 3.0})))), ft7.wh_n))),
    'M8 a feature takes only a few distinct values': ('M8', fl7, ft7.assign(wh_n=np.where(ft7.flyer == OURS, 3.0, ft7.wh_n), wh_e=np.where(ft7.flyer == OURS, 0.0, ft7.wh_e))),
}
for name, (cid, f_, t_) in faults.items():
    v_, st_ = mech(f_, t_, sg7)
    check(f'S7 mechanics fault "{name}": {cid} FAIL, verdict FAIL', v_ == 'FAIL' and st_.get(cid) == 'FAIL', (v_, st_))
# a fault is caught by its own check only: the others stay PASS
v_, st_ = mech(*faults['M5 vb2 without GNSS velocity'][1:], sg7)
check('S7 mechanics: the M5 fault leaves every other check PASS', [k for k, x in st_.items() if x != 'PASS'] == ['M5'], st_)
# a genuine wind estimate correlated with the class (not a copy) does not void
cm = dict(zip(sg7.seed, sg7['class'].map({'light': 0.0, 'moderate': 1.0, 'strong': 2.0})))
rg = np.random.default_rng(3)
ft_c = ft7.assign(wh_n=np.where(ft7.flyer.isin((OURS, ABL)), 2 + 1.2 * ft7.seed.map(cm) + 2.0 * rg.random(len(ft7)), ft7.wh_n))
check('S7 mechanics: wind estimate correlated with the class (not a copy) -> PASS', mech(fl7, ft_c, sg7)[0] == 'PASS')
# Section 12 (user 2026-12-20, after the S7 run's M8 FAIL): the distinct-values arm asks for >= 32 values (DG2's count), and the ablation e0cm3 may sit on law_sig = 0
def set_law(fl, ft, flyer, col, vals):
    """vals: dict seed -> value, written to BOTH the export and the flights table (M8 also checks they agree)."""
    mf = (fl.flyer == flyer) & fl.seed.isin(list(vals)); mt = (ft.flyer == flyer) & ft.seed.isin(list(vals))
    fl = fl.copy(); ft = ft.copy()
    fl.loc[mf, col] = fl.loc[mf, 'seed'].map(vals).to_numpy(); ft.loc[mt, col] = ft.loc[mt, 'seed'].map(vals).to_numpy()
    return fl, ft
sd7 = list(sg7.seed)
grid120 = {sd: 2.0 + 0.2 * (i % 120) for i, sd in enumerate(sd7)}           # 120 distinct values on 600 flights (share 0.20), no class pattern
check('S7 M8: law_T on 120 distinct values of 600 flights (share 0.20, eta^2 small) -> PASS (S7 asks >= 32 distinct)', mech(*set_law(fl7, ft7, OURS, 'law_T', grid120), sg7)[0] == 'PASS')
grid20 = {sd: 2.0 + 0.2 * (i % 20) for i, sd in enumerate(sd7)}              # 20 distinct values < 32
v_, st_ = mech(*set_law(fl7, ft7, OURS, 'law_T', grid20), sg7)
check('S7 M8: law_T on only 20 distinct values -> M8 FAIL', v_ == 'FAIL' and st_.get('M8') == 'FAIL', (v_, st_))
check('S7 M8: the ablation e0cm3 with law_sig = 0 on one segment -> PASS (bound allowed, law never applied)', mech(*set_law(fl7, ft7, ABL, 'law_sig', {SD: 0.0}), sg7)[0] == 'PASS')
v_, st_ = mech(*set_law(fl7, ft7, OURS, 'law_sig', {SD: 0.0}), sg7)
check('S7 M8: e2cm3 (law applied) with law_sig = 0 -> M8 FAIL', st_.get('M8') == 'FAIL', (v_, st_))
v_, st_ = mech(*set_law(fl7, ft7, ABL, 'law_sig', {SD: -0.1}), sg7)
check('S7 M8: the ablation with a negative law_sig -> M8 FAIL', st_.get('M8') == 'FAIL', (v_, st_))
D2m = __import__('dg2_eval')
check('S7 M8: DG2 defaults unchanged (leak_distinct_n None, sig0_ok empty)', D2m.mechanics.__defaults__[-3:] == (None, (), ()))
# the DG2-only flyer is not accepted, a DG2 sized table is refused, seeds outside 94001-94600 are refused
check('S7 mechanics: an e2cm2 flight in the table -> FAIL (10 flyers only)', mech(pd.concat([fl7, fl7[fl7.flyer == OURS].assign(flyer='e2cm2')], ignore_index=True), ft7, sg7)[0] == 'FAIL')
sg_bad = sg7.assign(seed=sg7.seed + 1)
check('S7 mechanics: segment seeds not exactly 94001-94600 -> refused (ValueError)', raises(ValueError, lambda: S.mechanics(fl7, ft7, sg_bad, True)))
check('S7 mechanics: a missing export column -> INCOMPLETE (M0c), not PASS', S.mech_verdict(S.mechanics(fl7, ft7.drop(columns=['wh_n']), sg7, True)) == 'INCOMPLETE')
check('S7 mechanics: a missing flights column (v3_flag) -> INCOMPLETE', S.mech_verdict(S.mechanics(fl7.drop(columns=['v3_flag']), ft7, sg7, True)) == 'INCOMPLETE')
# command line: `mechanics` exit codes, and `calibrate` writes nothing unless mechanics PASS
with tempfile.TemporaryDirectory() as td:
    P = {k: os.path.join(td, k) for k in ('fl.csv', 'ft.csv', 'fl_bad.csv', 'seg.csv', 'm.txt', 'cal.json')}
    fl7.to_csv(P['fl.csv'], index=False)
    setr(fl7, 'vb2', SD, vel_fused=0).to_csv(P['fl_bad.csv'], index=False)
    ft7.to_csv(P['ft.csv'], index=False)
    sg7.to_csv(P['seg.csv'], index=False)
    base = ['--features', P['ft.csv'], '--segments', P['seg.csv']]

    def cli(*a_):
        with contextlib.redirect_stdout(io.StringIO()) as buf:
            rc = S.main(list(a_))
        return rc, buf.getvalue()
    rc, out = cli('mechanics', *base, '--flights', P['fl.csv'], '--tests-green', '--out', P['m.txt'])
    check('CLI mechanics clean: exit 0 and "S7 MECHANICS PASS"', rc == 0 and 'S7 MECHANICS PASS' in out, (rc, out[-200:]))
    rc, out = cli('mechanics', *base, '--flights', P['fl_bad.csv'], '--tests-green', '--out', P['m.txt'])
    check('CLI mechanics with the M5 fault: exit 1 and "S7 MECHANICS FAIL"', rc == 1 and 'S7 MECHANICS FAIL' in out, (rc, out[-200:]))
    rc, out = cli('mechanics', *base, '--flights', P['fl.csv'], '--out', P['m.txt'])
    check('CLI mechanics without --tests-green: exit 2 (INCOMPLETE)', rc == 2 and 'S7 MECHANICS INCOMPLETE' in out, (rc, out[-200:]))
    rc, out = cli('calibrate', *base, '--flights', P['fl_bad.csv'], '--tests-green', '--out', P['cal.json'])
    check('CLI calibrate with the M5 fault: exit 4, S7_calib.json NOT written, FAIL printed', rc == 4 and not os.path.exists(P['cal.json']) and 'S7 MECHANICS FAIL' in out and 'NOT written' in out, (rc, os.path.exists(P['cal.json'])))
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--out', P['cal.json'])
    check('CLI calibrate without --tests-green: exit 4, nothing written', rc == 4 and not os.path.exists(P['cal.json']), rc)
    rc, out = cli('calibrate', *base, '--flights', P['fl.csv'], '--tests-green', '--out', P['cal.json'])
    check('CLI calibrate with clean mechanics: file written, the mechanics lines are in the printed report', rc in (0, 3) and os.path.exists(P['cal.json']) and 'S7 MECHANICS PASS' in out, (rc, out[-300:]))

print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == "__main__":
    sys.exit(1 if FAILS else 0)
