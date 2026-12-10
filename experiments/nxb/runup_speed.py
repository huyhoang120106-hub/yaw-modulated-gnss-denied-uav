"""Run-up speed test on a colleague's simulator (github.com/nxbnxb1/gnss-denied-uav-wind-relearn, pinned commit in
.github/workflows/nxb.yml; that code is checked out at run time and never copied into this repository).

Question (criteria: docstring of runup_eval.py; results are reported in the chat only, user 2026-12-10): does the vehicle go farther blind only because the
run-up is flown at the blind speed and heading, so that the filter's wind estimate absorbs the drag-model error
(true drag / model drag up to +-15 %), which then cancels in the blind leg?

Design: the straight-on vehicle of that study (default EKF3-style filter, no AI, no pattern), Dryden wind. Per seed:
one wind series and one truth draw; the lead-in is flown once; then a 120 s straight run-up with GNSS at V_run, then
GNSS is lost and the vehicle flies blind on the same heading at V_blind; V_run, V_blind in {5, 11} m/s (all 4 pairs
from copies of the same state). Each seed is flown twice with the same random draws: drag error as in that study
('err') and drag model exact ('exact', true drag = model drag).

Usage: python runup_speed.py <nxb repo dir> <shard> <n_shards> <n_seeds> <out.csv>"""
import csv
import sys

import numpy as np

NXB, SHARD, NSH, NSEED, OUT = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
sys.path.insert(0, NXB)
from sim import flight as F          # noqa: E402  (the colleague's simulator)
from sim.nav import K_NOM            # noqa: E402
from sim.wind import Wind            # noqa: E402

F.HALF_W = (10.0, 50.0, 100.0)       # CHECK: half corridor widths: W = 20 m added to the study's W = 100 / 200 m
V_RUN = (5.0, 11.0)                  # CHECK: run-up speeds [m/s] (11 m/s = that study's blind speed V_HI)
V_BLIND = (5.0, 11.0)                # CHECK: blind speeds [m/s]
T_RUN = 120.0                        # CHECK: run-up with GNSS [s] (that study's longest run-up)
T_MAX = 900.0                        # CHECK: blind time limit [s] (censored after it)

rows = []
for seed in range(SHARD, NSEED, NSH):
    for mode in ("err", "exact"):
        rng = np.random.default_rng([20261210, seed])
        # Dryden wind as that study's training flights: mean 0-7 m/s, intensity 0.3-1.5 (their design)
        case = {"kind": "dryden", "mean": float(rng.uniform(0, 7)), "intensity": float(rng.uniform(0.3, 1.5)), "id": seed}
        series, _ = F.make_wind(rng, case)
        wind = Wind(series)
        truth = F.Truth(rng)
        k_true = truth.k.copy()
        if mode == "exact":
            truth.k = K_NOM.copy()
            truth.d2 = np.array([1.0, 1.0, 1.0])
        lead = F.lead_in(truth, wind)
        for v_run in V_RUN:
            st = F.straight_arm(v_run, truth, wind, F._branch(lead), int(round(T_RUN / F.DT)), None)
            for v_bl in V_BLIND:
                ekf = st["ekf"].copy()
                ekf.t = st["t_h"]
                res = F.blind_leg(st, ekf, wind, v_bl, truth.psi_d, t_max=T_MAX)
                row = dict(seed=seed, mode=mode, v_run=v_run, v_blind=v_bl, wind_mean=case["mean"],
                           intensity=case["intensity"], k1=k_true[0], k2=k_true[1])
                for hw, (L, tb, cens) in res.items():
                    W = int(2 * hw)
                    row[f"L{W}"], row[f"t{W}"], row[f"cens{W}"] = L, tb, cens
                rows.append(row)
        print(f"seed {seed} {mode} done", flush=True)

with open(OUT, "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print(f"{len(rows)} legs -> {OUT}")
