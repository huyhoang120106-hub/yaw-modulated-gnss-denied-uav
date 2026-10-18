# WP-R: does online retrodiction improve the current position?

Go/no-go for C3 by Monte Carlo (N = 50 development seeds). Criterion and every
estimator definition were fixed before any result in
`analysis/decision_criterion_wpr.md`; settings with source tags in `wpr_params.m`.
Report: `analysis/retrodiction_wpr.md`. Nothing here changes Gate 2, WP1 or WP1b.

| file | role |
|---|---|
| `wpr_params.m` | settings (seeds, path, G1, priors of the extra states, trigger, smoother options) |
| `wpr_reference.m` | path: Phase 2 figure-eight, then straight North 5 m/s; ±180° sweeps at 30 °/s after t_loss |
| `wpr_simulate.m` | truth + sensors + E0 in the loop + PCRB along the truth; records the sensor data |
| `wpr_estimators.m` | E1–E6 and E0-P2 on the recorded data (never the truth) |
| `wpr_monte_carlo.m`, `wpr_merge.m` | seeds, resumable files |
| `wpr_summary.m` | decision tables (`results/wpr_summary.md`) |
| `wpr_run_all.m` | entry point |

Estimator code: `estimator/wpr_*` (23-state model, EKF step, invariant EKF,
UKF), `retrodiction/wpr_rts.m` (RTS), `retrodiction/wpr_gn_smoother.m`
(Gauss–Newton / iterated Kalman smoother of the MAP path). Tests: `tests/test_wpr.m`.

Run from the repository root (MATLAB R2022b):

```
addpath('checks'); root = add_project_paths; addpath(fullfile(root, 'experiments', 'wpr'));
wpr_run_all                       % Monte Carlo into results/wpr.mat + results/wpr_summary.md
wpr_run_all('results/wpr.mat')    % tables from an existing file
```

MATLAB and Octave draw different random numbers (`rand_stream`), so the
per-seed values differ between the two; the decision is read on each platform's
own 50 runs.
