# Stage 1a: what makes E0's tilt inconsistent (diagnosis only; E0 unchanged)

| | |
|---|---|
| code, runner variants and check script | 3b758ff, committed before the flights |
| runner | `experiments/wpn/stage1_run.m` |
| check script | `checks/check_stage1a.m` |
| log | `results/stage1a.mat`, `results/stage1a_D*_part*.mat` (not in git) |
| platform | Octave 8.4 |

**Setup:**
- 100 flights: 5 variants × the 20 development seeds 92101–92120. No v2 test seed was used.
- Each flight as in stage 1: GNSS on for 600 s, MoTUS v1 days, G1 drift WORST, heading 1°,
  N2 with the step 0 fix.
- One factor is removed at a time:

| variant | change |
|---|---|
| D0 | baseline |
| D1 | no accelerometer or gyro scale-factor and cross-axis errors in the truth (Sa = Sg = 0, after the same draws) |
| D2 | truth wind = the centred 10 s moving mean of the same MoTUS segment |
| D3 | estimator drag exact: D2 = truth, k_d = 1. The ±15 % prior stays in P as a consider state |
| D4 | D1 + D2 + D3 |

**Reproduction check C1a.0: PASS.** D0 equals stage 1 bit for bit, in every logged field
(20 seeds), except the wall time.

## Results

- **Tilt NEES/dof:** the median over the 1 Hz steps with t > 30 s of the seed-mean tilt NEES
  / 2.
- **Offset:** per seed, the time mean of the tilt error after the take-off sweep
  (53 < t ≤ 600 s), as its magnitude and over the time-mean tilt σ.

| variant | tilt NEES/dof | 9-dof NEES/dof | GNSS NIS in band | \|offset\| RMS over seeds | median \|offset\|/σ |
|---|---|---|---|---|---|
| D0 baseline | **6.47** | 5.63 | 95.1 % | 12.5 mrad | 1.74 |
| D1 no scale / cross-axis | **3.83** | 3.24 | 95.3 % | 9.4 mrad | 1.01 |
| D2 no 20 Hz turbulence | **2.92** | 2.48 | 95.2 % | 8.0 mrad | 1.29 |
| D3 exact drag in E0 | **6.77** | 6.01 | 95.1 % | 12.7 mrad | 1.71 |
| D4 D1 + D2 + D3 | **1.91** | 1.57 | 95.2 % | 5.9 mrad | 0.80 |

**Per-seed |offset| in mrad (|offset|/σ):**

| seed | D0 | D1 | D2 | D3 | D4 |
|---|---|---|---|---|---|
| 92101 | 11.9 (3.2) | 11.7 (3.1) | 3.2 (0.9) | 11.3 (3.1) | 3.8 (1.0) |
| 92102 | 2.8 (0.7) | 1.7 (0.5) | 4.4 (1.2) | 2.9 (0.8) | 2.1 (0.6) |
| 92103 | 4.5 (1.2) | 3.1 (0.8) | 0.2 (0.0) | 4.5 (1.2) | 1.4 (0.4) |
| 92104 | 8.9 (2.3) | 3.3 (0.9) | 5.1 (1.3) | 9.1 (2.4) | 2.1 (0.6) |
| 92105 | 2.0 (0.5) | 1.1 (0.3) | 2.3 (0.6) | 2.0 (0.5) | 1.9 (0.5) |
| 92106 | 4.8 (1.3) | 5.4 (1.4) | 5.8 (1.5) | 5.1 (1.4) | 4.4 (1.2) |
| **92107** | **42.2 (11.0)** | **1.4 (0.4)** | 3.1 (0.8) | 6.5 (1.6) | 3.4 (0.9) |
| 92108 | 3.9 (1.1) | 3.8 (1.0) | 2.1 (0.6) | 3.7 (1.0) | 2.8 (0.7) |
| 92109 | 6.1 (1.6) | 3.3 (0.9) | 6.8 (1.7) | 6.3 (1.6) | 5.0 (1.2) |
| 92110 | 17.1 (4.4) | 18.0 (4.6) | 14.1 (3.4) | 17.3 (4.4) | 13.8 (3.3) |
| 92111 | 4.7 (1.2) | 8.9 (2.3) | 8.9 (2.2) | 5.0 (1.3) | 2.3 (0.6) |
| 92112 | 11.0 (2.9) | 27.1 (7.1) | 5.1 (1.3) | 10.6 (2.8) | 4.0 (1.1) |
| 92113 | 9.1 (2.4) | 3.3 (0.9) | 4.2 (1.1) | 9.0 (2.4) | 1.6 (0.4) |
| 92114 | 9.8 (2.7) | 10.0 (2.7) | 1.3 (0.3) | 14.3 (3.8) | 1.2 (0.3) |
| 92115 | 7.9 (1.8) | 7.0 (1.6) | 14.7 (3.3) | 7.7 (1.8) | 11.3 (2.6) |
| 92116 | 3.0 (0.8) | 3.8 (1.0) | 3.8 (1.0) | 2.8 (0.7) | 2.8 (0.7) |
| 92117 | 13.3 (3.5) | 11.9 (3.2) | 10.7 (2.8) | 15.0 (4.0) | 10.5 (2.8) |
| 92118 | 10.1 (2.6) | 3.2 (0.8) | 4.8 (1.3) | 9.9 (2.6) | 2.7 (0.7) |
| 92119 | 6.5 (1.7) | 8.9 (2.3) | 19.3 (4.9) | 41.8 (10.9) | 9.2 (2.3) |
| 92120 | 2.6 (0.7) | 3.0 (0.8) | 6.9 (1.8) | 2.9 (0.8) | 6.6 (1.7) |

## Seed 92107 wind segment (measured speed over the 600 s flight)

| | mean | std | max | max gust (max − mean) | TI (std/mean) |
|---|---|---|---|---|---|
| 92107 (2018-11-25) | 2.79 m/s | 0.83 | 4.97 | 2.18 | 0.30 |
| other 19: median | 2.44 | 0.63 | 4.59 | 2.27 | 0.31 |
| other 19: range | 0.85–3.71 | 0.30–1.27 | 1.90–7.70 | 1.05–4.00 | 0.17–0.50 |

**92107's wind is ordinary**: every statistic is inside the range of the other 19 seeds,
and near their median.

**Its outlier is the IMU, not the wind.**
- Removing the scale / cross-axis errors (D1) brings its offset from 42.2 to 1.4 mrad,
  and from 11.0σ to 0.4σ.
- Smoothing the wind (D2) also lowers it, to 3.1 mrad. The scale / cross-axis terms act
  on the specific force, which the turbulence modulates.

## Wind and offsets

Spearman rank correlation, over the 20 seeds, of the |offset| with the wind statistics:

| | mean | std | max | max gust | TI |
|---|---|---|---|---|---|
| D0 | 0.54 | **0.75** | 0.63 | 0.63 | −0.22 |
| D4 | 0.02 | 0.15 | 0.07 | 0.18 | −0.01 |

In D0 the offsets grow with wind variability. In D4 they no longer depend on the wind.

## Conclusion

1. **No single factor brings tilt NEES/dof from 6.5 to about 1.**
   - **The 20 Hz turbulence (D2)** is the largest single factor: 6.47 → 2.92 (−55 %).
   - **The IMU scale-factor and cross-axis errors (D1)** are next: 6.47 → 3.83 (−41 %).
     They are the whole cause of the 92107 outlier.
   - **The estimator drag mismatch (D3)** does not matter: 6.47 → 6.77.
2. **Together (D4) they reach 1.91, not about 1.**
   - The D4 offsets no longer correlate with the wind (ρ ≤ 0.18).
   - Four seeds keep offsets of 2.3–3.3σ after all three removals: 92110, 92115, 92117
     and 92119.
   - So a residual source of about a factor 2 remains, not identified here. Candidates:
     - **effects that remain in D2:** the wind slower than 10 s (non-stationary mean;
       E0's mean-wind random walk is 0.01 m/s/√s) is still in D2 and D4;
     - **the E0 model itself:** linearization of the tilt / heading / bias coupling
       during the ±180° sweeps, and the heading noise model;
     - **sample size:** a 20-seed sample with heavy per-seed tails.
3. **The factors interact; they do not add.**
   - Removing one factor can raise single seeds. Examples: 92112 (11.0 → 27.1 mrad in
     D1), 92119 (6.5 → 19.3 in D2 and 41.8 in D3), 92115 (7.9 → 14.7 in D2).
   - In each case the remaining errors no longer cancel.
   - Per-seed results are therefore indicative only. The variant medians are the
     comparison.

**Stopped after stage 1a.**
