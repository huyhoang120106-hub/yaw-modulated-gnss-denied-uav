# WP-T: T_safe regime map of H1 + k(t)

> **Correction (WP-S, 2026-10-22).** In H1 the GNSS-phase yaw sweeps start at
> t_loss − 48 s, so the vehicle "knows" when GNSS will be lost. In practice t_loss is
> random and unknown. Every H1 result in this report is therefore a best-case upper
> bound, not a realistic result. Results without this assumption: `analysis/wps.md`.

The criterion and every definition were committed before any result
(`analysis/decision_criterion_wpt.md`, efd6d1a) and are not changed here.

- **Method:** H1 (A1 with yaw sweeps also during the GNSS phase) plus the WP-C3 k(t)
  overbound, calibrated cell by cell.
- **Grid: 9 cells.** σ_u ∈ {0.5, 1.0, 1.5, 2.5} m/s × IMU levels {G1, G0}, plus G2 at
  σ_u = 1.5 m/s.
- **Seeds, the same in every cell:** development 10001–10050 (k(t)); 100 fresh seeds
  40001–40100 (validation).
- **Runs:** GNU Octave 8.4.
- **Not changed:** Gate 2 and earlier WPs.

## Answer

**The criterion is not met.** Only 1 of 9 cells passes with its first calibration:
G1 at σ_u = 0.5 m/s.

The one recalibration fixed by the criterion covers all 50 development seeds. It
rescues 3 more cells (G1 at 1.0 and 1.5 m/s, and G2). G1 at 2.5 m/s and all four G0
cells still fail. These recalibrated results reuse the fresh seeds, so they are not
an independent validation.

Every failure is at the end of the outage or close to it. At t_loss + 120 s, the
failing cells cover 88–94 of 100 fresh seeds. The pass mark is 96, which the
Clopper–Pearson lower bound ≥ 90 % requires with n = 100.

- **Why it fails: 50 development seeds do not fix the tail at 120 s.**
  - **The reference cell.** G1 at σ_u = 1.5 m/s is exactly WP-C3, with the same
    k(t). It covered 95.5 % of 200 seeds there, and 95/100 here. A true coverage
    near 95 % passes the n = 100 test only about 44 % of the time.
  - **G0.** The development set is atypical at 120 s.
    - Uninflated, none of the 50 development seeds lies outside the 95 % ellipse
      (0/50). Of the 100 fresh seeds, 10–12 do.
    - The one-sided Fisher exact p is 0.006–0.015. The four G0 cells share seeds, so
      this is one observation, not four.
    - So the calibration gives k(120 s) ≈ 1.00 for G0. Even the recalibration, which
      covers every development seed, cannot see the fresh tail.
- **T_safe(50 m)** with each cell's final k(t), as a median [IQR]:

  | IMU level | σ_u = 0.5 m/s | 1.0 m/s | 1.5 m/s | 2.5 m/s |
  |---|---|---|---|---|
  | G1 | 44 s [40, 47] | 25 s [23, 28] | 19 s [18, 22] | 14 s [13, 15] |
  | G0 | 61 s [57, 65] | 43 s [42, 44] | 42 s [41, 42] | 42 s [42, 42] |
  | G2 | — | — | 19 s [18, 21] | — |

  - For G1, T_safe(50 m) falls steadily with the gust intensity.
  - For G0 it is about 42 s for every σ_u ≥ 1 m/s.
  - G2 is the same as G1 at that σ_u.
  - Every T_safe is below 120 s for every seed and width; none is censored.
- **The continue/return rule is rarely falsely confident.** At most 5 % of seeds see a
  false continue, in every cell, width and calibration. On G1 at σ_u = 2.5 m/s it is
  0 % everywhere.
- **H1 against E0 depends on the IMU level.**
  - **G1.** H1 is 16–32 % better at 120 s. The interval excludes 0 at σ_u = 0.5, 1.5
    and 2.5 m/s, but not at 1.0 m/s. At 60 s, H1 is better only at σ_u = 0.5 m/s.
  - **G0.** The two are identical by construction, as noted in the criterion. With
    no scale factor or cross-axis term, A1 is E0.
  - **G2.** H1 is significantly worse than E0: −30 % [−54, −8] at 60 s and −18 %
    [−48, −2] at 120 s.

## Figure

`results/fig_wpt_tsafe.png` (`figures/fig_wpt_tsafe.m`, from `results/wpt_summary.mat`):
T_safe(50 m) against σ_u, one line per IMU level.
- Each point is the median over the 100 fresh seeds, with its IQR.
- G2 is the extra point at 1.5 m/s.
- Circled points use the recalibrated k(t).

## Per-cell results (100 fresh seeds per cell)

### Calibration and coverage

| cell | k(t) at 0 / 30 / 60 / 90 / 120 s | dev coverage 60 / 120 s | fresh 60 s [CP 95 %] | fresh 120 s [CP 95 %] | result |
|---|---|---|---|---|---|
| G1, 0.5 | 1.204 / 1.134 / 1.336 / 1.411 / 1.363 | 98 / 96 % | 96/100 [90.1, 98.9] | 97/100 [91.5, 99.4] | **PASS** |
| G1, 1.0 | 1.153 / 1.014 / 1.267 / 1.330 / 1.311 | 98 / 96 % | 99/100 [94.6, 100] | 93/100 [86.1, 97.1] | FAIL |
| ↳ recalibrated | 1.268 / 1.130 / 1.371 / 1.619 / 1.619 | 100 / 100 % | 99/100 [94.6, 100] | 99/100 [94.6, 100] | pass (recal.) |
| G1, 1.5 | 1.153 / 1.001 / 1.001 / 1.319 / 1.324 | 96 / 96 % | 95/100 [88.7, 98.4] | 95/100 [88.7, 98.4] | FAIL |
| ↳ recalibrated | 1.235 / 1.034 / 1.223 / 1.468 / 1.473 | 100 / 100 % | 99/100 [94.6, 100] | 98/100 [93.0, 99.8] | pass (recal.) |
| G1, 2.5 | 1.143 / 1.001 / 1.001 / 1.001 / 1.001 | 100 / 96 % | 98/100 [93.0, 99.8] | 92/100 [84.8, 96.5] | FAIL |
| ↳ recalibrated | 1.226 / 1.155 / 1.001 / 1.001 / 1.025 | 100 / 100 % | 98/100 [93.0, 99.8] | 92/100 [84.8, 96.5] | FAIL |
| G0, 0.5 | 1.220 / 1.221 / 1.038 / 1.001 / 1.001 | 98 / 100 % | 94/100 [87.4, 97.8] | 94/100 [87.4, 97.8] | FAIL |
| ↳ recalibrated | 1.304 / 1.309 / 1.160 / 1.309 / 1.001 | 100 / 100 % | 97/100 [91.5, 99.4] | 94/100 [87.4, 97.8] | FAIL |
| G0, 1.0 | 1.234 / 1.217 / 1.002 / 1.056 / 1.001 | 98 / 100 % | 94/100 [87.4, 97.8] | 92/100 [84.8, 96.5] | FAIL |
| ↳ recalibrated | 1.284 / 1.089 / 1.510 / 1.512 / 1.001 | 100 / 100 % | 100/100 [96.4, 100] | 92/100 [84.8, 96.5] | FAIL |
| G0, 1.5 | 1.226 / 1.208 / 1.001 / 1.017 / 1.002 | 96 / 100 % | 95/100 [88.7, 98.4] | 88/100 [80.0, 93.6] | FAIL |
| ↳ recalibrated | 1.297 / 1.001 / 1.556 / 1.559 / 1.001 | 100 / 100 % | 100/100 [96.4, 100] | 88/100 [80.0, 93.6] | FAIL |
| G0, 2.5 | 1.227 / 1.220 / 1.001 / 1.061 / 1.001 | 96 / 100 % | 93/100 [86.1, 97.1] | 90/100 [82.4, 95.1] | FAIL |
| ↳ recalibrated | 1.300 / 1.001 / 1.331 / 1.331 / 1.020 | 100 / 100 % | 100/100 [96.4, 100] | 91/100 [83.6, 95.8] | FAIL |
| G2, 1.5 | 1.153 / 1.001 / 1.002 / 1.104 / 1.319 | 96 / 96 % | 94/100 [87.4, 97.8] | 97/100 [91.5, 99.4] | FAIL |
| ↳ recalibrated | 1.235 / 1.055 / 1.272 / 1.594 / 1.605 | 100 / 100 % | 99/100 [94.6, 100] | 100/100 [96.4, 100] | pass (recal.) |

- **Reference cell.** The G1, 1.5 m/s development k(t) is the WP-C3 k(t), to the
  digit. Its development runs are `results/wpc2_H1.mat`, reproduced bit for bit by the
  WP-T code (checked on seed 10001).
- **G0 versus G1.** In G0 the development coverage at 120 s is 100 % with k ≈ 1. In G1
  the 120 s knot is 1.31–1.36 for σ_u ≤ 1.5 m/s.

### T_safe [s] on the fresh seeds: median [25th, 75th percentile]

The bound is r95(τ) = k(τ)·sqrt(5.991·λ_max(P_pp(τ))). No seed is censored (> 120 s)
in any cell.

| cell | k(t) | w = 5 m | w = 15 m | w = 30 m | w = 50 m |
|---|---|---|---|---|---|
| G1, 0.5 | first | 2 [2, 2] | 14 [13, 16] | 28 [26, 31] | 44 [40, 47] |
| G1, 1.0 | first | 2 [2, 2] | 9 [9, 10] | 17 [16, 19] | 28 [26, 31] |
| | recalibrated | 1 [1, 1] | 9 [8, 9] | 16 [15, 18] | 25 [23, 28] |
| G1, 1.5 | first | 2 [2, 2] | 8 [7, 8] | 13 [12, 14] | 20 [19, 23] |
| | recalibrated | 1 [1, 1] | 7 [7, 8] | 13 [12, 14] | 19 [18, 22] |
| G1, 2.5 | first | 2 [2, 2] | 6 [6, 6] | 10 [10, 11] | 15 [14, 16] |
| | recalibrated | 1 [1, 1] | 6 [5, 6] | 10 [9, 10] | 14 [13, 15] |
| G0, 0.5 | first | 3 [3, 3] | 21 [21, 22] | 39 [37, 42] | 68 [64, 74] |
| | recalibrated | 2 [2, 2] | 20 [19, 20] | 36 [35, 39] | 61 [57, 65] |
| G0, 1.0 | first | 3 [3, 3] | 19 [19, 19] | 32 [31, 32] | 48 [46, 50] |
| | recalibrated | 2 [2, 2] | 20 [20, 20] | 33 [33, 34] | 43 [42, 44] |
| G0, 1.5 | first | 3 [3, 3] | 19 [18, 19] | 30 [30, 31] | 43 [43, 44] |
| | recalibrated | 2 [2, 2] | 20 [20, 20] | 33 [33, 33] | 42 [41, 42] |
| G0, 2.5 | first | 3 [3, 3] | 18 [18, 18] | 29 [29, 30] | 41 [41, 42] |
| | recalibrated | 2 [2, 2] | 20 [20, 20] | 33 [33, 33] | 42 [42, 42] |
| G2, 1.5 | first | 2 [2, 2] | 8 [7, 8] | 13 [12, 14] | 20 [19, 23] |
| | recalibrated | 1 [1, 1] | 7 [7, 8] | 13 [12, 14] | 19 [18, 21] |

- **Recalibration.** It changes T_safe(50 m) only slightly: by −7 to +1 s.
  - The recalibrated knots again minimize their sum, so a knot can come out lower than
    in the first calibration.
  - Example: G0 at 1.5 m/s has k(30 s) = 1.001 against 1.208.
- **Small widths.** At w = 5 m the bound is reached within 1–3 s in every cell.
- **G0 spread.** Its IQR is narrow (≤ 1 s at σ_u ≥ 1.5 m/s). The G0 position
  covariance after t_loss depends little on the seed.

### False confidence

This is the share of seeds whose true horizontal error leaves the corridor while the
rule still says continue, with its CP 95 % interval.

| cell | k(t) | w = 5 m | w = 15 m | w = 30 m | w = 50 m |
|---|---|---|---|---|---|
| G1, 0.5 | first | 1 % [0.0, 5.4] | 3 % [0.6, 8.5] | 4 % [1.1, 9.9] | 3 % [0.6, 8.5] |
| G1, 1.0 | first | 1 % [0.0, 5.4] | 1 % [0.0, 5.4] | 0 % [0.0, 3.6] | 2 % [0.2, 7.0] |
| | recalibrated | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] |
| G1, 1.5 | first | 1 % [0.0, 5.4] | 2 % [0.2, 7.0] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] |
| | recalibrated | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] |
| G1, 2.5 | both | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] |
| G0, 0.5 | first | 0 % [0.0, 3.6] | 2 % [0.2, 7.0] | 3 % [0.6, 8.5] | 5 % [1.6, 11.3] |
| | recalibrated | 0 % [0.0, 3.6] | 2 % [0.2, 7.0] | 2 % [0.2, 7.0] | 4 % [1.1, 9.9] |
| G0, 1.0 | first | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 2 % [0.2, 7.0] | 3 % [0.6, 8.5] |
| | recalibrated | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 3 % [0.6, 8.5] | 1 % [0.0, 5.4] |
| G0, 1.5 | first | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 1 % [0.0, 5.4] | 2 % [0.2, 7.0] |
| | recalibrated | 0 % [0.0, 3.6] | 3 % [0.6, 8.5] | 4 % [1.1, 9.9] | 1 % [0.0, 5.4] |
| G0, 2.5 | first | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 1 % [0.0, 5.4] | 3 % [0.6, 8.5] |
| | recalibrated | 0 % [0.0, 3.6] | 3 % [0.6, 8.5] | 5 % [1.6, 11.3] | 4 % [1.1, 9.9] |
| G2, 1.5 | first | 1 % [0.0, 5.4] | 2 % [0.2, 7.0] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] |
| | recalibrated | 0 % [0.0, 3.6] | 1 % [0.0, 5.4] | 0 % [0.0, 3.6] | 0 % [0.0, 3.6] |

- **Continue points.** Their false share is at most 0.6 % in every cell
  (`results/wpt_summary.md`).
- **Recalibration effect.** The rate can rise slightly after recalibration (G0 at
  1.5 and 2.5 m/s, w = 15–30 m).
  - The recalibrated k(30 s) is lower there (1.001 against 1.21–1.22), which moves
    T_safe(15–30 m) later.
  - Example: G0 at 1.5 m/s, from 19 to 20 s and from 30 to 33 s.
- **Error used.** It is H1's navigation error with FTE = 0 (ASSUMPTION), as in WP-C3.

### H1 against E0

Median current horizontal error [m] on the fresh seeds, with the 95 % bootstrap CI.

| cell | H1 60 s | E0 60 s | 1 − H1/E0, 60 s | H1 120 s | E0 120 s | 1 − H1/E0, 120 s |
|---|---|---|---|---|---|---|
| G1, 0.5 | 39.5 [34.1, 41.5] | 57.4 [47.7, 62.8] | +31 % [+17, +42] | 79.7 [70.6, 84.5] | 117.2 [103.7, 138.9] | +32 % [+24, +44] |
| G1, 1.0 | 72.2 [60.9, 77.8] | 81.8 [70.2, 94.5] | +12 % [−5, +29] | 163.1 [142.7, 179.4] | 193.6 [156.6, 233.6] | +16 % [−7, +35] |
| G1, 1.5 | 93.1 [78.6, 99.6] | 92.7 [78.7, 104.3] | −0 % [−19, +20] | 226.9 [212.8, 242.1] | 270.9 [240.4, 341.0] | +16 % [+3, +34] |
| G1, 2.5 | 120.7 [104.5, 132.9] | 111.3 [89.4, 134.6] | −8 % [−37, +17] | 283.4 [248.8, 319.1] | 383.1 [329.8, 480.5] | +26 % [+10, +45] |
| G0, 0.5 | 20.5 [18.9, 24.2] | = H1 | 0 | 47.0 [37.7, 51.1] | = H1 | 0 |
| G0, 1.0 | 33.6 [28.9, 39.9] | = H1 | 0 | 76.1 [63.5, 80.9] | = H1 | 0 |
| G0, 1.5 | 42.5 [37.0, 47.5] | = H1 | 0 | 98.2 [88.6, 114.7] | = H1 | 0 |
| G0, 2.5 | 43.4 [40.9, 50.2] | = H1 | 0 | 134.2 [116.2, 155.1] | = H1 | 0 |
| G2, 1.5 | 90.1 [80.6, 101.5] | 69.2 [61.6, 80.4] | −30 % [−54, −8] | 217.2 [198.4, 254.2] | 184.3 [163.8, 206.4] | −18 % [−48, −2] |

- **G0: A1 is E0.**
  - In G0 the true scale factor and cross-axis terms are 0, so the estimator's s and c
    priors are 0 and A1's tilt noise q_c = σ_c²·T_leg is 0.
  - A1 (c held at 0, plus tilt noise) is then E0 exactly. All the H1 and E0 numbers
    are equal.
- **G2: H1 is worse than E0.**
  - E0 is better here than in G1 at the same σ_u (69 against 93 m at 60 s). Its
    gyro-bias random walk is the Phase 2 one, which is larger.
  - H1 does not gain from that. The H1 advantage of WP-C2 / WP-C3 does not carry
    over to the thermal-drift IMU.
  - This is a measured outcome; its mechanism was not investigated in WP-T.
- **Gust and IMU level.**
  - At the same σ_u, G0 errors are less than half of G1's.
  - G1 keeps every ICM-20689 tolerance: uniform turn-on biases up to ±5 °/s and
    ±80 mg, ±2 % scale and cross-axis. G0, the RotorS plugin, has none of the scale
    or cross-axis terms, and its turn-on biases are smaller (0.5 °/s, 0.196 m/s²).

## Choices and caveats

- **Recalibrated results are not independent.** The fresh seeds had already been
  seen. A cell that passes only after recalibration is reported as "pass (recal.)",
  never as validated.
- **Sample size.**
  - With n = 100, passing needs ≥ 96/100, which is stricter than the 95 % point
    target.
  - With 50 development seeds the 48th order statistic is a noisy 95 % quantile.
  - The WP-C3 k(t) itself, validated on 200 seeds, fails this test on these 100.
- **G0 development set.** It is atypical at 120 s (0/50 against 10–12/100 outside
  the uninflated ellipse; one-sided Fisher exact p = 0.006–0.015). That is why even
  the rank-50 recalibration gives k(120 s) ≈ 1 for G0.
  - No code difference between the two seed sets was found: the same code, draw order
    and level settings are used.
  - Common random numbers make this one observation shared by the four G0 cells.
- **Level definitions (criterion file).**
  - G0 follows the RotorS / PX4-SITL ADIS16448 model, including the estimator's sensor
    model.
  - G2 draws the thermal coefficient uniformly within the datasheet bound, ΔT = 2 °C.
    "Worst case" names the level; the coefficient is not pinned at the bound.
- **Error used.** H1's navigation error with FTE = 0 (ASSUMPTION). The corridor test
  uses the full horizontal error, as in WP1b and WP-C3.
- **Platform.** Octave. MATLAB draws other random numbers, so a MATLAB re-run gives
  other per-seed values.
- **Interruptions.** The container restarted three times during the runs. The runs
  resumed from the saved per-seed files, so no seed was lost or repeated.

## Reproduce

From the repository root (MATLAB R2022b). This needs `results/wpc2_H1.mat` from
`wpc2_run_all`.

```
addpath('checks'); add_project_paths; addpath('experiments/wpt');
wpt_run_all              % 8 x 50 development + 9 x 100 fresh runs, summary, figure
wpt_run_all('summary')   % tables (results/wpt_summary.md, .mat) and figure only
results = runtests('tests/test_wpt.m')
```

- **Octave run time.** About 9 h on 4 processes, about 95 s per run.
  - Parallel workers call `wpt_run(i_cell, set, part, 4)`.
  - `wpt_run_all('summary')` merges the part files.
- **Tests (Octave 8.4).** `test_wpt`, `test_wpc3`, `test_wpc2` and `test_wpr` pass.
