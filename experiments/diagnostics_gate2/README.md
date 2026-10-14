# Gate 2 diagnostics (logged only)

Gate 2 failed (`check_phase2`, PR #1: fixed / alternating = 0.78 in MATLAB,
0.80 in Octave; NEES in band 5%). The cases here look for the cause. They do
not change Gate 2, its thresholds or its seeds, and they make no gate decision.

| case | setup |
|---|---|
| D0 | Gate 2 setup (reference; reproduces `p2d_run`, checked in `tests/test_diag2.m`) |
| D1 | ideal gyro geometry: gyro scale factors and cross-axis set to zero |
| D2 | option A: alternating sweep (same Psi, omega) also over the last 2 sweep periods before t_loss, for both policies |
| D3 | option A+B: D2 plus estimator states for the gyro z scale factor and the x, y response to the yaw rate (S_xz, S_yz) |
| D4a, D4b | Gate 2 setup with Psi = +/-90 deg and +/-45 deg after t_loss (fixed-yaw runs shared with D0) |

N = 50 development seeds (`p.proto2d.mc.dev_seed0` + 0..49), common random
numbers across cases. Settings: `diag2_params.m` (every value tagged).

Run from the repository root (MATLAB R2022b):

```
addpath('checks'); root = add_project_paths;
addpath(fullfile(root, 'experiments', 'diagnostics_gate2'));
diag2_run_all            % Monte Carlo + results/diag2_summary.md + 3 figures
diag2_run_all('results/diag2.mat')   % summary and figures from an existing file
```

Outputs in `results/` (not in git): `diag2.mat`, `diag2_summary.md`,
`diag2_fig1_tse.png` (TSE, D0-D4), `diag2_fig2_tilt.png` (tilt error, D0, D1,
D4), `diag2_fig3_nees.png` (NEES, D0 and D3).

## Wind non-stationarity sweep (logged only)

Where does the yaw sweep help? The D2 setup (sweep also with GNSS, both
policies), N = 50 development seeds, under other winds (`d.wind` in
`diag2_params.m`, cells from `diag2_wind_cells.m`):

| family | truth wind | filter gust model |
|---|---|---|
| OU | gust sigma_u in {0.25, 0.5, 1.0, 1.5} m/s x tau in {14, 40, 100} s | follows the truth, +/-20% (Phase 2 rule) |
| ramp | no gusts, mean wind drifting at {0, 0.002, 0.005, 0.01, 0.02, 0.05} m/s^2 from t = 0, direction drawn per seed | none (drift not modelled; only the Gate 2 mean-wind random walk) |
| ramp, phase2 | as above | Phase 2 gust model (sensitivity of the ramp result to the filter) |

Per cell: fixed / alternating TSE ratio at 30/60/120 s with paired bootstrap
95% intervals, tilt error RMS, NEES, and the analytic boundary
r* = g dth_req, dth_req = 2 TSE_fix(60 s)/(1.5 g T^2), against the drift
rate r_eff of the wind (the ramp, or sigma sqrt(2 (1 - exp(-T/tau)))/T for OU).

```
diag2_wind_run_all                          % all cells, one process
diag2_wind_run_all('results/diag2_wind.mat')   % summary and regime map only
```

Outputs in `results/`: `diag2_wind.mat`, `diag2_wind_summary.md`,
`diag2_wind_regime.png`. To split over processes:
`diag2_wind_sweep(p, d, cells, file)` on disjoint cell sets, then
`diag2_wind_merge({files}, 'results/diag2_wind.mat')`.

If option A or A+B is adopted, it gets a new Gate 2' whose thresholds are fixed
before it runs, evaluated on fresh seeds (neither these development seeds nor
the Gate 2 report seeds), N = 200.
