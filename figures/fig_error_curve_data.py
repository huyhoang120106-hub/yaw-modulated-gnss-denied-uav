"""Median distance flown without GNSS until the true horizontal error first exceeds a tolerance, S8 test flights (no stop rule); the curve behind figures/fig_error_curve.py.

  python3 -I figures/fig_error_curve_data.py <dir with s8_<flyer>_<seed>.mat> <dir with the crc5x_pool files> <s8_features.csv> <crc s8_features.csv> <out.csv>

Same definition as L20 / L50 of P3N_EXPORT_EVAL (table T3 of S8): distance from the final entry; a flight that never enters counts 0 m; a flight that never exceeds counts its last distance.
Checked here against the exported L20 and L50 of every flight.
"""
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
import pandas as pd
import scipy.io as sio

TOL = np.arange(3, 28)                  # [m] tolerances of the curve
FLYERS = ('e2cm5', 'crc5x_pool', 'e0p_def_cm', 'vb5', 'iaer1005')
SEEDS = range(93201, 93801)


def one(a):
    f, s, d = a
    r = sio.loadmat(f'{d}/s8_{f}_{s}.mat', squeeze_me=True, struct_as_record=False)['r']
    if int(r.entered) != 1:
        return f, s, np.zeros(len(TOL))
    te, e = float(r.events.t_entry) - float(r.events.t_loss) - 1e-6, r.env          # NUMERIC: rounding of the difference of two times
    k = np.flatnonzero(e.t >= te)
    if not k.size:
        return f, s, np.zeros(len(TOL))
    b = np.flatnonzero(e.t <= te + 2e-6)
    p0 = e.pt[:, b[-1] if b.size else k[0]]
    dk, err = np.hypot(*(e.pt[:, k] - p0[:, None])), e.e[1, k]
    return f, s, np.array([dk[np.argmax(err > w)] if (err > w).any() else dk[-1] for w in TOL])


if __name__ == '__main__':
    mats, crc, x1, x2, out = sys.argv[1:6]
    with ProcessPoolExecutor() as ex:
        rows = list(ex.map(one, [(f, s, crc if f == 'crc5x_pool' else mats) for f in FLYERS for s in SEEDS], chunksize=50))
    L = pd.DataFrame([dict(flyer=f, seed=s, **{f'w{w}': v for w, v in zip(TOL, x)}) for f, s, x in rows]).set_index(['flyer', 'seed'])
    ref = pd.concat([pd.read_csv(p, usecols=['flyer', 'seed', 'L20', 'L50']) for p in (x1, x2)]).set_index(['flyer', 'seed']).reindex(L.index).fillna(0)
    print('largest difference to the export [m]: L20 %.3f, L50 %.3f' % ((L.w10 - ref.L20).abs().max(), (L.w25 - ref.L50).abs().max()))
    print('flights that differ by more than 1 cm: %d of %d' % (((L.w10 - ref.L20).abs() > 0.01).sum() + ((L.w25 - ref.L50).abs() > 0.01).sum(), 2*len(L)))
    m = L.groupby('flyer').median().T
    m.index = [int(i[1:]) for i in m.index]
    m.rename_axis('tolerance_m')[list(FLYERS)].round(1).to_csv(out)
    print(m.loc[[5, 10, 15, 20, 25], list(FLYERS)].round(0).to_string())
