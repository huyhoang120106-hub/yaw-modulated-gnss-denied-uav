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

If option A or A+B is adopted, it gets a new Gate 2' whose thresholds are fixed
before it runs, evaluated on fresh seeds (neither these development seeds nor
the Gate 2 report seeds), N = 200.
