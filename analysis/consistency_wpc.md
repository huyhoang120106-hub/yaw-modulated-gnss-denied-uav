# WP-C: truth-model yardstick and consistency ablation

The criterion and every definition were committed before any result
(`analysis/decision_criterion_wpc.md`, 77cf2a1) and are not changed here.

- Setup, seeds (10001–10050) and data: same as WP-R / WP-G.
- Runs: GNU Octave 8.4.
- Not changed: Gate 2, WP1, WP1b, WP-R, WP-G.

## Answer

- **New yardstick.** The truth-model PCRB is 54.3 m at t_loss + 60 s and 124.9 m at
  + 120 s. The WP-R PCRB (estimator noise model) was 46.8 / 116.5 m, so it was 14 % /
  7 % too low. E0's gap therefore shrinks from +129 % / +193 % to +98 % / +173 %.
- **No variant succeeds.** None of A1–A4 meets any of the three conditions.
- **The inconsistency is not removed.** No step brings the NEES share to ≥ 90 % and
  b_a at t_loss to ≤ 2σ.
- **A1 is the change that helps most: removing the c states.**
  - It takes the NEES share from 2 % to 60 %. Mean NEES is 2.11 at 60 s (in band)
    and 3.76 at 120 s (above the band).
  - It cuts the median position error by 16 % / 17 % (not the 20 % required).
  - It lowers the gap to the truth-model PCRB to +62 % / +83 %.
  - The b_a residual at t_loss barely moves: 0.268 m/s², 3.9σ (E0: 0.326, 4.2σ).
- **A2 and A3 make A1 worse.**
  - A2 fixes kd at its calibrated value: NEES share 18 %, error 20 % / 16 % worse
    than E0. The truth's ±15 % drag error then has nowhere to go but the wind and
    airspeed.
  - A3 adds the G1 drag model and recovers part of that (31 %).
- **A4 (OC-EKF on A1) changes nothing.**
  - The corrections are at rounding level: max |Φ* − Φ| = 7.1e-15 and
    max |H* − H| = 0.
  - E0's Jacobians already keep the analytic null space exactly: position
    translation and the velocity–wind offset (`tests/test_wpc.m`). The accelerometer
    sees only v − w, and the position step is linear.
  - So the inconsistency is not spurious information along an unobservable
    direction, and OC/FEJ cannot help here.
- **Remaining gap to the truth-model PCRB.** Best is A1/A4 at +62 % / +83 %. The
  references are E0 +98 / +173 %, G1 +93 / +170 %, G3 +84 / +178 %.

## Results (N = 50, times after t_loss)

| estimator | NEES in band [% of time] | NEES mean 60 / 120 s | b_a at t_loss [σ] (share < 2σ) | b_a at t_loss [m/s²] | current error median [m] | RMS [m] | vs E0 | gap to truth-model PCRB | gap to WP-R PCRB | conditions NEES / gap / error |
|---|---|---|---|---|---|---|---|---|---|---|
| E0 | 2 % | 10.6 / 17.9 | 4.2 (0 %) | 0.326 | 93.2 / 228.5 | 107.3 / 341.4 | — | +98 % / +173 % | +129 % / +193 % | (reference) |
| E4 IEKF | 2 % | 10.6 / 17.9 | 4.2 (0 %) | 0.326 | 94.3 / 228.1 | 107.3 / 341.4 | −1 % / 0 % | +98 % / +173 % | +129 % / +193 % | (reference) |
| G1 | 2 % | 10.0 / 17.6 | 3.8 (0 %) | 0.320 | 75.6 / 212.4 | 105.0 / 337.9 | +19 % / +7 % | +93 % / +170 % | +124 % / +190 % | (reference) |
| G3 | 2 % | 9.1 / 18.4 | 4.1 (0 %) | 0.332 | 88.1 / 225.8 | 100.0 / 346.9 | +6 % / +1 % | +84 % / +178 % | +114 % / +198 % | (reference) |
| **A1** no c states | **60 %** | **2.11 / 3.76** | 3.9 (2 %) | 0.268 | 78.4 / 190.1 | 88.2 / 228.1 | +16 % / +17 % | **+62 % / +83 %** | +88 % / +96 % | no / no / no |
| A2 = A1 + kd consider | 18 % | 3.72 / 5.56 | 3.8 (4 %) | 0.263 | 111.9 / 264.2 | 114.7 / 274.8 | −20 % / −16 % | +111 % / +120 % | +145 % / +136 % | no / no / no |
| A3 = A2 + G1 drag | 31 % | 3.30 / 5.36 | 4.0 (2 %) | 0.288 | 106.5 / 252.9 | 107.5 / 268.9 | −14 % / −11 % | +98 % / +115 % | +130 % / +131 % | no / no / no |
| A4 = OC on A1 | 60 % | 2.11 / 3.76 | 3.9 (2 %) | 0.268 | 78.4 / 190.1 | 88.2 / 228.1 | +16 % / +17 % | +62 % / +83 % | +88 % / +96 % | no / no / no |

- **Reading the columns.**
  - NEES band [1.48, 2.59]; window (0, 120] s.
  - In the "vs E0" column, positive means better than E0.
  - The best of A1–A3 is chosen by the highest NEES share: A1.
- **Removal chain.**
  - E0 → A1 is the largest gain in NEES share (+58 points) and the largest drop in
    b_a (−0.3σ, −0.06 m/s²). The other steps lose ground.
- **Runtime per run (Octave).**
  - Filters: A1 37 s, A3 50 s, E0 31 s.
  - Truth-model PCRB: about 45 s per seed.

## What still biases b_a (logged diagnostics)

`results/wpc_diag_remaining.md` (`wpc_diag_remaining(10001:10005)`) runs A1 over the
GNSS phase only and reports b_a at t_loss (medians over 5 seeds):

| case | b_a [m/s²] | b_a [σ] |
|---|---|---|
| WP-R truth and models | 0.345 | 4.9 |
| ideal IMU geometry (truth) | 0.304 | 4.3 |
| exact drag (estimator D2 = truth, kd known) | 0.479 | 6.7 |
| exact gust model | 0.314 | 4.2 |
| no gust | 0.035 | 2.0 |
| A1 with s also held, WP-R truth and models | 0.322 | 4.6 |
| A1 with s also held, ideal IMU geometry | 0.304 | 4.3 |

The last two rows come from `results/wpc_diag_remaining_s.md`
(`wpc_diag_remaining(10001:10005, ..., [6 7])`).

- **The gust is the trigger.** Removing it removes the bias; every other change
  tested leaves it.
- **Comparison with WP-G.** In `wpg_diag_cstate` (case S2), b_a was consistent
  (0.029 m/s², 1.5σ). That case combined four things: ideal IMU truth, exact gust and
  drag models, s, c and kd held, and no A1 tilt noise.
- **No single change tested here is enough.** In A1, none of these alone brings b_a
  down: ideal IMU geometry, exact drag with kd known, an exact gust model, or
  holding s as well. All of them leave 0.30–0.48 m/s².
- **Not isolated.** The source of the remaining bias was not found. The pieces that
  together give consistency in S2 have not been taken apart one by one inside A1. A
  candidate not yet tested is the A1 tilt noise itself, which weakens the separation
  of tilt and b_a during the heading manoeuvre.
- **Small sample.** These are 5-seed medians; read them as indications.

## Truth-model PCRB: checks and choices

- **Model check** (`tests/test_wpc.m`). On a recorded run, the truth-model
  accelerometer reproduces the recorded accelerometer to the white noise: residual
  std 0.0206 / 0.0210 m/s² against 0.0208.
- **Heading inside the step.** The tilt step uses the mid-step heading, because the
  truth turns within the 5 ms step.
  - The one-step tilt residual is 1.2e-5 rad, against 7.4e-6 rad of gyro noise.
  - With the start-of-step heading it was 3.9e-5 rad.
- **What is not modelled.** The one-step velocity residual (about 7e-5 m/s, from the
  gust changing inside the step) is not modelled. It adds about 0.01 m/s over 60 s.
- **Prior of the non-error states.** p, v, tilt, heading, wind, gust and GNSS error
  take E0's initial covariance. The wind is fixed in the simulation but unknown to
  every estimator.
- **Comparison with the WP-R PCRB.** It differs from the truth-model PCRB in both
  directions:
  - the truth model has lower noise: no accelerometer model noise, no velocity
    process noise;
  - but it has many more unknowns: 40 states including the full S_g, S_a, the bias
    split and kd.

  The second dominates, so the truth-model bound is higher.
- **A1's tilt noise.** It uses PSD σ_c² r² T_leg with T_leg = 12 s, matched to the
  variance over one sweep leg (ASSUMPTION). The true c·r error alternates and stays
  bounded, so this random-walk noise is conservative over many legs.

## Reproduce

From the repository root (MATLAB R2022b). This needs `results/wpg.mat` from
`wpg_run_all`.

```
addpath('checks'); root = add_project_paths;
addpath(fullfile(root, 'experiments', 'wpr')); addpath(fullfile(root, 'experiments', 'wpg')); addpath(fullfile(root, 'experiments', 'wpc'));
wpc_run_all                                    % 50 seeds -> results/wpc.mat, results/wpc_summary.md
wpc_diag_remaining(10001:10005, 'results/wpc_diag_remaining.md')
results = runtests('tests/test_wpc.m')
```

- **Octave run time.** About 2 h on 4 processes (`wpc_monte_carlo` on
  `c.seeds(i:4:end)`, then `wpr_merge`).
- **Tests (Octave 8.4).** `test_wpc`: 8/8 sections pass, both in one process and with
  each section in a fresh process.
