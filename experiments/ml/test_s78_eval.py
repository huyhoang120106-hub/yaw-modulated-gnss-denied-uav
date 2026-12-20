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

print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == "__main__":
    sys.exit(1 if FAILS else 0)
