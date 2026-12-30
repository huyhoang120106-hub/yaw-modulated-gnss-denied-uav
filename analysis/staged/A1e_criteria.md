# Stage A1e criteria: the linear filter (d) in the loop (it controls the vehicle)

Committed before any A1e code or run. Dev seeds 92101–92150, both classes (light: MoTUS
calibration/dev days; moderate: WFIP2-driven Dryden), v = 5 m/s, W ∈ {20, 50} m, S0 branch
(straight from t_loss, no recalibration). E0-std stays frozen (87b4e69); the new filter is a
separate estimator.

## Design

- The A1d shadow filter (d) (same model, nominal gust statistics, consider states, start at
  t_s = 60 s from E0's state) **feeds the controller from t_s on**: position, velocity, tilt and
  total wind (linearisation wind + estimated mean-wind deviation + gust) of the linear filter;
  heading and drag scale from E0 (which keeps running underneath, not used for control).
- Same draws, wind and t_loss as the P2 / A1d runs of each seed.
- L*_lin = true depth at the linear filter's first 1 Hz violation |x_true − x_lin| > W/2
  (horizon 300 s). Baseline: E0-std's L*_cross on the same seed (A1d runs, E0 in the loop).

## Tests

| test | what | pass |
|---|---|---|
| **T10** (unit) | control flag off: identical to the A1d shadow run; on: the flight differs after t_s and L*_lin is finite | must hold |
| **T11** (gating) | paired r = L*_lin / L*_E0 per seed (floor v × 1 s), Wilcoxon signed-rank on log r (two-sided, as `check_p2`), Hodges–Lehmann estimate and 95 % CI | **median r > 1 and p < 0.05 in all 4 cells (light / moderate × W 20 / 50)** |

Reported: in-loop vs shadow (A1d) L*, fraction of the bound (d) (moderate), infeasible and
non-finite counts. A1e PASS = T10 and T11. A test-seed run (95001–95200) is proposed only after
a pass, with the code frozen, and after your OK.
