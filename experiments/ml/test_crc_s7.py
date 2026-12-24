"""Planted tests of crc_s7.py: python -I experiments/ml/test_crc_s7.py. Synthetic stop curves on the real S7 segment table; no flight file needed."""
import json
import os
import sys

import numpy as np
import pandas as pd

H = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, H)
import crc_s7 as Z  # noqa: E402
import s78_eval as S  # noqa: E402

SEG = S.load_segments(os.path.join(H, '..', '..', 'data', 's7', 's7_segments.csv'))
FROZEN = json.load(open(os.path.join(H, '..', '..', 'analysis', 'staged', 'env', 'S7_calib_v5d.json')))
N = len(SEG)


def table(flyer, reach, need, rng):
    """Stop distance reach / c, lost while c < the flight's own need: a flyer whose bound is honest needs c about 1."""
    q = need * np.exp(0.25 * rng.standard_normal(N))
    r = pd.DataFrame({'seed': SEG.seed, 'flyer': flyer, 'cls': SEG['class'], 'kd1': 1.0 if flyer in ('e2cm5', 'e0cm5_pool') else 0.8 + 0.1 * rng.random(N), 'kd2': 0.9, 'ram1': 1 + rng.random(N)})
    base = reach * np.exp(0.3 * rng.standard_normal(N))
    cols = {}
    for W, m in ((20, 1.0), (50, 2.0)):
        for i, c in enumerate(S.CF):
            cols[f'ds{W}_{i + 1}'], cols[f'dg{W}_{i + 1}'] = m * base / c, (c < q).astype(float)
    return pd.concat([r, pd.DataFrame(cols)], axis=1)


def flights(entered=None):
    rows = []
    for f in Z.BUILDS:
        w = Z.FC.WLAW['pool'] if f.endswith('_pool') else (0.5, 5.0, 0.01)
        t = pd.DataFrame({'tag': 's7', 'seed': SEG.seed, 'flyer': f, 'exists': 1, 'readable': 1, 'log_finite': 1, 'cfg_sim_n': 0, 'entered': 1, 'nonentry_class': '', 'mode': 'flyer', 'n_law_app': 0,
                          'cal_present': int(f.startswith('crc5x')), 'tilt_max': 0.8, 'em_sig_h': w[0], 'em_tau_h': w[1], 'em_q_wbar': w[2], 'em0_sig_h': 0.5, 'em0_tau_h': 5.0, 'em0_q_wbar': 0.01})
        rows.append(t)
    fl = pd.concat(rows, ignore_index=True)
    if entered:
        fl.loc[fl.index[(fl.flyer == entered[0])][:entered[1]], 'entered'] = 0
    return fl


def world(r_own=100., r_n=70., r_x=85., seed=1):
    rng = np.random.default_rng(seed)
    names = ['e2cm5', 'e0cm5_pool'] + list(FROZEN['chosen'].values())
    ref = pd.concat([table(f, r_own if f == 'e2cm5' else 80., 0.6, rng) for f in names], ignore_index=True)
    ft = pd.concat([table('crc5n', r_n, 0.8, rng), table('crc5x_pool', r_x, 0.6, rng)], ignore_index=True)
    cal = dict(FROZEN, flyers={})
    for f in names:
        fd = S.FlyerData(ref, SEG, f)
        cal['flyers'][f] = {f'W{W}': S.calibrate_globals({f: fd}, FROZEN['margin'], W)[f] for W in S.WV}
    return ft, ref, cal


def names_failed(m):
    return [n for n, ok, _ in m if not ok]


ft, ref, cal = world()
fl = flights()
# 1. clean tables pass, the scale is the smallest grid value with at most 17 of 600 lost, the farther build is the opponent
assert FROZEN['margin']['a'] == 17 and names_failed(Z.mechanics(fl, ft, ref, SEG, cal, Z.FROZEN_SHA)) == []
res, lines = Z.freeze(ft, ref, SEG, cal, fl)
for f in Z.BUILDS:
    for W in S.WV:
        dg = ft[ft.flyer == f][[f'dg{W}_{i + 1}' for i in range(40)]].to_numpy()
        i = res['flyers'][f][f'W{W}']['idx']
        assert dg[:, i].sum() <= 17 < dg[:, i - 1].sum(), (f, W, i)
assert res['opponent'] == 'crc5x_pool' and res['ours'] == cal['flyers']['e2cm5'] and not res['weak'] and 'proposed next' in lines[-1]
want = ref[ref.flyer == 'e2cm5'].set_index('seed'), ft[ft.flyer == 'crc5x_pool'].set_index('seed')
i, j = cal['flyers']['e2cm5']['W20']['idx'] + 1, res['flyers']['crc5x_pool']['W20']['idx'] + 1
own = [(t[f'ds20_{k}'] * (t[f'dg20_{k}'] == 0)).sum() for t, k in zip(want, (i, j))]
assert abs(own[0] / own[1] - res['in_sample']['W20']['crc5x_pool'][0]) < 1e-12
print('1 clean run ok:', lines[-1])
# 2. a rival that flies farther stops the chain
ft2, ref2, cal2 = world(r_x=130.)
assert 'STOP' in Z.freeze(ft2, ref2, SEG, cal2, fl)[1][-1]
# 3. weak builds: 31 of 600 not in the final pass (30 is still accepted); non-entries count as lost
for n, weak in ((30, []), (31, ['crc5n'])):
    f3 = flights(('crc5n', n))
    t3 = ft.drop(ft.index[ft.flyer == 'crc5n'][:n])
    assert names_failed(Z.mechanics(f3, t3, ref, SEG, cal, Z.FROZEN_SHA)) == []
    r3, l3 = Z.freeze(t3, ref, SEG, cal, f3)
    assert r3['weak'] == weak and r3['flyers']['crc5n']['W20']['infeasible'] and ('WEAK' in l3[-1]) == bool(weak)
f4 = fl.copy(); f4['tilt_max'] = f4.tilt_max.astype(float); f4.loc[f4.index[:31], 'tilt_max'] = 2.0
assert Z.freeze(ft, ref, SEG, cal, f4)[0]['weak'] == ['crc5n']
print('2-3 stop rule and weak builds ok')


# 4. mechanics: every planted violation is caught by its own check
def edit(t, col, val, rows):
    t = t.copy(); t[col] = t[col].astype(object); t.loc[t.index[rows], col] = val
    return t


X = np.flatnonzero((fl.flyer == 'crc5x_pool').to_numpy())
cases = [('C0', fl.iloc[1:], ft, Z.FROZEN_SHA), ('C0', edit(fl, 'tag', 'crc', [3]), ft, Z.FROZEN_SHA), ('C1', edit(fl, 'log_finite', 0, [5]), ft, Z.FROZEN_SHA), ('C1', edit(fl, 'cfg_sim_n', 1, [5]), ft, Z.FROZEN_SHA),
         ('C2', fl, ft.iloc[1:], Z.FROZEN_SHA), ('L', edit(fl, 'n_law_app', 1, [2]), ft, Z.FROZEN_SHA), ('L', edit(fl, 'em_q_wbar', 0.01, [X[0]]), ft, Z.FROZEN_SHA), ('L', edit(fl, 'cal_present', 0, [X[4]]), ft, Z.FROZEN_SHA),
         ('E', fl, edit(ft, 'kd1', 1.0, [7]), Z.FROZEN_SHA), ('E', fl, edit(ft, 'ram1', 1.5, np.flatnonzero((ft.flyer == 'crc5n').to_numpy())), Z.FROZEN_SHA), ('R', fl, ft, 'x')]
for n, a, b, sha in cases:
    assert n in names_failed(Z.mechanics(a, b, ref, SEG, cal, sha)), n
bad = ref.copy(); bad.loc[bad.flyer == 'e2cm5', 'ds20_%d' % i] *= 1.001
assert names_failed(Z.mechanics(fl, ft, bad, SEG, cal, Z.FROZEN_SHA)) == ['R']
print('4 mechanics:', len(cases) + 1, 'planted violations caught')
print('test_crc_s7: ALL PASS')
