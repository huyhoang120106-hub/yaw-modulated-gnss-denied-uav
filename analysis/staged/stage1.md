# Stage 1: E0 gyro-bias Q matched to the stage 0 truth; consistency with GNSS on

**Result: FAIL.** T1.1 FAIL, T1.2 PASS, T1.3 FAIL. As instructed, nothing was fixed and no
later stage was started.

| | |
|---|---|
| code, runner and check script | 04db03c, committed before the flights |
| runner | `experiments/wpn/stage1_run.m` |
| check script | `checks/check_stage1.m` |
| results | `results/stage1_part*.mat`, `results/stage1.mat` (not in git) |
| platform | Octave 8.4 |

**Flights:**
- 20 development seeds, 92101–92120. No v2 test seed (93201–93400) was used.
- GNSS on for the whole 600 s flight (t_loss = 600 s, no outage).
- MoTUS wind of the v1 days (2018-11-15, 11-25, 12-20).
- G1 on the consolidated platform: drift WORST (stage 0), heading 1°.
- Estimator D2 drawn per seed (main case).
- N2 with the step 0 fix: two take-off sweep cycles 5–53 s, k_d as a consider state.

## Q derivation (E0 gyro-bias random walk)

The truth drift per axis (stage 0) is b_{k+1} = a b_k + s n_k, with a = e^(−dt/τ),
s = σ∞ √(1 − a²) and n_k standard normal.

E0 models the gyro bias as a random walk, x_{k+1} = x_k + w_k with Var(w_k) = q² dt. It
also carries the constant turn-on bias in the same state.

**Matching:** the per-step variance increment is matched exactly:

  q² dt = s² = σ∞² (1 − e^(−2 dt/τ))  →  q = σ∞ √((1 − e^(−2dt/τ))/dt) = 9.21e-5 rad/s/√s

with σ∞ = 0.866 °/s, τ = 53 880 s and dt = 5 ms. The first-order form √(2σ∞²/τ) differs
from this by about dt/(2τ) ≈ 5e-8 (relative).

**Not matched, deliberately:** the transition. E0 keeps 1, against a for the truth drift.
- Over a 720 s flight the truth drift decays by a^n = e^(−720/τ) = 0.987, a 1.3 % effect.
- Applying a in E0 would also decay the constant turn-on bias that shares the state.

Code: `config/sk8_px4_params.m` (`c.imu.q_bg`); a test in `tests/test_wpn.m` checks it.

## Checks

N = 20 seeds. Bands: two-sided 95 % χ² band of the seed-averaged statistic.

| check | criterion | numbers | result |
|---|---|---|---|
| **T1.1** NEES of p, v, tilt, gyro bias (9 dof), seed average, 1 Hz steps with t > 30 s | inside [7.24, 10.95] for ≥ 90 % of 570 steps | inside **0.0 %**; median **50.6**; above 100 %. NEES/dof per block: p 0.88, v 1.00, **tilt 6.51**, b_g 1.06 | **FAIL** |
| **T1.2** NIS of GNSS updates (2 dof), seed average, every 5 Hz epoch | inside [1.22, 2.97] for ≥ 90 % of 2999 epochs | inside **95.1 %** (t > 30 s: 95.1 %); median 1.98; below 2.3 %, above 2.6 % | **PASS** |
| **T1.3** gyro bias at 100 s | \|b̂ − b\| < 2σ for ≥ 18 of 20 seeds on each axis | x **20**, y **17**, z **17** of 20. Misses: 92102 (y 2.02), 92104 (y 2.54, z 2.41), 92109 (y 2.36, z 2.42), 92110 (z 2.66) | **FAIL** |

## Diagnosis from the logged data (no further flights)

| quantity (t > 30 s) | value |
|---|---|
| NEES/dof: p+v / tilt+b_g / v+tilt / tilt+p / all 9 | 0.94 / 6.03 / 7.16 / 3.71 / 5.82 |
| tilt error RMS against mean σ, axis N | 0.0110 against 0.0038 rad (ratio 2.85) |
| tilt error RMS against mean σ, axis E | 0.0084 against 0.0038 rad (ratio 2.22) |
| share of the tilt error that is a constant per seed (\|time mean\| / RMS) | 0.67, 0.68 |
| tilt NEES/dof by window 0–5 / 5–53 (sweeps) / 53–100 / 100–300 / 300–600 s | 2.83 / 6.19 / 5.12 / 6.26 / 6.66 |
| tilt NEES/dof per seed | 1.1 to 10.7, except 92107 with 63.5 |
| without 92107 (information only, not a check) | median of the 9-dof NEES 27.0, inside the band 0 % |

**Reading:**
- Position, velocity and gyro bias are consistent on their own (NEES/dof 0.9–1.1). GNSS
  innovations are consistent too (T1.2).
- The inconsistency is in **tilt**. Its error is 2–3 times E0's σ, mostly a constant
  offset per seed.
- The offset sets in by the end of the take-off sweeps (5–53 s), and does not grow or
  shrink afterwards.
- The T1.3 misses are on y and z, and on seeds with large tilt error. The yaw rate
  couples z with the x / y bias through the c states.

## Cause hypotheses (not tested, not fixed)

1. **Tilt / accelerometer-bias separation is overconfident.**
   - In the 2D model, tilt is seen only through v̇ = g θ + R f_d/m. The accelerometer
     gives f_d/m + b_a, so g δθ = −R δb_a.
   - The two separate only while the heading changes (sweeps 5–53 s).
   - E0 treats the accelerometer model error as white (`acc_model_sigma` 0.05 m/s²).
   - The drag error from the 20 Hz measured turbulence and the D2 / k_d mismatch is
     correlated over seconds. So E0 counts the sweep data as more independent information
     than it is.
   - Fits: the offset is constant per seed, appears during the sweeps, and the 1σ tilt of
     0.0038 rad (0.037 m/s² of b_a) is tighter than the drag noise.
2. **Unmodelled IMU error terms in the tilt channel.**
   - The truth draws accelerometer scale and cross-axis (Sa, ±2 %) and gyro x / y scale
     and cross-axis (Sg, ±2 %).
   - E0 models only s (z scale) and c (x / y response to the yaw rate).
   - A ±2 % scale on the figure-eight tilt rates, or Sa acting on the horizontal drag,
     would bias tilt without entering P.
3. **One seed dominates the average, but the failure stands without it.**
   - Seed 92107 (2018-11-25) alone has tilt NEES/dof 63.5.
   - Without it the median NEES is still 27, so the failure does not depend on it.
   - The seed may hit a wind segment beyond the model, for example a gust or turbulence
     regime of that day; not checked.
4. **(Weaker) The truth drift and E0's random walk on the gyro bias.**
   - The b_g block alone is consistent (1.06/dof) and Q is matched, so this is unlikely
     to be the main cause.
   - The y / z misses could still come from the tilt error coupling into the bias
     estimates through the gyro-to-tilt dynamics.

**Stopped after stage 1 (FAIL).**
