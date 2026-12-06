"""Stage A1, light class: wind-prediction floor from measured MoTUS wind (A1_criteria.md).
Best linear predictor of the 2D integral Y(t) = int_0^t w (t = 1 ... 300 s) given the past 60 s
of 1 Hz means, fitted on the calibration/dev days of odd rank (median 10-min mean), evaluated on
the even-rank days. Starts every 30 s. Also the 'hold the last 1 s wind' predictor.
Writes results/a1/motus_floor.csv: day, start, T20, T50 (first passage of |e| > W/2, s; 300 =
censored) for the linear predictor and for the hold predictor.
Usage: python3 empirical_floor.py
"""
import csv

import numpy as np

FS, PAST, HOR, STEP = 20, 60, 300, 30
rows = [r for r in csv.DictReader(open('data/motus_days.csv')) if r['split'].startswith('calibration')]
rows.sort(key=lambda r: (float(r['median_10min_mean_20m']), r['day']))
train = [r['day'] for i, r in enumerate(rows) if i % 2 == 0]
test = [r['day'] for i, r in enumerate(rows) if i % 2 == 1]


def samples(day):
    a = np.loadtxt('results/wpn_motus/motus_%s_anem7.csv' % day, delimiter=',')
    n = a.shape[0]//FS
    w = a[:n*FS, :2].reshape(n, FS, 2).mean(1)          # 1 Hz means
    ok = a[:n*FS, 2].reshape(n, FS).mean(1) >= 0.9
    X, Y, H = [], [], []
    for k in range(PAST, n - HOR, STEP):
        if not ok[k - PAST:k + HOR].all():
            continue
        X.append(np.concatenate([w[k - PAST:k].ravel(), [1.0]]))
        Y.append(np.cumsum(w[k:k + HOR], axis=0).ravel())   # Y(t) for t = 1..HOR, 2 comps
        H.append(np.cumsum(np.repeat(w[k - 1:k], HOR, 0), axis=0).ravel())
    return np.array(X), np.array(Y), np.array(H)


def first_passage(E):
    e = np.hypot(E[:, :, 0], E[:, :, 1])
    out = []
    for W in (20, 50):
        hit = e > W/2
        t = np.where(hit.any(1), hit.argmax(1) + 1, HOR)
        out.append(t)
    return out


Xs, Ys = [], []
for d in train:
    X, Y, _ = samples(d)
    Xs.append(X)
    Ys.append(Y)
B, *_ = np.linalg.lstsq(np.vstack(Xs), np.vstack(Ys), rcond=None)
out = []
for d in test:
    X, Y, H = samples(d)
    E = (Y - X @ B).reshape(len(X), HOR, 2)
    Eh = (Y - H).reshape(len(X), HOR, 2)
    t20, t50 = first_passage(E)
    h20, h50 = first_passage(Eh)
    for i in range(len(X)):
        out.append((d, i, t20[i], t50[i], h20[i], h50[i]))
with open('results/a1/motus_floor.csv', 'w') as fh:
    fh.write('day,start,T20_floor,T50_floor,T20_hold,T50_hold\n')
    for r in out:
        fh.write('%s,%d,%d,%d,%d,%d\n' % r)
a = np.array([r[2:] for r in out], float)
print('train days %d, test days %d, test starts %d' % (len(train), len(test), len(out)))
print('median T [s]: floor W20 %.0f W50 %.0f | hold W20 %.0f W50 %.0f' % tuple(np.median(a, 0)))
print('censored at %d s: floor %d / %d, hold %d / %d' % ((HOR,) + tuple((a == HOR).sum(0))))
