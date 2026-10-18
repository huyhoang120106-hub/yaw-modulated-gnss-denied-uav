# WP-R: does online retrodiction improve the current position?

Go/no-go for C3 (PLAN.md H3) by Monte Carlo. Criterion, setup and estimator
definitions were committed before any result (`analysis/decision_criterion_wpr.md`,
0a22189) and are not changed here. N = 50 development seeds (10001–10050). Runs
were made in GNU Octave 8.4; MATLAB draws other random numbers, so its per-seed
values will differ (see Reproduce). Nothing here changes Gate 2, WP1 or WP1b.

## Answer

**Retrodiction helps neither the current position nor, past 60 s, the past path.**

- Current position: no retrodiction estimator (E1, E2, E3, E5) is "useful", that is
  ≥ 20 % below the EKF median at both t_loss + 60 s and + 120 s.
  - E1 (RTS) leaves the current estimate unchanged, exactly (max |E1 − E0| = 0).
  - Re-linearizing the past (E2 iterated smoother, E5 MAP) moves the current
    estimate by 1–2 % at 60 s, and makes it 9–10 % worse at 120 s.
  - E3 is the only case with a gain at 60 s: −19 %, just short of the 20 % threshold.
    It loses 81 % at 120 s.
- Past path: the smoothed path is 7–9 % better than the filtered one at 60 s and
  28–40 % worse at 120 s (E1, E2, E5).
- Learning component: the best model-based estimator's gap to the position PCRB is
  +89 % at 60 s (E3) and +193 % at 120 s (E4). Both exceed 20 %, so by the criterion
  a learning component is **not excluded**.
  - Every filter is inconsistent: mean NEES 10–18, against the band [1.48, 2.59].
  - The inconsistency is already there at t_loss. Its source is the gust acting
    through the quadratic drag (diagnostic below).
  - A model-based correction of that was not tested. So the gap does not show that
    learning is needed; it shows that the current model leaves 2–3× the bound.

## Results (N = 50, times after t_loss)

Position PCRB (RMS over seeds) is 46.8 m at 60 s and 116.5 m at 120 s.

### Current horizontal position error

| estimator | median [m] 60 / 120 s | RMS [m] 60 / 120 s | reduction vs E0 | paired ratio to E0, median [95 % CI], 60 s ; 120 s | useful |
|---|---|---|---|---|---|
| E0 EKF | 93.2 / 228.5 | 107.3 / 341.4 | — | — | — |
| E1 EKF + RTS | 93.2 / 228.5 | 107.3 / 341.4 | 0 % / 0 % | 1.00 ; 1.00 | no |
| E2 iterated smoother | 95.1 / 249.6 | 108.7 / 377.7 | −2 % / −9 % | 1.02 [1.01, 1.03] ; 1.15 [1.09, 1.18] | no |
| E3 = E2, no b_a before trigger | 75.3 / 413.1 | 88.7 / 575.2 | +19 % / −81 % | 0.86 [0.78, 1.29] ; 1.60 [1.39, 1.76] | no |
| E4 IEKF (B3 analogue) | 94.3 / 228.1 | 107.3 / 341.4 | −1 % / 0 % | 1.00 ; 1.00 | no |
| E5 sliding-window MAP | 95.0 / 250.4 | 108.6 / 375.6 | −2 % / −10 % | 1.02 [1.01, 1.03] ; 1.13 [1.09, 1.16] | no |
| E6 UKF | 95.0 / 218.7 | 108.8 / 349.0 | −2 % / +4 % | 1.01 [0.99, 1.02] ; 1.01 [1.00, 1.02] | no |
| E0-P2 (Phase 2 EKF, 18 states; logged only) | 109.4 / 288.6 | 123.5 / 325.1 | −17 % / −26 % | 1.23 ; 1.13 | — |

"Reduction" is 1 − median/median(E0); a negative value means worse than E0.

### Past path, consistency, gap to the bound and runtime

| estimator | past-path RMS median [m] 60 / 120 s | past reduction vs E0 | NEES mean 60 / 120 s | gap to PCRB 60 / 120 s | filter [ms/step] | per smoother run [s] | per run [s] |
|---|---|---|---|---|---|---|---|
| E0 | 46.2 / 122.5 | — | 10.6 / 17.9 | +129 % / +193 % | 0.84 | — | 30 |
| E1 | 42.2 / 156.4 | +9 % / −28 % | 10.6 / 17.9 | +129 % / +193 % | 0.84 | 1.4 | 33 |
| E2 | 42.8 / 171.3 | +7 % / −40 % | 10.9 / 22.0 | +132 % / +224 % | 0.84 | 6.9 | 50 |
| E3 | 35.2 / 221.7 | +24 % / −81 % | 3.1 / 36.7 | +89 % / +394 % | 0.87 | 7.0 | 52 |
| E4 | 46.7 / 122.1 | −1 % / 0 % | 10.6 / 17.9 | +129 % / +193 % | 1.38 | — | 50 |
| E5 | 42.8 / 171.0 | +7 % / −40 % | 10.9 / 21.7 | +132 % / +222 % | 0.84 | 13.3 | 186 |
| E6 | 46.9 / 121.0 | −1 % / +1 % | 11.0 / 18.8 | +132 % / +200 % | 0.77 | — | 28 |

- **Runtimes.** GNU Octave 8.4 on this machine; compare them with each other only.
  The smoother cost is per run, over windows up to 120 s (24 000 steps).
- **Triggers.** E2 triggered in 50/50 runs, median 4 s after t_loss: its
  sqrt(tr P_ba) is already near γ_off = 0.071 m/s² at t_loss. E3 triggered in
  50/50, median 16 s.
- **Gauss–Newton.** Median iterations per run: 3 (E2, E3; fixed) and 5 (E5, to
  convergence).

## Why retrodiction cannot move the current estimate here

- **RTS (E1).** The RTS end point is the filtered estimate by construction, so E1 =
  E0 at t_now. It was checked to rounding (max difference 0).
- **Re-linearization (E2, E5).** These are the only route by which smoothing changes
  the current estimate in a model-based setting. They moved it by 1–2 % at 60 s and
  made it worse at 120 s.
- **What is left is unobservable.** The current error is dominated by the mean wind,
  which is unobservable after t_loss. E0's mean-wind error (median) is 1.07 m/s at
  t_loss, 1.68 m/s at 60 s and 1.84 m/s at 120 s. No smoothing of the post-loss data
  can reduce this part (PLAN.md: the wind part is only bounded).
- **E3.** Its +19 % at 60 s comes from not using the GNSS-phase accelerometer-bias
  estimate. That estimate is biased: E0's b_a residual at t_loss has median
  0.326 m/s², 4.2 times its own sqrt(tr P_ba). E3 starts from the wide datasheet
  prior instead and recovers b_a from the sweeps. By 120 s the same choice costs 81 %.

## Why the smoothed past gets worse at 120 s (logged diagnostic)

`results/wpr_diag_past.md` (`wpr_diag_past([10001 10002 10003])`) compares filtered
and RTS-smoothed errors over the outage, with the smoother run at t_loss + 120 s.

- The smoother gives every past time the mean wind it holds at t_now. The model
  treats the wind as a slow random walk.
- That end-time wind error is the velocity drift absorbed after the loss. For
  example, on seed 10002 the wind error is 1.19 m/s at t_loss, 2.61 m/s at the end,
  and 2.61 m/s at every smoothed past time.
- Replacing the good GNSS-phase wind with the drifted one makes the past ground
  velocity, and so the path, worse. Seed 10002: 85 → 124 m at 60 s. Seed 10003:
  101 → 168 m.
- Where the end-time wind is no worse than at t_loss, smoothing helps. Seed 10001:
  56 → 27 m at 60 s.
- With a consistent filter, the smoother would split the drift correctly between
  wind and velocity error. With NEES 10–18 it does not.

## Source of the inconsistency (logged diagnostic)

> **Correction (WP-G, `analysis/gust_consistent_wpg.md`).** The "ideal IMU
> geometry" row below kept the gyro cross-axis states c (S_xz, S_yz) free in the
> estimator, so it did not separate two effects. WP-G's diagnostic
> (`wpg_diag_cstate`) shows:
> - the b_a bias travels through c, which drifts to about 6σ under gusts, even with
>   ideal IMU truth and exact gust and drag models;
> - the kd drift is a separate gust × quadratic drag × free kd effect.
>
> The two bullets "The cause is the gust, not the IMU geometry" and "Mechanism"
> are therefore incomplete: the gust is needed for both effects, but the b_a
> channel is the c states. A gust-averaged drag model (WP-G G1) only partly
> corrects it.

`results/wpr_diag_gust.md` (`wpr_diag_gust(10001:10010)`) runs E0 up to t_loss
(GNSS phase only) in three truths. The estimator is unchanged. Values are medians.

| truth | b_a residual [m/s²] | / sqrt(tr P_ba) | max \|kd error\| | mean-wind error [m/s] |
|---|---|---|---|---|
| WP-R truth | 0.367 | 4.8 | 0.79 | 1.09 |
| no gust | 0.031 | 3.8 | 0.02 | 0.09 |
| ideal IMU geometry, with gust | 0.334 | 4.5 | 0.79 | 1.17 |

- **The cause is the gust, not the IMU geometry.** Removing the gust cuts the bias
  residual by a factor of 12 and the drag-scale error by a factor of 40. Ideal IMU
  geometry changes almost nothing.
- **Mechanism.** With quadratic drag, gusts the filter does not track exactly add a
  mean drag that its linearization does not predict. The filter absorbs it into b_a,
  the drag scale kd (which drifts toward about 2 over the flight; median end error
  0.99) and the mean wind.
- **UKF (E6).** It did not remove the effect; mean NEES 11–19.
- **Possible next step (not done).** A model-based fix: the expected drag over the
  gust distribution, or the gust in the estimator's drag model. Its effect on the
  gap is untested.

## Choices and caveats

- **Estimator model.** 23 states: the Phase 2 18, plus the gyro z scale and the x, y
  response to the yaw rate (the D3 states), plus the drag scale kd. This was fixed in
  the criterion file.
  - Earlier 3-seed scratch runs without kd gave larger E0 errors at 120 s on 2 of
    the 3 seeds.
  - Those runs are not part of this result, and the model was not changed after
    them.
  - The Phase 2 18-state EKF (E0-P2) is 17–26 % worse than E0 (logged only).
- **PCRB.** Riccati recursion of the same 23-state model, linearized along each
  seed's truth, with the true drag and gust parameters (as in WP1/WP1b).
  - It uses the estimator's noise model, including the accelerometer model noise
    0.05 m/s² (white). So it is the bound of that model, not of the full truth.
  - The unmodelled terms (other IMU scale/cross-axis entries, gust-model mismatch)
    are not in it.
- **E4.** A 2D right-invariant "imperfect" IEKF on SE_5(2), the analogue of CB's
  filter on the Phase 2 model. It is not CB's 3D filter.
  - With a 0.5° magnetometer the heading error is small, so E4 ≈ E0 (ratio 1.00).
  - PLAN.md's B3 is run with fixed yaw. Here E4 sees the same sweeps as every other
    estimator.
- **Closed loop.** E0 flies the vehicle. All other estimators replay its sensor data,
  so the truth and noise are common to all (rule 4). No estimator reads the truth;
  `tests/test_wpr.m` replaces the truth by NaN and gets identical estimates.
- **Scope.** One path (straight, 5 m/s, ±180° sweeps at 30 °/s), one wind (7 m/s,
  σ_u = 1.5 m/s), IMU level G1. N = 50 development seeds, not the N = 200 report
  seeds.

## Reproduce

From the repository root (MATLAB R2022b):

```
addpath('checks'); root = add_project_paths; addpath(fullfile(root, 'experiments', 'wpr'));
wpr_run_all                                   % 50 seeds -> results/wpr.mat, results/wpr_summary.md
wpr_diag_past([10001 10002 10003], 'results/wpr_diag_past.md')
wpr_diag_gust(10001:10010, 'results/wpr_diag_gust.md')
results = runtests('tests/test_wpr.m')
```

- **Octave run time.** About 8 min per seed, 1 h 45 min on 4 processes
  (`wpr_monte_carlo` on `w.seeds(i:4:end)`, then `wpr_merge`). MATLAB should be
  faster.
- **Tests (Octave 8.4).** `test_wpr`: 13/13 sections pass, both together and each in
  a fresh process.
