"""The two constant wind laws tuned offline for the rivals of the run fc (analysis/staged/env/FC_criteria.md Section 2), from the laws E2 v5 identified on the S7 calibration segments.

  python3 -I s7_const_law.py --export s7v5b_features.csv     writes analysis/staged/env/S7_e2_laws.csv (once)
  python3 -I s7_const_law.py                                 prints the constants of config/p3n_wlaw.m from that file

med   the median of sigma, T and q over the flights
pool  the ONE law whose structure function D(tau) = 2 sigma^2 (1 - exp(-tau / T)) + q^2 tau fits the MEAN of the flights' own D(tau) (least squares on log D at E2's 16 lags): the constant
      that is right on average over all calibration flights, so the windy flights weigh more than in the median
S7 calibration segments only; no truth, no dev and no test segment enters.
"""
import argparse
import os

import numpy as np
import pandas as pd
from scipy.optimize import least_squares

HERE = os.path.dirname(os.path.abspath(__file__))
CSV = os.path.join(HERE, '..', '..', 'analysis', 'staged', 'env', 'S7_e2_laws.csv')
LAGS = np.array([1, 2, 3, 5, 7, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300], float)      # experiments/p2/e1g_params.m e2_lags


def sf(s, T, q):
    return 2 * s * s * (1 - np.exp(-LAGS / T)) + q * q * LAGS


def constants(d):
    x = d[['law_sig', 'law_T', 'law_q']].to_numpy(float)
    med = np.median(x, axis=0)
    D = np.mean([sf(*r) for r in x], axis=0)
    r = least_squares(lambda u: np.log(sf(*np.exp(u))) - np.log(D), np.log(np.maximum(med, 1e-3)), xtol=1e-14, ftol=1e-14, gtol=1e-14)
    return med, np.exp(r.x), float(np.max(np.abs(r.fun)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--export')
    a = ap.parse_args()
    if a.export:
        f = pd.read_csv(a.export)
        f = f[f.flyer == 'e2cm5'][['seed', 'cls', 'law_sig', 'law_T', 'law_q']].dropna().sort_values('seed')
        assert f.seed.between(94001, 94600).all() and f.seed.is_unique
        f.to_csv(CSV, index=False, float_format='%.6g')
    d = pd.read_csv(CSV)
    med, pool, res = constants(d)
    print(f'{len(d)} flights')
    print('med   sigma %.4f  T %.4f  q %.5f' % tuple(med))
    print('pool  sigma %.4f  T %.4f  q %.5f  (largest log residual %.3f)' % (*pool, res))


if __name__ == '__main__':
    main()
