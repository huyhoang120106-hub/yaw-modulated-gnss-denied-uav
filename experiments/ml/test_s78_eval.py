"""Planted tests of s78_eval.py on synthetic tables (seeds here are synthetic ids, not flight seeds). Each planted fault must flip its verdict.
Run: python3 -I experiments/ml/test_s78_eval.py"""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import s78_eval as S  # noqa: E402

CF = S.CF
FAILS = []


def check(name, cond, info=''):
    print(('PASS ' if cond else 'FAIL ') + name + (f' ({info})' if info and not cond else ''))
    if not cond:
        FAILS.append(name)


def segments(n=600, per_day=8, nsrc=3, base=1000):
    i = np.arange(n)
    return pd.DataFrame(dict(seed=base + i, source=[f's{(j // per_day) % nsrc}' for j in i], day=[f'd{j // per_day}' for j in i]))


def table(seg, flyers, rng_seed, feats=None, drop=None):
    """flyers: name -> dict(D=base distance [m] at c = 1 (ds = D / c * noise), cstar=array or callable(rng, n), feat=dict col -> array).
    ds(c) = D * noise_i / c; dg(c) = 1 if c < cstar_i else 0 (monotone by construction). Noise is shared by all flyers (paired)."""
    rng = np.random.default_rng(rng_seed)
    n = len(seg)
    noise = np.exp(0.25 * rng.standard_normal(n))
    rows = []
    for f, sp in flyers.items():
        cs = sp['cstar'](rng, n) if callable(sp['cstar']) else np.asarray(sp['cstar'], float)
        r = dict(seed=seg.seed.to_numpy(), flyer=f, cls='light')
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


def fixed_cstar(n, n_hi, lo=1.0, hi=3.0, rng=None):
    c = np.full(n, lo)
    c[:n_hi] = hi
    return c


# ---- 1 margin rule against the draft's table (3.4) and Section 12.2
tabl = {1: 580, 1.5: 388, 2: 292, 3: 196, 4: 148}
check('margin table k of 600 (draft 3.4)', all(S.margin(600, d)['k_eff'] == k for d, k in tabl.items()))
check('x_max 32 of 600 at DEFF 1', S.x_max(S.margin(600, 1)) == 32)
check('map n_B 300: k 291, x_max 34', S.margin(300, 1)['k_eff'] == 291 and S.x_max(S.margin(300, 1)) == 34)
check('fault: no margin (delta 0.5) gives k 571 not 580', S.k_rule(600, 600, 0.05, 0.5) == 571)

# ---- 2 c picked at the target lost, and the planted off-by-one flips it
seg = segments()
n = len(seg)
for n_hi, want in ((20, 1.0), (21, 3.0)):
    df = table(seg, {'e2cm': dict(D=50, cstar=fixed_cstar(n, n_hi))}, 1)
    cal = S.calibrate(df, seg, deff=1.0)
    c = cal['flyers']['e2cm']['W20']['c']
    check(f'c at target lost: {n_hi} of 600 needing c 3 -> c = {want}', abs(c - want) < 1e-9, c)
check('lost count of the pick <= 20', cal['flyers']['e2cm']['W20']['lost_n'] <= 20 or cal['flyers']['e2cm']['W20']['c'] == 3.0)

# ---- 3 c can be below 1 (and the floor is flagged at 0.1)
df = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 0.3))}, 2)
r = S.calibrate(df, seg, deff=1.0)['flyers']['e2cm']['W20']
check('c < 1 allowed: need 0.3 -> c 0.3', abs(r['c'] - 0.3) < 1e-9 and not r['floor'], r)
df = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 0.05))}, 2)
r = S.calibrate(df, seg, deff=1.0)['flyers']['e2cm']['W20']
check('floor flagged at c = 0.1', abs(r['c'] - 0.1) < 1e-9 and r['floor'], r)
df = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 9.0))}, 2)
r = S.calibrate(df, seg, deff=1.0)['flyers']['e2cm']['W20']
check('INFEASIBLE when no c <= 4 meets the target', r['infeasible'] and r['c'] == 4.0, r)

# ---- 4 stronger version per family
glob = lambda **kw: {k: dict(infeasible=v[0], mean_S=v[1]) for k, v in kw.items()}  # noqa: E731
check('version pick: larger score wins', S.pick_versions(glob(iaer=(False, 40.0), iaer100=(False, 45.0)))['IAE-R'] == 'iaer100')
check('version pick: tie within 0.1 m goes to the shorter window / e0p', S.pick_versions(glob(iaer=(False, 40.0), iaer100=(False, 40.05)))['IAE-R'] == 'iaer'
      and S.pick_versions(glob(e0p=(False, 30.0), e0p_def=(False, 30.09)))['PX4'] == 'e0p')
check('version pick: just above the tie band the larger wins', S.pick_versions(glob(e0p=(False, 30.0), e0p_def=(False, 30.2)))['PX4'] == 'e0p_def')
check('version pick: INFEASIBLE loses to feasible', S.pick_versions(glob(iaer=(True, 99.0), iaer100=(False, 10.0)))['IAE-R'] == 'iaer100')
check('version pick: both INFEASIBLE, larger score', S.pick_versions(glob(vb=(True, 5.0)))['VB'] == 'vb')

# ---- 5 truth columns refused as map features; whitelist
for bad in ('cls', 'dg20_10', 'ds20_10', 'L20', 'cen20', 'nees60', 'alt_err', 'frac_sat', 'dref', 'cstar_copy'):
    try:
        S.check_features([bad], 'COMMON')
        check(f'refused as feature: {bad}', False)
    except ValueError:
        check(f'refused as feature: {bad}', True)
try:
    S.check_features(['law_sig'], 'COMMON')
    check('law_sig refused in COMMON', False)
except ValueError:
    check('law_sig refused in COMMON', True)
S.check_features(['law_sig', 'r95_0'], 'OWN')
check('whitelisted columns pass (fault control)', True)
df_leak = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 1.0), feat=dict(r95_0=np.arange(n) % 7 + 1.0))}, 3)
df_leak['cstar_copy'] = 1.0
fd = {'e2cm': S.FlyerData(df_leak, seg, 'e2cm')}
pool = S.feature_pool(fd, np.ones(n, bool), 'COMMON')
check('a leak column in the table is never pooled', 'cstar_copy' not in pool['e2cm'] and 'r95_0' in pool['e2cm'], pool)

# ---- 6 non-entry counted as lost
df = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 1.0))}, 4)
c0 = S.calibrate(df, seg, deff=1.0)['flyers']['e2cm']['W20']
d21 = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 1.0))}, 4, drop={'e2cm': list(range(21))})
c21 = S.calibrate(d21, seg, deff=1.0)['flyers']['e2cm']['W20']
d20 = table(seg, {'e2cm': dict(D=50, cstar=np.full(n, 1.0))}, 4, drop={'e2cm': list(range(20))})
c20 = S.calibrate(d20, seg, deff=1.0)['flyers']['e2cm']['W20']
check('20 non-entries are tolerated (c = 1.0 as without)', abs(c20['c'] - c0['c']) < 1e-9 and c20['lost_n'] == 20, c20)
check('21 non-entries make the flyer INFEASIBLE (counted lost at every c)', c21['infeasible'], c21)
check('non-entry earns S = 0', c20['mean_S'] < c0['mean_S'] - 0.5, (c20['mean_S'], c0['mean_S']))
try:
    S.FlyerData(pd.concat([df, df.assign(seed=df.seed + 99999)]), seg, 'e2cm')
    check('extra seed refused', False)
except ValueError:
    check('extra seed refused', True)

# ---- 7 DEFF margin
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
    cs = np.where(np.repeat(hit, 8), 3.0, 1.0)
    return cs


df = table(seg, {'e2cm': dict(D=50, cstar=clustered(5))}, 5)
cal_c = S.calibrate(df, seg)
check('clustered lost -> DEFF > 1 and DEFF <= 4', 1.0 < cal_c['deff'] <= S.DEFF_MAX, cal_c['deff'])
mg1, mg2 = S.margin(600, 1.0), S.margin(600, cal_c['deff'])
check('DEFF margin lowers the lost target', mg2['a'] < mg1['a'], (mg1['a'], mg2['a']))
cs = np.full(n, 1.0)
cs[:19] = 3.0                                    # 19 lost at c 1: fine at DEFF 1 (a = 20), infeasible-or-higher with a = 12 (DEFF 3)
df = table(seg, {'e2cm': dict(D=50, cstar=cs)}, 6)
ca = S.calibrate(df, seg, deff=1.0)['flyers']['e2cm']['W20']['c']
cb = S.calibrate(df, seg, deff=3.0)['flyers']['e2cm']['W20']['c']
check('same data: DEFF 1 -> c 1.0, DEFF 3 -> c 3.0 (margin applied)', abs(ca - 1.0) < 1e-9 and abs(cb - 3.0) < 1e-9, (ca, cb))

# ---- 8 day split
keys = S.day_keys(seg)
a1 = S.day_split(keys)
a2 = S.day_split(keys[::-1])[::-1]
check('day split deterministic and independent of row order', (a1 == a2).all())
dA, dB = set(keys[a1]), set(keys[~a1])
check('day split: disjoint whole days, half each', not (dA & dB) and len(dA) == len(dB) == 37 + 0 or abs(len(dA) - len(dB)) <= 1 and not (dA & dB))
check('day split: other tag gives another split (fault control)', (S.day_split(keys, 'x') != a1).any())
check('day split: known hash order (sha256 of "<key>|s7map")',
      sorted(['a|1', 'b|2'], key=lambda k: __import__('hashlib').sha256(f'{k}|s7map'.encode()).hexdigest())[0] in
      [k for k in ['a|1', 'b|2'] if S.day_split(np.array(['a|1', 'b|2']))[['a|1', 'b|2'].index(k)]])

# ---- 9 map: planted shape, null, 0 features == global c, round up
nA = 600
z = np.random.default_rng(11).standard_normal(nA)
noise_f = np.random.default_rng(12).standard_normal(nA)
cstar_z = np.clip(0.5 * np.exp(0.8 * z), 0.1, 4.0)
cstar_z = np.ceil(cstar_z * 10 - 1e-9) / 10
df = table(seg, {'e2cm': dict(D=50, cstar=cstar_z, feat=dict(r95_0=z + 0.0, kd1=noise_f, kd2=np.full(nA, 2.0)))}, 8)
fds = {'e2cm': S.FlyerData(df, seg, 'e2cm')}
mask_a = S.day_split(keys)
pool = S.feature_pool(fds, mask_a, 'COMMON')['e2cm']
check('pool drops a constant feature', 'kd2' not in pool and 'r95_0' in pool, pool)
mp = S.build_map(fds['e2cm'], 'COMMON', pool, mask_a, codes, lambda nb: S.margin(nb, 1.0))
check('shape selects the planted feature, not noise', mp['features'] == ['r95_0'] and not mp['null'], mp['features'])
mp_i = S.build_map(fds['e2cm'], 'COMMON', ['kd1'], mask_a, codes, lambda nb: S.margin(nb, 1.0))
check('c* independent of every feature -> shape selects 0 features (null)', mp_i['null'] and mp_i['features'] == [], mp_i['features'])
# null map level == global rule on part B
fdE = fds['e2cm']
b = ~mask_a
glob_b_idx, _, _ = S.pick_global(fdE.lost[20][b], S.margin(int(b.sum()), 1.0)['a'])
idx_null, _, _, _ = S.map_apply(fdE, mp_i)
check('map with 0 features equals the global c on part B', (idx_null == glob_b_idx).all() and abs(mp_i['q'] - CF[glob_b_idx]) < 0.1 + 1e-9,
      (np.unique(idx_null), glob_b_idx, mp_i['q']))
idx_m, g_m, s_m, l_m = S.map_apply(fdE, mp)
check('planted map: g rank-correlates with c* (Spearman > 0.9)', S.spearmanr(g_m, fdE.cstar(20))[0] > 0.9)
check('planted map: lost rate on the calibration set within the target', l_m[~mask_a].mean() <= S.margin(int(b.sum()), 1.0)['a'] / b.sum() + 1e-9)
check('planted map gives a larger mean S than the global c', s_m.mean() > S.S_at(fdE, 20, S.pick_global(fdE.lost[20], S.margin(n, 1.0)['a'])[0])[0].mean())
# rounding up never raises lost: compare with the unrounded c(x) = q g
unr = np.clip(mp['q'] * g_m, CF[0], CF[-1])
lost_unr = fdE.cstar(20) > unr + 1e-12
check('rounding up never raises lost', l_m.sum() <= lost_unr.sum(), (l_m.sum(), lost_unr.sum()))
check('deploy rounds up and clips to the grid', S.deploy_idx(np.array([0.01, 0.31, 0.3, 9.0]), 1.0).tolist() == [0, 3, 2, 39])
# a map without law_* columns (competitor) works under OWN
dfc = df.drop(columns=[c for c in df.columns if c.startswith('law_')])
fdc = {'iaer': S.FlyerData(dfc.assign(flyer='iaer'), seg, 'iaer')}
pc = S.feature_pool(fdc, mask_a, 'OWN')['iaer']
check('OWN map works for a flyer without law_* columns', 'r95_0' in pc and not any(c.startswith('law_') for c in pc), pc)

# ---- 10 endpoint verdicts on constructed S7 / S8
FAMS = {'IAE-R': 'iaer', 'IAE-R(s)': 'iaert', 'VB': 'vb', 'VB(s)': 'vbt', 'PX4': 'e0p'}


def mk(d_e2=60.0, d_comp=None, cs_e2=1.0, cs_comp=1.0, s8_hi_e2=0, seed=0, comp_over=None):
    """S7 and S8 tables; e2cm needs c cs_e2 (hi fraction on S8 breaks the transfer), competitors c cs_comp at distance d_comp[f]."""
    d_comp = d_comp or {v: 50.0 for v in FAMS.values()}
    s7, s8 = segments(600, base=1000), segments(600, base=50000)
    out = []
    for sg, seed2, hi in ((s7, 1 + seed, 0), (s8, 2 + seed, s8_hi_e2)):
        fl = {'e2cm': dict(D=d_e2, cstar=fixed_cstar(600, hi, cs_e2, 3.0)), 'e0cm': dict(D=50.0, cstar=np.full(600, 1.0))}
        for v in FAMS.values():
            fl[v] = dict(D=d_comp[v], cstar=np.full(600, (comp_over or {}).get(v, cs_comp)))
        out.append((sg, table(sg, fl, seed2)))
    return out


def run(**kw):
    (sg7, t7), (sg8, t8) = mk(**kw)
    cal = S.calibrate(t7, sg7, deff=1.0)
    txt, res = S.judge(t8, sg8, cal)
    return cal, txt, res


cal, txt, res = run()
check('verdict WIN: E2 60 m vs competitors 50 m, all lost 0', res['verdict'] == 'C1-EQ WIN' and set(res['labels'].values()) == {'WIN'}, res)
check('chosen versions are the five competitor flyers', cal['chosen'] == FAMS, cal['chosen'])
check('c(E2) is estimated from S7 (needs 1.0) not set', abs(cal['flyers']['e2cm']['W20']['c'] - 1.0) < 1e-9)
_, _, r = run(d_e2=50.0)
check('verdict PAR: equal flyers (fault of the WIN case: E2 distance 60 -> 50)', r['verdict'] == 'C1-EQ PAR' and r['p2'], r)
_, _, r = run(d_e2=40.0)
check('verdict LOSE: E2 shorter than all', r['verdict'] == 'C1-EQ LOSE', r)
dc = {v: 50.0 for v in FAMS.values()}
dc['vb'] = 60.0
_, _, r = run(d_comp=dc)
check('verdict PARTIAL: one family equal, four beaten', r['verdict'] == 'C1-EQ PARTIAL' and r['labels']['VB'] == 'PAR', r)
dc['vb'] = 70.0
_, _, r = run(d_comp=dc)
check('verdict LOSE precedes PARTIAL when one family flies farther', r['verdict'] == 'C1-EQ LOSE' and r['labels']['VB'] == 'LOSE', r)
_, _, r = run(s8_hi_e2=45)
check('verdict CAL-FAIL: S8 lost 45 of 600 for E2 (7.5 %), whatever the distances', r['verdict'] == 'CAL-FAIL' and not r['p2'], r)
_, _, r = run(s8_hi_e2=30)
check('no CAL-FAIL at 30 of 600 lost (inside the x_max band; fault control)', r['p2'] and r['verdict'] == 'C1-EQ WIN', r)
# overconfident competitor needing c = 2: calibrated c near 2, honest E2 near 1 (draft 9 step 2)
cal, _, r = run(d_e2=60.0, comp_over={'iaer': 2.0}, d_comp={**{v: 50.0 for v in FAMS.values()}, 'iaer': 100.0})
check('competitor needing c = 2 gets c = 2, E2 stays at 1', abs(cal['flyers']['iaer']['W20']['c'] - 2.0) < 1e-9 and abs(cal['flyers']['e2cm']['W20']['c'] - 1.0) < 1e-9)
(sg7, t7), (sg8, t8) = mk()
cal = S.calibrate(t7, sg7, deff=1.0)
t8d = t8[~((t8.flyer == 'e2cm') & (t8.seed < 50000 + 40))]
_, r = S.judge(t8d, sg8, cal)
check('40 E2 non-entries at S8 -> CAL-FAIL (non-entry = lost)', r['verdict'] == 'CAL-FAIL' and not r['p2'], r)
_, r = S.judge(t8[~((t8.flyer == 'e2cm') & (t8.seed < 50000 + 20))], sg8, cal)
check('20 E2 non-entries at S8 stay inside the band (fault control)', r['p2'], r)
# map endpoints are reported; null map when no features
txt, _ = S.judge(t8, sg8, cal)
check('report holds P1, P2, VERDICT, M1 lines', all(k in txt for k in ('P1 farther', 'P2 careful', 'VERDICT', 'M1 COMMON')))

print('FAILED: ' + ', '.join(FAILS) if FAILS else 'ALL PASS')
if __name__ == "__main__":
    sys.exit(1 if FAILS else 0)
