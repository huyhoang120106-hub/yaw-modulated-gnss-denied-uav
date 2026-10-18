# WP-G: gust-consistent drag-aided estimator

Goal: fix the inconsistency found in WP-R (biased b_a at t_loss, drifting kd) and
reach a consistent estimator close to the position PCRB. The criterion and every
estimator definition were committed before any result
(`analysis/decision_criterion_wpg.md`, ccc139b) and are not changed here.

- Setup and seeds: same as WP-R (10001–10050).
- Runs: GNU Octave 8.4.
- Not changed: Gate 2, WP1, WP1b, WP-R.

## Answer

**WP-G does not succeed: none of G1, G2, G3 meets any of the three conditions.**

| condition | G1 | G2 | G3 | required |
|---|---|---|---|---|
| NEES of the mean in the 95 % band, share of the outage | 2 % | 2 % | 2 % | ≥ 90 % |
| gap to the position PCRB, 60 / 120 s | +124 % / +190 % | +124 % / +190 % | +114 % / +198 % | ≤ 30 % at both |
| current error, median, vs E0, 60 / 120 s | +19 % / +7 % | +19 % / +7 % | +6 % / +1 % | ≥ 20 % at both |

- **The kd drift is fixed by G3; the b_a bias is not fixed by anything.**
  - kd error, median at the end: 0.99 (E0), 0.85 (G1), 0.10 (G3). The 0.10 left in
    G3 is just the true kd spread around the calibrated value; it is not drift.
  - b_a residual at t_loss stays at about 4σ in every estimator: E0 4.2σ, G1 3.8σ,
    G3 4.1σ, G3c 4.0σ.
- **G1 (gust-averaged drag) gives the largest gain, but it falls short.**
  - The median error is 19 % lower than E0 at 60 s and 7 % lower at 120 s.
  - RMS is almost unchanged (105 vs 107 m), so the gain sits in the middle of the
    distribution, not in the tail.
- **G2 is G1 to the printed precision.**
  - The mean-wind error still grows after t_loss: 1.01 → 1.69 → 1.76 m/s in both.
  - The OU pull is weak: τ_w = 600 s against a 120 s outage.
  - The drift comes through the measurement updates (v − w̄ is what is observed),
    not through the wind's process noise.
- **Fixing kd (G3) widens the wind error.** With kd held at 1, the true ±15 % drag
  error moves into the airspeed and hence the wind (2.52 / 2.77 m/s at 60 / 120 s).
  The net effect on position is about zero.
- **Gusts-off check: passed.** With the gust off in truth and model, the largest
  difference between G1 and E0 over a full 180 s run is:
  - seed 10001: 8.8e-12 (state), 1.8e-12 (covariance diagonal);
  - seed 10002: 2.2e-11 (state), 3.6e-12 (covariance diagonal).

## Results (N = 50, times after t_loss)

Position PCRB (WP-R definition) is 46.8 m at 60 s and 116.5 m at 120 s.

| estimator | NEES in band [% of time] | NEES mean 60 / 120 s | current error median [m] | RMS [m] | vs E0 | gap to PCRB | b_a at t_loss [σ], median | kd error t_loss / end | filter [s/run] |
|---|---|---|---|---|---|---|---|---|---|
| E0 EKF | 2 % | 10.6 / 17.9 | 93.2 / 228.5 | 107.3 / 341.4 | — | +129 % / +193 % | 4.2 | 0.70 / 0.99 | 31 |
| E4 IEKF (B3 analogue) | 2 % | 10.6 / 17.9 | 94.3 / 228.1 | 107.3 / 341.4 | −1 % / 0 % | +129 % / +193 % | 4.2 | 0.70 / 0.99 | 51 |
| G1 gust-averaged drag | 2 % | 10.0 / 17.6 | 75.6 / 212.4 | 105.0 / 337.9 | +19 % / +7 % | +124 % / +190 % | 3.8 | 0.63 / 0.85 | 47 |
| G2 = G1 + OU mean wind | 2 % | 10.0 / 17.6 | 75.6 / 212.4 | 105.0 / 338.0 | +19 % / +7 % | +124 % / +190 % | 3.8 | 0.63 / 0.85 | 49 |
| G3 = G2 + kd calibration prior | 2 % | 9.1 / 18.4 | 88.1 / 225.8 | 100.0 / 346.9 | +6 % / +1 % | +114 % / +198 % | 4.1 | 0.10 / 0.10 | 48 |
| G3c = G3 + c consider (logged) | 6 % | 4.5 / 6.4 | 99.0 / 269.8 | 110.2 / 276.3 | −6 % / −18 % | +135 % / +137 % | 4.0 | 0.10 / 0.10 | 48 |

- **Reading the columns.**
  - NEES band [1.48, 2.59]; window (0, 120] s.
  - In the "vs E0" column, positive means better than E0.
  - b_a share below 2σ: 0 % for every estimator except G3c (2 %).
  - Mean-wind error, median at t_loss / 60 / 120 s [m/s]: E0 1.07 / 1.68 / 1.84;
    G1 = G2 1.01 / 1.69 / 1.76; G3 1.27 / 2.52 / 2.77; G3c 1.24 / 2.80 / 2.95.
- **Runtimes.** Octave; compare them with each other only.

## What the inconsistency comes from (corrects the WP-R report)

`results/wpg_diag_cstate.md` (`wpg_diag_cstate(10001:10005)`) runs E0 in the GNSS
phase only and reports values at t_loss (medians over 5 seeds). This is the
pre-criterion diagnostic cited in the criterion file, made reproducible.

| case | b_a residual [m/s²] (σ) | kd error | mean-wind error [m/s] | c error (σ) |
|---|---|---|---|---|
| S1 ideal IMU truth, exact gust and drag models, s and c free | 0.456 (6.5) | 0 | 0.96 | 0.048 (6.4) |
| S2 as S1, s and c fixed | 0.029 (1.5) | 0 | 0.24 | fixed |
| S5 WP-R truth and models, s fixed, c free | 0.384 (4.8) | 0.82 | 1.12 | 0.040 (4.9) |
| S6 WP-R truth and models, no gust | 0.031 (3.8) | 0.02 | 0.07 | 0.003 (3.0) |
| R ideal IMU, s and c fixed, gust model ±20 %, exact drag, kd free | 0.021 (1.1) | 0.86 | 1.82 | fixed |

- **Two separate effects, both needing the gust:**
  1. **b_a bias.** It travels through the gyro cross-axis states c = (S_xz, S_yz),
     the D3 states WP-R added to the estimator. With gusts, c drifts to about 6σ
     even when the truth c is zero and the gust and drag models are exact (S1).
     Fixing c removes the bias (S2).
  2. **kd drift.** It happens when kd is free, even with ideal IMU and c fixed (R).
     G1 reduces it a little; G3 removes it by construction.
- **Correction to WP-R.** The WP-R report named gust rectification through the
  quadratic drag as the cause and said ideal IMU geometry "changes almost nothing".
  That WP-R case had kept s and c free, so it did not separate the two effects. The
  rectification picture fits the kd drift. It does not explain the b_a bias, and
  G1's averaging only partly corrects it (3.8σ instead of 4.2σ).
- **Why G3c does not fix b_a in the full truth.** G3c holds c at 0 as a consider
  parameter, which closes the S1 channel: NEES falls to 4.5 / 6.4. But b_a stays at
  4.0σ and the position error rises. In the full truth c is not zero (about 0.012),
  and the other gyro geometry terms and the gust-model mismatch remain unmodelled.
  Which of these carries the remaining bias was not isolated.

## Choices and caveats

- **G1's Σ_gust.** It is the filter's predicted gust covariance, as the criterion
  specifies. It ignores the gust's correlation with the mean wind, so it overstates
  the air-relative-velocity uncertainty. The added measurement noise is only the
  nonlinear excess over the linear part already in H P Hᵀ.
- **G2's anchor.** The anchor carries the GNSS-phase wind covariance, so mean
  reversion does not create false confidence. The price is that it cannot correct
  the anchor's own error (about 1 m/s).
- **PCRB.** As WP-R: it uses the estimator's 23-state noise model, not the full
  truth.
- **Scope.** One path, one wind, IMU level G1, N = 50 development seeds.

## Reproduce

From the repository root (MATLAB R2022b):

```
addpath('checks'); root = add_project_paths;
addpath(fullfile(root, 'experiments', 'wpr')); addpath(fullfile(root, 'experiments', 'wpg'));
wpg_run_all                                    % 50 seeds -> results/wpg.mat, results/wpg_summary.md
wpg_diag_cstate(10001:10005, 'results/wpg_diag_cstate.md')
wpg_check_gusts_off(10001)
results = runtests('tests/test_wpg.m')
```

- **Octave run time.** About 1.5 h on 4 processes (`wpg_monte_carlo` on
  `g.seeds(i:4:end)`, then `wpr_merge`).
- **Tests (Octave 8.4).** `test_wpg`: 7/7 sections pass, both in one process and with each section in a fresh process.
