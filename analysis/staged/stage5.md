# Stage 5: methods, dev runs, test days, final criterion

**Dev results only (no claim).** Development seeds 92101–92150 only; no test seed
(93201–93400) and no test day was flown.

| | |
|---|---|
| E0-std | frozen at 87b4e69, not modified |
| FEJ | a separate file, `estimator/wps_ekf_step_fej.m` |
| code and scripts | 133a3e9, committed before the flights |
| runner | `experiments/wpn/stage5_run.m` |
| summary script | `checks/check_stage5.m` |
| results | `results/stage5*.mat` (not in git) |
| platform | Octave 8.4 |

**Dev flights (270):** MoTUS v1 days, G1, v2 t_loss design, E0-std in the loop with a
shadow FEJ copy.

| configuration | seeds | flights |
|---|---|---|
| main (drift WORST, heading 1°, dT 2, D2 drawn), D−, D+ | 92101–92150 | 3 × 50 |
| LOWER, heading 0.115°, heading 3°, dT 1, dT 4, no sweeps | 92101–92120 | 6 × 20 |

## Methods (as implemented in `checks/check_stage5.m`)

| method | definition |
|---|---|
| M0a | χ² from E0-std |
| M0b | E0-std's P × k. *cov:* the smallest k with calibration coverage ≥ 90 %. *nees:* k = calibration mean position NEES / 2 = 2.89 |
| M0c | χ² from the FEJ copy. *raw:* k = 1. *cov:* as M0b. Scored against the FEJ estimate's own T_true |
| M1 | multiplicative split conformal on T_true/max(T_chi2, 1), α = 0.10 |
| M2 | M1 plus the scores of the earlier flights of the cell, in seed order |

**Calibration in dev:** the 50 main flights on the other two v1 days (leave one day out),
for every cell. k and q are fitted per W.

**FEJ.** The Jacobian is evaluated at the first estimate, i.e. the propagated prior of the
previous step, x̂(k|k−1), as in the standard FEJ-EKF.
- It was implemented in this session. It equals E0-std when the first estimate equals the
  posterior (checked).
- At 200 Hz the prior and the posterior of consecutive steps differ very little.
- On the dev flights FEJ's position estimate differs from E0-std's by < 1 m. Its
  covariance differs by about 1e-4 (relative) at the end of the outage.
- **M0c is therefore identical to M0a and M0b in every dev cell.** FEJ, as defined, does
  not change E0-std's consistency here.

## T5.1: pipeline end-to-end

0 of 270 flights have a non-finite estimate, covariance or shadow log, or a divergence:
**PASS.**

## T5.2: runtime (with the shadow FEJ filter)

| configuration | s / flight | N = 200 per cell on 4 workers |
|---|---|---|
| main / D− / D+ | 194 / 186 / 183 | 2.7 / 2.6 / 2.5 h |
| LOWER, heading 0.115° / 3°, dT 1 / 4, no sweeps | 180–187 | 2.5–2.6 h each |

The final test plan has 2000 flights:
- calibration 200;
- pass cells 3 × 200;
- sensitivity 5 × 200;
- (C) 200.

That is about **26 h on 4 workers.**

## T5.3: dev results (coverage [CP 95 %] / median T_M / T_true)

### Pass-type cells (N = 50)

| cell | T_true median (censored) | M0a | M0b cov (k) | M0b nees | M0c raw | M0c cov | **M1** (q) | **M2** |
|---|---|---|---|---|---|---|---|---|
| main 20 m | 15 s (0) | 94 % / 0.61 | 94 % / 0.62 (1.00) | 100 % / 0.20 | = M0a | = M0b | **94 % / 0.56** (0.90) | **94 % / 0.61** |
| main 50 m | 26 s (1) | 80 % [66, 90] / 0.75 | 88 % / 0.71 (1.15) | 100 % / 0.50 | = M0a | = M0b | **92 % [81, 98] / 0.68** (0.90) | **88 % / 0.68** |
| D− 20 m | 14 s (0) | 92 % / 0.64 | 92 % / 0.64 (1.00) | 100 % / 0.22 | = | = | **94 % / 0.57** | **94 % / 0.58** |
| D− 50 m | 25 s (2) | 76 % [62, 87] / 0.80 | 84 % / 0.77 (1.15) | 100 % / 0.53 | = | = | **88 % [76, 95] / 0.73** | **90 % / 0.73** |
| D+ 20 m | 15 s (0) | 94 % / 0.62 | 94 % / 0.63 (1.00) | 100 % / 0.20 | = | = | **94 % / 0.56** | **94 % / 0.58** |
| D+ 50 m | 26 s (1) | 84 % / 0.73 | 90 % / 0.68 (1.15) | 100 % / 0.48 | = | = | **90 % / 0.66** | **90 % / 0.66** |

### Sensitivity cells (N = 20, main drag case; same calibration)

| cell | T_true median | M0a | M0b cov | M1 | M2 |
|---|---|---|---|---|---|
| LOWER 20 m | 18 s | 95 % / 0.54 | 95 % / 0.56 | 95 % / 0.50 | 95 % / 0.51 |
| LOWER 50 m | 28 s | 90 % / 0.69 | 100 % / 0.64 | 100 % / 0.61 | 100 % / 0.62 |
| heading 0.115° 20 m | 19 s | 95 % / 0.49 | 95 % / 0.51 | 95 % / 0.46 | 95 % / 0.46 |
| heading 0.115° 50 m | 28 s | 85 % / 0.68 | 95 % / 0.64 | 100 % / 0.61 | 95 % / 0.62 |
| heading 3° 20 m | 18 s | 95 % / 0.50 | 95 % / 0.55 | 95 % / 0.50 | 95 % / 0.52 |
| heading 3° 50 m | 28 s | 85 % / 0.68 | 95 % / 0.64 | 100 % / 0.61 | 95 % / 0.62 |
| dT 1 20 m | 18 s | 100 % / 0.50 | 95 % / 0.51 | 95 % / 0.47 | 95 % / 0.49 |
| dT 1 50 m | 28 s | 90 % / 0.69 | 95 % / 0.63 | 100 % / 0.60 | 100 % / 0.62 |
| dT 4 20 m | 16 s | 95 % / 0.56 | 85 % / 0.58 | 90 % / 0.52 | 90 % / 0.56 |
| dT 4 50 m | 26 s | 85 % / 0.76 | 90 % / 0.72 | 95 % / 0.69 | 95 % / 0.69 |

M0c equals M0a / M0b in every sensitivity cell too.

### Observations (dev, no claim)

1. **χ² (M0a) under-covers at 50 m** (76–84 %) and is about right at 20 m (92–94 %).
   M0b's scalar is k = 1.00 at 20 m and 1.15 at 50 m.
2. **The conformal margin q is 0.90**: M1 shortens T_chi2 by 10 %. It reaches 88–94 %
   coverage in the main cells.
3. **The efficiency comparison of the final rule does not hold on dev.** Against M0b / M0c
   at their coverage setting:
   - M1's median T/T_true is **0.89–0.97×** in the six pass-type cells;
   - M2's is **0.91–0.98×**.

   The rule needs ≥ 1.10×. Both reach their coverage by shortening the χ² time slightly,
   so neither is more efficient. Unless the test data behave differently, **PASS(B) is
   unlikely.** This is a dev observation, not a result.
4. **LOWER against WORST:** in dev, LOWER has *longer* T_true (18 / 28 s against 15 / 26 s)
   and higher coverage (95 / 90 % for M0a against 94 / 80 %).
   - This is the opposite of stage 4, where the 10 seeds 92101–92110 gave 12 / 22 against
     13 / 25 s.
   - Here 20 seeds give 92101–92120. The direction is not stable at these N.
   - The drift level matters little before the escape (stage 0 / pre-v2 check).
5. **Heading noise (0.115° / 1° / 3°) changes nothing visible.** dT 4 shortens T_true at
   20 m a little (16 against 18 s for dT 1).

## (C): take-off sweeps

On seeds 92101–92120, main configuration:

| W | median T_true with sweeps | without | paired median difference |
|---|---|---|---|
| 20 m | 19 s | 20 s | +0 s |
| 50 m | 28 s | 28 s | +0 s |

The take-off sweeps do not change the escape time on these seeds.

## T5.4: test days (committed before any test run, 069bf6c)

**2018-11-01, 2018-11-08, 2018-11-28, 2018-12-03, 2018-12-06, 2018-12-27.**

They were selected by wind statistics only: the median 10-minute mean speed and std lie
within the calibration days' range ±10 %. Details and the excluded calm / windy days are in
`analysis/staged/stage5_test_days.md`.

## T5.5: final criterion (frozen)

`analysis/criterion_escape_v2.md`, section "Final criterion (stage 5)", **frozen at commit
ece4b21e6549d7f87e696f0d6679c0abb3b08621**, before any test run.

| item | value |
|---|---|
| calibration | 94001–94200 on the v1 days |
| test | 93201–93400 on the six test days, N = 200 per cell |
| pass cells | W {20, 50} × {main, D−, D+}, drift WORST |
| PASS(B) | M1 or M2 has coverage ≥ 90 % (CP lower ≥ 85 %) **and** median T/T_true ≥ 1.10 × that of both M0b and M0c at their coverage setting, in every pass cell |
| reported | M0a, M0b (NEES k), M0c (raw), the sensitivity cells, per-day coverage, (C) |

**Not done here, as instructed:** the calibration / test runner for the final design, and
any test run.

**Stopped after stage 5.**
