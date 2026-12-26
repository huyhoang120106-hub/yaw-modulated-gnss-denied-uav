"""Check V1 of RF_criteria.md, first half: a recorded simulated flight (rec5_<flyer>_<seed>.mat of analysis/diag_strong/diag_rec5.m) as the arrays rf_convert.raw() takes
from a real log (time stamps in whole microseconds, GNSS stamped late by a planted delay), through rf_convert.streams().   python3 -I rf_v1.py REC5.mat OUT.mat   then RF_V1.M"""
import os
import sys

import numpy as np
from scipy.io import loadmat, savemat

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rf_convert as C  # noqa: E402

LATE = 0.23                                                     # [s] TEST ONLY: planted GNSS delay
rec = loadmat(sys.argv[1], struct_as_record=False, squeeze_me=True)['rec']
M = np.asarray(rec.M, float); us = np.rint(M[0]*5000)*1e-6; g, b, m = np.isfinite(M[9]), np.isfinite(M[8]), np.isfinite(M[15])
n = us.size
d = dict(ti=us, gyro=M[1:4].T, acc=M[4:7].T, tg=us[g] + LATE, p=M[9:12, g], v=M[12:15, g], window=(us[g][0] + LATE, us[g][-1] + LATE), tb=us[b], zb=M[8, b], tm=us[m], zm=M[15:18, m].T, tq=us, q=np.tile([1., 0, 0, 0], (n, 1)),
         delay=LATE, g=9.80665, B=np.array([20., 0, 40.]), acc_id=0.)
# the record starts at a GNSS epoch; the simulated outage has no fix, so the window is carried to the end of the record by hand
o = C.streams(d, [us[g][-1] + LATE]); k0 = int(round(us[g][0]/C.DT)); N = int(round(us[-1]/C.DT)) - k0; grid = k0*C.DT + C.DT*np.arange(N + 1)
o['gyro'], o['acc'], o['n'] = C.resample(us, d['gyro'], grid), C.resample(us, d['acc'], grid), N
for q, t, z in (('b', us[b], M[8:9, b]), ('m', us[m], M[15:18, m])):
    k = np.rint((t - k0*C.DT)/C.DT).astype(int); o['k' + q], o['z' + q] = k[k >= 0], z[:, k >= 0]
o['zg'] = o['zg'] + M[9:12, g][:, :1]                            # streams() counts metres from the first fix, the flight from its own origin
o.update(k0=k0, head=np.interp(grid[1:], us, np.unwrap(M[7])))
savemat(sys.argv[2], o)
