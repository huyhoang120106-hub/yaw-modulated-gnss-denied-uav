#!/usr/bin/env python3
"""Tests of predict_eval.py on planted tables: each verdict, each rule broken alone, and the three stops (T0-T2)."""
import json, os, sys
import numpy as np
import pandas as pd
H = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, H)
import predict_eval as M

E, V, ENV = M.E, M.V, os.path.join(H, '..', '..', 'analysis', 'staged', 'env')
cal, riv, fz = (json.load(open(os.path.join(ENV, f))) for f in ('S7_calib_v5d.json', 'S7_rivals.json', 'PREDICT_frozen.json'))
rng = np.random.default_rng(3)
n = 360
seg = pd.DataFrame(dict(seed=np.arange(97001, 97361), source=np.repeat(['hartheim_z29', 'isabel_z10', 'fino1_z40'], 120), day=[f'd{i//3}' for i in range(n)]))
law = pd.DataFrame(dict(seed=seg.seed, law_sig=rng.uniform(.3, 2, n), law_T=rng.uniform(2, 15, n), law_q=np.exp(rng.uniform(np.log(.02), np.log(.4), n))))
law.loc[7, M.LAW] = np.nan                               # one drone never reached the final entry
LK = M.lock(law, fz)
FLT = pd.DataFrame([(s, f) for f in M.FL for s in seg.seed], columns=['seed', 'flyer'])
assert LK.D20.isna().sum() == 1


def world(bias=1.0, rival=.85, const=.9, simple=1.0, place_bias=1.0, noise=.12):
    """Truth = predicted x bias; every rival stops at `rival` of E2's gauge, the constant laws at `const`; the simple rule stops at `simple` of the gauge."""
    b = np.where(seg.source.str.startswith('fino1'), place_bias, 1.0)*bias*np.exp(noise*np.clip(np.random.default_rng(5).standard_normal(n), -2.5, 2.5))
    rows = []
    for f in M.FL:
        k = 1.0 if f == M.OURS else const if f in M.CONST else rival
        d = dict(seed=seg.seed, flyer=f, cls='light', **{c: law[c] for c in M.LAW})
        for W in E.WV:
            L, i = np.nan_to_num(LK[f'P{W}'].to_numpy()*b), cal['flyers'][f][f'W{W}']['idx']
            ds = np.outer(LK[f'D{W}'], k*(E.CF[i]/E.CF)**.5)
            d[f'L{W}'] = L
            d.update({f'ds{W}_{j+1}': ds[:, j] for j in range(40)})
            d.update({f'dg{W}_{j+1}': (ds[:, j] >= L).astype(float) for j in range(40)})
        rows.append(pd.DataFrame(d).drop(index=7))              # the export writes no row for it
    z = riv['rules']['W20'][f'{M.OURS}:wstd']
    ws = pd.DataFrame(dict(flyer=M.OURS, seed=seg.seed, s60=(LK.D20*simple/z['k'])**(-1/z['p'])))      # the wind spread that makes the simple rule stop there at +-10 m
    return pd.concat(rows, ignore_index=True), ws


def run(locked=LK, frozen=fz, fl=FLT, **kw):
    df, ws = world(**kw)
    return M.judge(df, ws, seg, fl, locked, frozen, cal, riv, out=lambda *_: None)[20]


r = run(simple=.9)
assert r['verdict'] == 'HEADLINE' and r['S3'] == 'BEATEN', r
r = run(simple=1.9)                                     # the simple rule goes too far and loses flights: beaten although longer
assert r['S3'] == 'BEATEN' and r['verdict'] == 'HEADLINE', r
r = run(simple=1.0)
assert r['S3'] == 'LEVEL' and r['verdict'] == 'SECOND CONTRIBUTION', r
r = run(simple=1.08)
assert r['S3'] == 'WORSE' and r['verdict'] == 'PARAGRAPH', r
r = run(rival=1.02, simple=.9)
assert not r['S2'] and r['S2b'] and r['verdict'] == 'PARAGRAPH', r
r = run(const=1.02, simple=.9)
assert r['S2'] and not r['S2b'] and r['verdict'] == 'PARAGRAPH', r
r = run(place_bias=1.4, simple=.9)                      # wrong at one place only
assert not r['F1'] and r['S1'] and r['verdict'] == 'DROPPED', r
r = run(place_bias=.6, simple=.9)                       # the predicted distance is too long at one place: flights are lost there
assert not r['S1'] and r['verdict'] == 'DROPPED', r
flat = dict(fz, one_number={k: 1e9 for k in fz['one_number']})
assert run(frozen=flat, simple=.9)['F2']
df, ws = world(simple=.9)
near = df.copy()                                        # truth = one number: the formula must not pass F2
near.loc[near.flyer == M.OURS, 'L20'] = fz['one_number']['W20']
assert not M.judge(near, ws, seg, FLT, LK, fz, cal, riv, out=lambda *_: None)[20]['F2']


def stops(tag, df=df, seg=seg, fl=FLT, locked=LK, frozen=fz):
    try:
        M.judge(df, ws, seg, fl, locked, frozen, cal, riv, out=lambda *_: None)
    except ValueError as e:
        assert tag in str(e), e
        return
    raise AssertionError(tag + ' not raised')


stops('T0', fl=FLT[~((FLT.flyer == 'vb5') & (FLT.seed == 97007))])
stops('T0', seg=seg.assign(source='fino1_z40'))
bad = df.copy()
bad.loc[(bad.flyer == M.OURS) & (bad.seed == 97010), 'law_T'] *= 1.001
stops('T1', df=bad)
stops('T2', locked=LK.assign(D20=LK.D20*1.01))
stops('another version', frozen=dict(fz, QA=.01))
assert (M.limit(360, cal), M.limit(120, cal)) == (21, 8)
assert (np.diff(M.growth(law[M.LAW].head(5))[1], axis=0) > -1e-9).all()    # the error never shrinks without GNSS
ok = LK.D20.notna()
assert (LK.D20 < LK.P20)[ok].all() and (LK.P20 < LK.P50)[ok].all()
print('test_predict_eval: PASS')
