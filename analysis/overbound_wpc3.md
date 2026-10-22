# WP-C3: time-varying overbound of H1, validated on 200 fresh seeds

> **Correction (WP-S, 2026-10-22).** In H1 the GNSS-phase yaw sweeps start at
> t_loss − 48 s, so the vehicle "knows" when GNSS will be lost. In practice t_loss is
> random and unknown. Every H1 result in this report is therefore a best-case upper
> bound, not a realistic result. Results without this assumption: `analysis/wps.md`.

The criterion and every definition were committed before any result
(`analysis/decision_criterion_wpc3.md`, 78fcd7d) and are not changed here.

- **Method configuration H1:** A1 with yaw sweeps (±180°, 30 °/s) also during the
  GNSS phase.
- **Seeds:** calibration on the development seeds 10001–10050 (the WP-C2 H1 runs);
  validation on 200 fresh seeds 30001–30200.
- **Runs:** GNU Octave 8.4.
- **Not changed:** Gate 2 and earlier WPs.

## Answer

**The criterion is met.** On the 200 fresh seeds, the inflated 95 % position
ellipse covers the true error:

| | t_loss + 60 s | t_loss + 120 s | required |
|---|---|---|---|
| coverage | 95.0 % (190/200) | 95.5 % (191/200) | ≥ 95 % |
| Clopper–Pearson 95 % interval | [91.0, 97.6] % | [91.6, 97.9] % | lower ≥ 90 % |

- **The 60 s result is exactly at the threshold.** One more miss would fail it
  (189/200 = 94.5 %).
- **k(t)** (knots at 0, 30, 60, 90, 120 s after t_loss): 1.153, 1.001, 1.001, 1.319,
  1.324.
  - From 30 to 60 s the filter's own covariance is enough on the development seeds.
  - It needs about 15 % inflation at t_loss and about 32 % late in the outage.
  - Required values at every 1 s point from 0 to 120 s, step 10 s: 1.15, 1.00,
    1.00, 1.00, 1.00, 1.00, 1.00, 1.07, 1.08, 1.15, 1.23, 1.32, 1.32.
  - Development coverage is 96 % at every 1 s point.
- **T_safe is short.**
  - With the inflated bound, a 50 m corridor half-width is reached at about 20 s
    after t_loss (10th–90th percentile 18–23 s), and 5 m within 2 s.
  - No seed stays inside any of the four widths for the whole 120 s.
- **The continue/return rule is rarely falsely confident.**
  - A false continue means the true error leaves the corridor while the rule still
    says continue.
  - It happens in 1–4 % of the seeds, depending on the width (table below), and at
    0.1–2.8 % of the continue points.
- **H1 against E0 on the fresh seeds.**
  - At 120 s, H1's median error is 18 % lower (95 % CI [+6, +30] %).
  - At 60 s it is 8 % lower, with a CI of [−3, +18] % that includes no gain.

## Validation details (200 fresh seeds, k(t) fixed)

### T_safe and the continue/return rule

The onboard bound is r95(τ) = k(τ)·sqrt(5.991·λ_max(P_pp(τ))).

| half-width w [m] | T_safe median [s] | 10th / 90th pct [s] | censored (> 120 s) | false continue: seeds [CP 95 %] | false continue: share of continue points |
|---|---|---|---|---|---|
| 5 | 2 | 2 / 2 | 0 % | 4.0 % (8/200) [1.7, 7.7] | 2.75 % |
| 15 | 7 | 7 / 8 | 0 % | 2.0 % (4) [0.5, 5.0] | 0.40 % |
| 30 | 13 | 12 / 15 | 0 % | 1.0 % (2) [0.1, 3.6] | 0.11 % |
| 50 | 20 | 18 / 23 | 0 % | 1.0 % (2) [0.1, 3.6] | 0.10 % |

- **Error used.** It is H1's navigation error, as if H1 flew with perfect tracking
  (FTE = 0; ASSUMPTION). In the runs E0 flies the vehicle.
- **Corridor test.** The full horizontal error is compared with the half-width, as
  in WP1b. This is conservative for a cross-track-only corridor.
- **Why T_safe is short.** The position covariance grows quickly once GNSS is lost:
  the absolute wind is not observable. The bound reaches 50 m within about 20 s.
  - So with this configuration, a vehicle that must stay within 50 m of its path
    should start its return within about 20 s of losing GNSS.
  - The false-continue rate says how often that decision would come too late.

### H1 against E0 (200 fresh seeds)

| time after t_loss | H1 median error [m] (95 % CI) | E0 median error [m] (95 % CI) | reduction 1 − H1/E0 (paired 95 % CI) |
|---|---|---|---|
| 60 s | 79.8 [73.2, 88.1] | 87.0 [80.2, 96.7] | +8 % [−3, +18] |
| 120 s | 208.0 [185.4, 223.5] | 255.2 [223.9, 282.8] | +18 % [+6, +30] |

- **Fresh seeds against development seeds.** On the development seeds (WP-C2), H1
  was +16 % / +28 % against E0, with errors of 68.3 / 173.1 m. On the fresh seeds
  the gain is smaller, and the errors larger (79.8 / 208.0 m).
- **How significant.** The 120 s gain is significant at the 95 % level; the 60 s
  gain is not.

## Choices and caveats

- **Form of k(t).** Piecewise linear with the 5 knots fixed by the user. The knot
  values minimize their sum subject to the required value at every 1 s point. This
  is solved exactly by dynamic programming on a 0.001 grid (`wpc3_knots.m`, checked
  against random feasible sets in `tests/test_wpc3.m`).
- **Calibration sample.** k(t) is set from 50 development seeds: at each point, 48
  of 50 covered. With that sample size the calibrated k carries its own sampling
  error, which shows in the exact-threshold result at 60 s.
- **Scope.** One path (straight, 5 m/s, sweeps), one wind (7 m/s, σ_u = 1.5 m/s),
  IMU level G1.
- **Platform.** MATLAB draws other random numbers, so a MATLAB re-run gives other
  per-seed values. Its 200-seed coverage should be read against the same criterion.
- **Interruption.** The container restarted once during the fresh runs, after 108
  of 200 seeds. The runs resumed from the saved per-seed files, so no seed was lost
  or repeated.

## Reproduce

From the repository root (MATLAB R2022b). This needs `results/wpc2_H1.mat` from
`wpc2_run_all`.

```
addpath('checks'); root = add_project_paths;
for d = {'wpr', 'wpc', 'wpc2', 'wpc3'}, addpath(fullfile(root, 'experiments', d{1})); end
wpc3_run_all              % 200 fresh seeds -> results/wpc3_fresh.mat, results/wpc3_summary.md
wpc3_run_all('summary')   % tables only
results = runtests('tests/test_wpc3.m')
```

- **Octave run time.** About 1.8 h on 4 processes (`wpc2_monte_carlo` with scenario
  'H1', estimator {'A1'}, on `30001:30200` split as `(i:4:end)`, then `wpr_merge`).
- **Tests (Octave 8.4).** `test_wpc3` passes.
