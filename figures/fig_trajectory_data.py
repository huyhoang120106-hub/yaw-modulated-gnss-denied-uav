"""Position error 40 s after the final GPS loss, 600 S8 segments x 5 algorithms (NaN: the flight has no sample within 1 s of 40 s).
python3 -I figures/fig_trajectory_data.py <dir of s8 .mat> <dir of crc5x_pool .mat> <out.csv>"""
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
import pandas as pd
import scipy.io as sio

FLYERS = ['e2cm5', 'crc5x_pool', 'iaer1005', 'vb5', 'e0p_def_cm']


def one(a):
    f, s, d = a
    r = sio.loadmat(f'{d}/s8_{f}_{s}.mat', squeeze_me=True, struct_as_record=False)['r']
    t = r.t - (r.events.t_entry - r.events.t_loss)
    k = np.argmin(np.abs(t - 40))
    return s, f, np.hypot(*(r.x_true[:2, k] - r.x_hat[:2, k])) if abs(t[k] - 40) < 1 else np.nan


if __name__ == '__main__':
    todo = [(f, s, sys.argv[2] if f == 'crc5x_pool' else sys.argv[1]) for f in FLYERS for s in range(93201, 93801)]
    with ProcessPoolExecutor() as p:
        d = pd.DataFrame(p.map(one, todo, chunksize=50), columns=['seed', 'flyer', 'err'])
    d.pivot(index='seed', columns='flyer', values='err')[FLYERS].round(2).to_csv(sys.argv[3])
