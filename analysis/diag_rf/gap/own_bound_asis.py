"""How often a filter that trusts its own 95 % bound as it is (scale 1) passes the tolerance before it stops. Development half of RF, exploratory, nothing is tuned.
  python3 -I analysis/diag_rf/gap/own_bound_asis.py REPO"""
import sys
sys.path.insert(0, sys.argv[1] + '/experiments/ml')
import numpy as np, pandas as pd, reh_eval as R, rf_eval as E  # noqa: E402,E401
d = E.compass(pd.read_csv(sys.argv[1] + '/analysis/staged/env/RF_dev_outages.csv.gz', dtype={'vehicle': str, 'log_id': str}))[0]; keep = E.checks(d, 'dev')[1]
for W in (20, 50):
    print(f'+-{W//2} m, {keep.groupby(["log_id", "cut"]).ngroups} outages, {keep.vehicle.nunique()} vehicles')
    for f, q in keep.groupby('flyer'):
        G, ok, _, _ = R.curves(q, W); lost = (~ok).mean(0)
        print(f'  {f:12s} own bound as it is: lost {100*lost[9]:.1f} %, mean stop {np.minimum(G[:, 9], 60).mean():.1f} s; smallest scale with at most 5 % lost {(np.argmax(lost <= .05) + 1)/10:.1f}')
