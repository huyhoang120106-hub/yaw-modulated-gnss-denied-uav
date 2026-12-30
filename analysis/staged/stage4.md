# Stage 4: escape times with E0-std (10 development seeds)

**Result:**
- **T4.1 PASS** and **T4.2 PASS** in all 4 cells.
- **T4.3: consistent with stage 3 in 2 of 4 cells.** It holds at W = 50 m in both drift
  levels, and not at W = 20 m.

| | |
|---|---|
| E0 | E0-std, frozen at 87b4e69, not modified |
| runner | `experiments/wpn/stage4_run.m` |
| check script | `checks/check_stage4.m`, committed before the flights (024e4e8) |
| results | `results/stage4*.mat` (not in git) |
| platform | Octave 8.4 |

**Setup:**
- 20 flights: development seeds 92101–92110 × gyro drift WORST / LOWER. No v2 test seed
  was used.
- MoTUS v1 days; G1 (heading 1°); estimator D2 drawn per seed; method N2; v2 t_loss design;
  GNSS off for 120 s.
- **The WORST flights equal the stage 3 MoTUS flights of the same seeds** (checked on
  92101: bit-identical).

**Definitions** (as `analysis/criterion_escape.md`):
- T_true = the first τ with |p − p̂| > W/2 (censored: 121).
- T_chi2 = the first τ with r95 = √(5.991 λ_max(P)) > W/2 (none: 120).
- Coverage = P(T_true ≥ T_chi2).

## Cells

| drift | W | N | T_true median | censored | median T_chi2/T_true | χ² coverage | T4.1 (≤ 1 censored) | T4.2 (median in [10, 120] s) |
|---|---|---|---|---|---|---|---|---|
| WORST | 20 m | 10 | 13 s | 0 | 0.69 | 90 % | PASS | PASS |
| WORST | 50 m | 10 | 25 s | 0 | 0.80 | **70 %** | PASS | PASS |
| LOWER | 20 m | 10 | 12 s | 0 | 0.87 | 90 % | PASS | PASS |
| LOWER | 50 m | 10 | 22 s | 0 | 0.93 | **80 %** | PASS | PASS |

## T4.3: consistency with stage 3

**Prediction.** "χ² coverage < 90 %" is predicted if the stage 3 MoTUS 90th percentile of
|e|/r95 (50 seeds) exceeds 1 before the cell's median T_true.
- That percentile first exceeds 1 at **τ = 3 s**, before every cell's median T_true
  (12–25 s). So all four cells are predicted below 90 %.
- The cells' own 10-seed curves exceed 1 already at τ = 0. At N = 10 the nearest-rank 90th
  percentile is the 9th value, so this is noisy.

| drift | W | predicted coverage < 90 % | observed coverage < 90 % | **consistent** |
|---|---|---|---|---|
| WORST | 20 m | yes | no (90 %) | **no** |
| WORST | 50 m | yes | yes (70 %) | **yes** |
| LOWER | 20 m | yes | no (90 %) | **no** |
| LOWER | 50 m | yes | yes (80 %) | **yes** |

**Reading:**
- At W = 50 m the prediction holds.
- At W = 20 m the coverage is exactly 90 %: 9 of 10, with 1 miss. With 10 seeds the
  coverage resolution is 10 points, and one more miss would make it consistent.
- The criterion is coarse at this N. It is not evidence that χ² is reliable at 20 m.

## Seeds with T_true < T_chi2

| cell | seed | MoTUS day | T_true | T_chi2 |
|---|---|---|---|---|
| WORST, 20 m | 92101 | 2018-12-20 | 8 s | 10 s |
| WORST, 50 m | 92101 | 2018-12-20 | 19 s | 20 s |
| WORST, 50 m | 92103 | 2018-11-15 | 17 s | 20 s |
| WORST, 50 m | 92110 | 2018-12-20 | 19 s | 20 s |
| LOWER, 20 m | 92104 | 2018-11-15 | 7 s | 9 s |
| LOWER, 50 m | 92103 | 2018-11-15 | 18 s | 20 s |
| LOWER, 50 m | 92110 | 2018-12-20 | 19 s | 20 s |

- Four of the seven misses are on 2018-12-20 (92101, 92110) and three on 2018-11-15
  (92103, 92104).
- Every miss is short: T_chi2 exceeds T_true by only 1–3 s.

## Notes (not tested)

- **The escape times are short**: medians 12–13 s at 20 m and 22–25 s at 50 m. That is far
  inside the 120 s outage, so censoring plays no role.
- **LOWER (no gyro drift) gives slightly *shorter* T_true than WORST** (12 / 22 against
  13 / 25 s), and a higher T_chi2/T_true (0.87 / 0.93).
  - A likely cause, not tested: E0-std's gyro-bias random walk is sized for the WORST
    drift.
  - With LOWER's driftless truth that Q is too large, so the bias estimate at t_loss is
    noisier.
  - With 10 seeds the difference is within the spread.

**Stopped after stage 4.**
