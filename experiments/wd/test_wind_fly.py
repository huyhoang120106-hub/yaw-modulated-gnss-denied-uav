"""Test of wind_fly.py, rule H (S7_data_criteria.md section 2), synthetic winds only. Run: python3 -I experiments/wd/test_wind_fly.py"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wind_fly as F  # noqa: E402

fs, n = 20.0, 32000


def const(north=0.0, east=0.0, down=0.0):
    return np.tile(np.array([[north], [east], [down]], float), (1, n))


# 1 constants: the two limits of section 2 (14.68 m/s and 23.33 m/s), computed from the sourced inputs
assert abs(F.V45 - 14.68) < 0.01, F.V45
assert abs(F.T_MAX - 210.8) < 0.1, F.T_MAX
lim_h = math.sqrt(math.sqrt(F.T_MAX**2 - (F.M*F.G)**2)/F.D2)
assert abs(lim_h - 23.33) < 0.01, lim_h
assert abs(F.WIN_S - 1.0) < 1e-12
print('test_wind_fly 1: V45 = %.3f m/s, T_max = %.2f N, horizontal gust limit %.3f m/s' % (F.V45, F.T_MAX, lim_h))

# 2 zero wind: hover thrust m g; steady wind below / above V45
r = F.fly_check(const(), fs)
assert r['fly_ok'] and abs(r['peak_thrust_N'] - F.M*F.G) < 1e-9 and r['mean_horizontal_wind'] == 0
assert F.fly_check(const(east=14.6), fs)['fly_ok']
r = F.fly_check(const(north=14.8), fs)
assert not r['h1'] and r['h2'] and not r['fly_ok'], r              # strong steady wind: tilt limit, not thrust
r = F.fly_check(const(north=-9.0, east=-12.0), fs)                  # 15 m/s from any direction (sign and axis do not matter)
assert not r['h1'] and abs(r['mean_horizontal_wind'] - 15.0) < 1e-9
print('test_wind_fly 2: hover thrust m g, steady 14.6 passes, 14.8 and 15 (3-4-5 vector) fail H1 only')

# 3 gust: a zero-mean +-25 m/s burst of 1.5 s fails H2 only; 23.2 passes, 23.5 fails; a 0.2 s spike of 40 m/s is filtered by the 1 s window
def burst(a, dur_s):
    w = const()
    k = int(dur_s*fs)
    w[0, 5000:5000 + k] = a
    w[0, 5000 + k:5000 + 2*k] = -a
    return w


r = F.fly_check(burst(25.0, 1.5), fs)
assert r['h1'] and not r['h2'] and not r['fly_ok'] and r['mean_horizontal_wind'] < 1e-9, r
assert F.fly_check(burst(23.2, 1.5), fs)['fly_ok']
assert not F.fly_check(burst(23.5, 1.5), fs)['h2']
w = const()
w[0, 7000:7004] = 40.0                                              # 4 samples = 0.2 s
assert F.fly_check(w, fs)['fly_ok']
print('test_wind_fly 3: +-25 m/s burst fails H2 only, 23.2 passes, 23.5 fails, a 0.2 s spike of 40 m/s is filtered')

# 4 vertical component (NED down positive): the wind adds to the weight when it blows down, subtracts when it blows up
up, dn = F.fly_check(const(down=-10.0), fs)['peak_thrust_N'], F.fly_check(const(down=10.0), fs)['peak_thrust_N']
assert abs(up - (F.M*F.G - F.D2*100)) < 1e-9 and abs(dn - (F.M*F.G + F.D2*100)) < 1e-9
print('test_wind_fly 4: vertical wind 10 m/s: thrust %.2f N (up) and %.2f N (down), hover %.2f N' % (up, dn, F.M*F.G))

# 5 moving mean against a direct convolution, and input checks
x = np.random.default_rng(3).normal(size=(3, 500))
ref = np.array([[x[j, i:i + 20].mean() for i in range(481)] for j in range(3)])
assert np.allclose(F.moving_mean(x, 20), ref)
for bad in (np.zeros((2, n)), np.zeros((3, 5))):
    try:
        F.fly_check(bad, fs)
        raise AssertionError('bad shape accepted')
    except ValueError:
        pass
print('test_wind_fly 5: moving mean equals the direct window mean, wrong shapes rejected')
print('test_wind_fly: pass')
