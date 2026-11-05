# ENV0a criteria: estimator bank, baselines and yaw manoeuvres — implementation checks

Committed before the checks are run. The plan is `analysis/PLAN_ENV.md`. ENV0b (the hybrid NN) follows separately.

## What is checked

The code under test:
- `wpn_simulate` with `opt.env` (estimator bank on the same sensor stream, truth-state controller);
- `env_member` (std, ins, hold, kd, cons15, lin);
- `yaw_ref` (alternating / turn);
- the runner `experiments/p2/env_run.m`.

Seeds 92101–92110 (dev), 600 s after t_loss, light (MoTUS) unless stated.

| # | check | pass threshold (CHECK) |
|---|---|---|
| K1 | Under truth control, bank member 'std' equals the in-loop E0 | max \|e_E0 − e_std\| < 1e-6 m on all seeds |
| K2 | A0 (INS only after detection) drifts faster than A1 | median over seeds of e_ins(120 s) / e_std(120 s) ≥ 2 |
| K3 | A2 (linear drag, still air) is implemented correctly where its assumptions hold: calm air, truth = CB linear fit | median e_lin(120 s) / e_std(120 s) ≤ 1.5 |
| K4 | A3 (hold last wind) matches A1 in steady wind without turbulence (5 m/s, σ_u 0) | median e_hold(120 s) / e_std(120 s) ∈ [0.67, 1.5] |
| K5 | Y1: one 90° turn after detection, then held | truth heading at t_det + 10 s within 2° of ψ0 + 90°; max truth \|yaw rate\| ≤ 47.25°/s (45°/s + 5 %) |
| K6 | Y2: one ±180° period at 45°/s after detection | truth heading at t_det + 26 s within 2° of ψ0; max \|yaw rate\| ≤ 47.25°/s |
| K7 | Bank run time | wall time per flight (600 s after the loss, 6 members) reported, to size ENV1 |

K2–K4 are sanity checks on the baselines' known behaviour, not results. If one fails, the
implementation is diagnosed before ENV1. No baseline is tuned against our method.
