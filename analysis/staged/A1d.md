# Stage A1d report: linear filter (d) as a shadow in the nonlinear simulator

Criteria: `analysis/staged/A1d_criteria.md` (9690ae3); code e34cc5d (T9 unit test passes:
the shadow does not change E0's flight); check script committed before the results. P2 dev
seeds, S0 branch (straight from t_loss), v = 5 m/s; 100 runs, no failure, no non-finite result.

## Result

| | W 20 | W 50 |
|---|---|---|
| **moderate** (46 seeds): shadow (d) median L* | **83 m** | **141 m** |
| E0-std (same flights) | 65 m | 103 m |
| paired shadow / E0 (median, 95 % CI) | **1.24 [1.08, 1.39]** | **1.32 [1.19, 1.52]** |
| A1c bound for filter (d) | 90 m | 188 m |
| shadow / bound (d) | 0.92 | 0.75 |
| **classification** (rule: H-E0 if ≥ 0.8 × bound, H-phys if ≤ 1.2 × E0) | **H-E0** | **mixed** |
| **light** (50 seeds, reported): shadow / E0 | 80 vs 73 m, **1.19 [1.06, 1.27]** | 140 vs 117 m, **1.19 [1.03, 1.31]** |

## Findings

1. **A plain linear filter beats E0-std by 19–32 % on the same flights**, in both wind classes
   (all CIs exclude 1), with no recalibration and no extra sensor. The shadow uses only E0's
   own knowledge (nominal gust statistics, the same consider states) and E0's state at t_s.
2. **At W = 20 m the gap to the bound is almost entirely E0's** (shadow at 92 % of the bound
   (d)). **At W = 50 m it is mixed**: the shadow closes part of the gap (75 % of the bound);
   the rest grows with the horizon, consistent with truth effects the linear model lacks over
   longer times (gust nonlinearity in the quadratic drag, non-stationarity, heading).
3. Together with A1b/A1c: the bound is meaningful and nearly reachable at short horizons by a
   simple filter; E0-std's gap comes from its implementation / tuning (hypotheses: its
   over-confidence, NEES/dof 4.5–10, and its EKF linearisation), not from missing information.

## Caveats

- The shadow does not fly: E0 controls; with the shadow in the loop the flight would differ
  slightly (tracking its own estimate).
- The shadow starts at 60 s from E0's state (mean) and a broad covariance; pre-loss straight
  flight 60–540 s.
- Dev seeds only; a test-seed confirmation is part of the locked pipeline later.

## What it means for the paper (A)

- **C1/C3** (coupled wind–IMU bound) holds and is nearly attainable (C4: 75–92 % by a linear
  filter, 45–63 % by E0-std).
- **A concrete estimator result**: an E0 variant designed to the bound's model gains 20–30 % of
  safe distance. Natural next steps (your call): (i) put the linear / bound-matched filter in
  the loop (it controls) on dev, then on the test seeds; (ii) A2, the speed law from the PCRB
  and the speed sweep.
