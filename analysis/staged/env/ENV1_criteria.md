# ENV1 criteria: dev run of the safe-distance envelope (all algorithms on shared data)

Committed before any ENV1 flight. The plan is `analysis/PLAN_ENV.md`.

ENV1 starts only after ENV0a (K1–K8) and ENV0b (N1–N3) have PASSED. The runner
`experiments/p2/env_matlab_run.m` enforces this order.

## Design (fixed now)

| item | decision |
|---|---|
| Seeds | dev 92101–92150 (N = 50). |
| Flight | Straight path at the commanded speed, total GNSS loss at t_loss ~ U[120, 600] s, open loop: the truth-state controller flies and every estimator runs on the same IMU / magnetometer / baro stream. |
| Stop | A member stops once its deviation exceeds e_stop = 1000 m. A branch ends 600 s after the loss, or once all members are beyond 1000 m. |
| Estimators | E0 = A1 (E0-std, PX4 EKF2-style; equal to bank 'std' to 0 m, K1); ins = A0; lin = A2; hold = A3; kd = ours; kdnn = ours + NN (ENV0b networks); cons15 = Abl-1. |
| Yaw | Y0 / Y1 / Y2 as branches of each flight at t_loss (equal to separate flights, K8). |
| Main grid | wind {calm, steady2, steady5, dry02, dry05, dry10, vk05, light (MoTUS), moderate (WFIP2), strong (WFIP2)} × speed {2, 5, 8, 10} m/s, model 'base'. 40 cells. |
| Model error (one at a time, light, 5 m/s) | dp15, dm15, dp30, dm30 (estimator D2 × 1.15 / 0.85 / 1.30 / 0.70), sh08 (truth linear share 0.8), nocal (no take-off calibration), dT5 (ΔT 5 °C). 7 cells. |
| Flights | 47 cells × 50 seeds = 2350 flights, 3 yaw branches each. A flight the simulator marks infeasible (path not flyable within tilt / airspeed limits) is counted and skipped, not replaced. |

## Metrics (`experiments/p2/env_metrics.m`, `experiments/p2/env1_summary.m`)

- **Deviation curve.** e(d) = \|p̂ − p\| against the distance d since the loss, on the grid 0:25:6000 m.
  - Reported per cell, estimator and yaw branch: median, P90 and P95 over seeds.
  - A member beyond 1000 m counts as Inf, so the quantiles stay defined. The curve stops where fewer than 50 % of the seeds still fly.
- **Safe distance.** D_ε for ε = 5, 10, 25, 50 m.
  - D_ε is the distance at the first deviation above ε.
  - If the deviation never exceeds ε, D_ε is censored at the branch end. The censored share is reported.
- **Paired comparisons (dev only, no claims).** Per cell and ε, the paired log ratio over seeds, as Wilcoxon signed-rank + HL estimate with 95 % CI, for:
  - kd / E0, kd / lin, kd / hold, kdnn / kd, cons15 / kd;
  - Y1 / Y0 and Y2 / Y0 for each estimator (the yaw help / hurt map).
  - A pair where both values are censored at the same distance is dropped. A pair with one censored value enters at its lower bound and is counted.

## Gate

- Pipeline verified: every expected file is present or counted as infeasible.
- The summary and the figures are produced from `results/env/` only:
  - e(d) at 5 m/s for light / moderate / strong;
  - the D_10 table wind × speed for E0, kd and lin;
  - the model-error table;
  - the yaw map.
- The rankings are reported as dev only. The paper numbers come from ENV2 (calibration seeds 94001–94200, frozen configuration, criteria committed before it).
