#!/usr/bin/env python3
"""Tests of xsite_eval.py on planted tables: a filter whose bound holds everywhere, one whose bound fails where the wind differs, one that is safe but short."""
import os, sys
import numpy as np
import pandas as pd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import xsite_eval as X

C = X.E.CF


def world(seed0, rng, shift):
    """600 segments (276 / 276 / 48 as S7), 4 per day. shift: factor on the motus stop distance relative to the true one for a filter that does not adapt."""
    site = np.array(['wfip2']*276 + ['asit']*276 + ['motus']*48)
    seg = pd.DataFrame(dict(seed=seed0 + np.arange(600), source=[s + '_a' for s in site], day=[f'{seed0}{i//4}' for i in range(600)]))
    seg['class'] = np.array(['light', 'moderate', 'strong'])[np.arange(600) % 3]
    seg['site'] = site
    rows = []
    for f in X.FL:
        r = np.exp(.25*rng.standard_normal(600))                   # true distance / own stop distance at c = 1, median 1.6
        L = 100*r
        own = 100/1.6*np.ones(600)
        if f in X.PUB + X.STRONG:
            own = np.where(site == 'motus', own/shift, own)         # stops relatively early in the mild wind, so motus asks for a smaller scale
        if f in X.PX4:
            own, L = own*.7, L*.7                                  # safe everywhere, but its error grows faster: shorter at every scale
        ds = own[:, None]/C[None]**.5
        d = dict(seed=seg.seed, flyer=f, cls=seg['class'])
        for W in (20, 50):
            for j in range(40):
                d[f'ds{W}_{j+1}'], d[f'dg{W}_{j+1}'] = ds[:, j], (ds[:, j] > L).astype(float)
        rows.append(pd.DataFrame(d))
    return seg, pd.concat(rows, ignore_index=True)


def run(shift, seed=0):
    rng = np.random.default_rng(seed)
    (sa, fa), (sb, fb) = world(94001, rng, shift), world(93201, rng, shift)
    A, B = X.Set(fa, sa), X.Set(fb, sb)
    assert all(v for _, v, _ in X.checks(sa, sb, fa, fb, A, None))
    homes = {h: ((sa.site == h).to_numpy(), (sb.site != h).to_numpy()) for h in X.SITES}
    T = X.transfer(A, B, 20, homes, reps=300)
    # the point row against a plain loop, one flyer and one home
    f, h = 'vb5', 'motus'
    i = X.E.pick_global(A.F[f].lost[20][homes[h][0]], int(np.floor(17/600*homes[h][0].sum())))[0]
    j = list(homes).index(h)
    assert T[f]['idx'][0, j] == i
    assert abs(T[f]['loss'][0, j] - B.F[f].lost[20][homes[h][1], i].mean()) < 1e-12
    assert abs(T[f]['dist'][0, j] - B.F[f].S[20][homes[h][1], i].mean()) < 1e-9
    K = X.control(A, B, 20, reps=300)
    return T, K, X.claims(T, K, homes)[0]


T, K, c = run(2.5)
assert c['C2'] and c['C3'] and c['C4'] and c['C5'], c
T, K, c = run(1.0)                              # no filter is shifted: no claim against the rivals
assert not c['C2'] and not c['C3'] and not c['C5'] and c['verdict'] == 'NONE', c
# a table in which no scale is allowed takes the last scale; the rate rounds down
assert X.pick(np.array([[3, 2, 2], [5, 1, 0]]), np.array([48, 48])).tolist() == [2, 1]
# the same day in both sets stops the evaluation
rng = np.random.default_rng(1)
sa, fa = world(94001, rng, 1)
sb = sa.assign(seed=sa.seed - 800)
assert not X.checks(sa, sb, fa, fa, X.Set(fa, sa), None)[0][1]
print('test_xsite_eval: OK')
