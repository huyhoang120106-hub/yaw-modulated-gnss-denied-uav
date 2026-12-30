"""Planted tests of rf_scale.py: python -I experiments/ml/test_rf_scale.py. Synthetic outages only: error a t, own 95 % radius b t."""
import json
import os
import sys
import tempfile

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_eval as E  # noqa: E402
import rf_scale as R  # noqa: E402


def world(gain, seed, half, nv=100, sure=1., noise=.35):
    """gain: {flyer: error rate relative to E2}; every filter knows its own rate up to `noise`; sure > 1: all radii too small by this factor."""
    rng, rows = np.random.default_rng(seed), []
    ep = np.arange(1, 301) * R.EP
    for v in range(nv):
        for c in range(3):
            base = .5 * np.exp(.6 * rng.standard_normal())
            for f in E.FLYERS:
                a = base * gain.get(f, 1.) * np.exp(.2 * rng.standard_normal()); b = a * np.exp(noise * rng.standard_normal()) / sure
                r = dict(half=half, vehicle=f'v{v}', log_id=f'l{v}', cut=c, flyer=f, t_pre=320., t_move=90., v_std=2., gnss_after=0, pre95=1., e20=20 * a, e40=40 * a, e60=60 * a, nees40=2., logdet40=6., stop20=9., lost20=0, stop50=20., lost50=0, mag_sd=5.)
                for W in R.WS:
                    t = ep[ep * a >= W / 2]; r[f'tout{W}'] = t[0] if t.size else np.inf
                    r[f'g{W}'] = ' '.join(str(int(np.ceil(min(W / 2 / (s * b), 60.) / R.EP - 1e-9))) for s in R.C)
                rows.append(r)
    return pd.DataFrame(rows)


G = {'iaer1005': 1.5, 'iaer1005_q10': 1.7, 'vb5': 1.6, 'vb5_q05': 1.4, 'e0p_def': 2., 'e0p_def_hd': 1.8, 'crc5x_pool': 1.2}
dev = world(G, 1, 'dev'); s = R.calibrate(dev)
for W in R.WS:
    q = s[str(W)]; x, veh = R.load(dev); a = q['margin']['a']
    assert 0 < a <= .05 * 300 and q['opponent']['IAE'] == 'iaer1005' and q['opponent']['VB'] == 'vb5_q05' and q['opponent']['PX4'] == 'e0p_def_hd'
    for f in E.FLYERS:                                # by hand: the smallest scale, and one step below it loses too many
        i = round(q['flyers'][f]['c'] * 10) - 1; n = [(dev[dev.flyer == f][f'tout{W}'].to_numpy() <= np.array([int(g.split()[j]) for g in dev[dev.flyer == f][f'g{W}']]) * R.EP + 1e-9).sum() for j in (max(i - 1, 0), i)]
        assert n[1] <= a and (i == 0 or n[0] > a) and n[1] == q['flyers'][f]['lost'], (f, W, n, a)
    t = dev[dev.flyer == E.OURS][f'tout{W}'].to_numpy(); assert (t <= q['fixed'] + 1e-9).sum() <= a < (t <= q['fixed'] + R.EP + 1e-9).sum()
print('1 scales by hand ok')

r, L = R.judge(world(G, 2, 'test'), s)
assert all(r[W]['safe'] and r[W]['reading'].startswith('E2 stays safe longer') and abs(r[W]['VB']['ratio'] - 1.4) < .25 and r[W]['fixed']['lo'] > 1 for W in R.WS), L
assert not R.judge(world(G, 2, 'test', sure=1.6), s)[0][20]['safe']                               # the test half is less forgiving than dev: no claim
assert R.judge(world({**G, 'e0p_def_hd': .6}, 3, 'test'), s)[0][20]['reading'].startswith('E2 WORSE than PX4')
one = {f: 1. for f in E.FLYERS}; p = R.judge(world(one, 4, 'test'), R.calibrate(world(one, 5, 'dev')))[0][20]; assert p['reading'].startswith(('PARTLY', 'E2 WORSE')) and .85 < p['IAE']['ratio'] < 1.18, p
print('2 readings ok')

with tempfile.TemporaryDirectory() as t:
    dev.to_csv(t + '/d.csv', index=False); w = world(G, 2, 'test'); w.to_csv(t + '/t.csv', index=False); b = w.copy(); b.loc[0, 'gnss_after'] = 1; b.to_csv(t + '/b.csv', index=False)
    assert R.main(['--calibrate', t + '/d.csv', '--out', t + '/s.json']) == 0 and json.load(open(t + '/s.json')) == json.loads(json.dumps(s))
    assert R.main(['--judge', t + '/t.csv', '--scales', t + '/s.json']) == 0 and R.main(['--judge', t + '/b.csv', '--scales', t + '/s.json']) == 1
    assert R.main(['--calibrate', t + '/t.csv', '--out', t + '/x.json']) == 1 and not os.path.exists(t + '/x.json')      # the test half never sets a scale
for bad in (lambda x: x.assign(g20=x.g20.str.replace('^[0-9]+ ', '', regex=True)), lambda x: x.assign(g20=[' '.join(g.split()[::-1]) for g in x.g20]), lambda x: x.drop(index=3)):
    try:
        R.load(bad(dev)); raise AssertionError('a broken table was read')
    except SystemExit:
        pass
print('3 guards ok')
print('test_rf_scale: ALL PASS')
