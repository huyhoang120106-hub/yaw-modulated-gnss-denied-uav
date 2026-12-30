"""Planted readings and check violations for ss_eval.py; no log, no filter."""
import io
import os
import sys
import tempfile
from contextlib import redirect_stdout

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_eval as E  # noqa: E402
import ss_eval as S  # noqa: E402


def make(gain=1.12, n=80, sd=.3, stage='test', dev_gain=None, seed=0, **bad):
    g, R = np.random.default_rng(seed), []
    for v in range(n):
        for c in range(2):
            b = 20*np.exp(g.normal(0, .8)); z = dict(vehicle=f'v{v}', log_id=f'l{v}', cut=300. + 100*c, half=stage, group='dev' if stage == 'dev' else 'AB'[v % 2], t_pre=300. + 100*c, t_move=100., v_std=2., gnss_after=0, pre95=1., mag_sd=5., vm=5.*(v % 3 > 0), yaw_dev=5., dv=1.)
            for f in E.FLYERS:
                k = 1. if f == E.OURS else {'e0cm5_pool': gain, 'e0cm5_dev': dev_gain or gain*1.02}.get(f, 1.5); e = b*k*np.exp(g.normal(0, sd))
                R.append(dict(z, flyer=f, e20=e/3, e40=e, e60=2*e, nees40=2., logdet40=5., stop20=10., lost20=0, stop50=20., lost50=0))
    d = pd.DataFrame(R)
    for k, x in bad.items():
        d.loc[d.index[:len(E.FLYERS)*(40 if k == 'pre95' else 1)], k] = x
    return d


def run(d, stage='test'):
    with tempfile.TemporaryDirectory() as t:
        p = os.path.join(t, 'x.csv'); d.to_csv(p, index=False); b = io.StringIO()
        with redirect_stdout(b):
            c = S.main(['--table', p, '--stage', stage])
    return c, b.getvalue()


ok = []
c, o = run(make(1.25)); ok += [c == 0 and 'READING (SS_criteria.md Section 5): LEARNING HELPS' in o and 'group A' in o and 'hover' in o and 'without R8' in o]
c, o = run(make(1.0, dev_gain=1.)); ok += [c == 0 and 'NOT SHOWN' in o]
c, o = run(make(.8)); ok += [c == 0 and 'LEARNING HURTS' in o]
c, o = run(make(1.4, dev_gain=1.0)); ok += [c == 0 and 'NOT SHOWN' in o and 'constant law (e0cm5_dev)' in o]                 # the stronger constant law is the opponent
c, o = run(make(1.2, n=40, stage='dev'), 'dev'); ok += [c == 0 and 'GO: stage T is opened' in o]
c, o = run(make(1.0, n=40, stage='dev'), 'dev'); ok += [c == 0 and 'STOP: learning' in o]
c, o = run(make(n=59)); ok += [c == 1 and 'C4 FAIL' in o and 'MEASURE' not in o]
for k, x in dict(yaw_dev=16., dv=1.6, gnss_after=1, t_pre=299., pre95=4., group='dev').items():
    c, o = run(make(**{k: x})); ok += [c == 1 and 'MEASURE' not in o]
d = make(1.25); d.loc[d.vehicle.isin([f'v{i}' for i in range(10)]), 'mag_sd'] = 30.; c, o = run(d); ok += [c == 0 and 'R8 compass: 20 of 160 outages out' in o and '70 vehicles, 140' in o]
c, o = run(make().iloc[1:]); ok += [c == 1 and 'C0 FAIL' in o]
c, o = run(make(stage='dev'), 'test'); ok += [c == 1]
p = make(1.3, sd=1e-9); r = S.ratio(p, 'e0cm5_pool'); ok += [abs(r[0] - 1.3) < 1e-6, abs(S.ratio(p, 'iaer1005', 'e20')[0] - 1.5) < .05, E.N_VEH == 30]
print('test_ss_eval: ' + (f'ALL PASS ({len(ok)})' if all(ok) else f'FAIL {[i for i, x in enumerate(ok) if not x]}'))
sys.exit(0 if all(ok) else 1)
