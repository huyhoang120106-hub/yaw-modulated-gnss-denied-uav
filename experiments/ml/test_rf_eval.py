"""Planted tests of rf_eval.py: python -I experiments/ml/test_rf_eval.py. Synthetic outages only."""
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_eval as Z  # noqa: E402


def world(rel, nees=1.0, nv=40, seed=3, half='test'):
    """rel: {flyer: error relative to E2 (default 1)}; nees: E2's error^2 over its own variance (2 = ideal mean)."""
    rng, rows = np.random.default_rng(seed), []
    for v in range(nv):
        for c in range(1 + v % 3):
            base = 12 * np.exp(.5 * rng.standard_normal())
            for f in Z.FLYERS:
                e = base * rel.get(f, 1.) * np.exp(.3 * rng.standard_normal())
                k = 2 * rng.chisquare(2) / 2 * (nees if f == Z.OURS else 1.)
                rows.append(dict(half=half, vehicle=f'v{v}', log_id=f'l{v}', cut=c, flyer=f, t_pre=320., t_move=90., v_std=2., gnss_after=0, pre95=1.5, e20=e / 2, e40=e, e60=1.6 * e, nees40=k, logdet40=6.,
                                 stop20=18., lost20=int(rng.random() < .03), stop50=40., lost50=0, mag_sd=5. + v % 7))
    return pd.DataFrame(rows)


def failed(d, half='test'):
    return [n for n, ok, _ in Z.checks(d, half)[0] if not ok]


RIV = {'iaer1005': 1.9, 'iaer1005_q10': 2.1, 'vb5': 2.2, 'vb5_q05': 1.9, 'e0p_def': 1.8, 'e0p_def_hd': 1.7}
d = world(RIV)
assert failed(d) == []
r, L = Z.evaluate(Z.checks(d, 'test')[1])
assert r['reading'].startswith('CONFIRMED') and r['IAE']['flyer'] == 'iaer1005' and r['VB']['flyer'] == 'vb5_q05' and r['Crocoll']['label'] == 'LEVEL' and r['F3'] != 'BETTER', r      # equal bounds: taking the better of two constant laws can only cost E2
g = d[d.flyer == 'iaer1005'].e40.clip(2, 500).to_numpy() / d[d.flyer == Z.OURS].e40.clip(2, 500).to_numpy()
own = np.exp(pd.Series(np.log(g)).groupby(d[d.flyer == Z.OURS].vehicle.to_numpy()).mean().mean())      # every vehicle counts once, whatever its number of outages
assert abs(own - r['IAE']['ratio']) < 1e-12
print('1 CONFIRMED world ok')

assert Z.evaluate(world({**RIV, 'e0p_def_hd': .6}))[0]['reading'].startswith('NOT CONFIRMED: E2 worse than PX4')
assert 'bound is too small' in Z.evaluate(world(RIV, nees=6.))[0]['reading']
assert Z.evaluate(world({**RIV, 'vb5_q05': 1.}))[0]['reading'].startswith('PARTLY')
q = world({**RIV, 'e0cm5_pool': 1.6, 'e0cm5_dev': 1.6, 'crc5x_pool': .6}); s = Z.evaluate(q)[0]
assert s['constant law']['label'] == 'BETTER' and s['Crocoll']['label'] == 'WORSE' and s['reading'].startswith('CONFIRMED')      # Crocoll is printed, not part of the reading
h = world(RIV); h.loc[h.flyer.isin(Z.FAM['constant law']), 'nees40'] *= 8; assert Z.evaluate(h)[0]['F3'] == 'BETTER'
b = world(RIV); b.loc[(b.flyer == Z.OURS) & (b.vehicle < 'v2'), ['e40', 'nees40']] = np.nan      # a diverged filter counts as 500 m and outside, it is not dropped
assert Z.evaluate(b)[0]['IAE']['ratio'] < .6 * r['IAE']['ratio'] and not Z.evaluate(b)[0]['F2']
print('2 other readings ok')

x = d.copy(); x.loc[5, 'gnss_after'] = 1; assert failed(x) == ['C1']
assert failed(d.drop(index=7)) == ['C0'] and failed(d, 'dev') == ['C0'] and failed(world(RIV, nv=29)) == ['C4']
for col, val in (('t_pre', 299.), ('t_move', 59.), ('v_std', 1.4)):
    x = d.copy(); x.loc[x.vehicle == 'v1', col] = val; assert failed(x) == ['C2'], col
x = d.copy(); x.loc[(x.vehicle == 'v5') & (x.flyer == 'vb5'), 'pre95'] = 9.; ck, k = Z.checks(x, 'test')
assert all(o for _, o, _ in ck) and 'v5' not in set(k.vehicle) and set(k.groupby(Z.KEY).size()) == {len(Z.FLYERS)}      # dropped for every flyer
x.loc[(x.vehicle < 'v2') & (x.flyer == 'vb5'), 'pre95'] = np.nan; assert 'C3' in failed(x)
print('3 checks: planted violations caught')

x = d.copy(); x.loc[x.vehicle == 'v7', 'mag_sd'] = 20.01; x.loc[x.vehicle == 'v9', 'mag_sd'] = np.nan; x.loc[x.vehicle == 'v11', 'mag_sd'] = 20.
k, (o, n, nv) = Z.compass(x); assert not {'v7', 'v9'} & set(k.vehicle) and 'v11' in set(k.vehicle) and nv == 2 and o == 2 + 1 and n == len(d) // len(Z.FLYERS), (o, n, nv)
x.loc[x.index[3], 'mag_sd'] = 50.
try:
    Z.compass(x); raise AssertionError('two compass values in one outage')
except SystemExit:
    pass
import contextlib, io, tempfile  # noqa: E401, E402
x = d.copy(); v = x.vehicle.isin([f'v{i}' for i in range(6)]); x.loc[v, 'mag_sd'] = 60.; x.loc[v & (x.flyer == 'e0p_def_hd'), 'pre95'] = 200.      # bad compasses break one filter: the old rules give no result, R8 does
with tempfile.TemporaryDirectory() as t:
    x.to_csv(t + '/a.csv', index=False); b = io.StringIO()
    with contextlib.redirect_stdout(b):
        assert Z.main(['--table', t + '/a.csv', '--half', 'test']) == 0
b = b.getvalue(); assert 'READING (RF_criteria.md Section 6): CONFIRMED' in b and 'NO RESULT' in b.split('WITHOUT R8')[1], b
print('4 compass rule R8 ok')
print('test_rf_eval: ALL PASS')
