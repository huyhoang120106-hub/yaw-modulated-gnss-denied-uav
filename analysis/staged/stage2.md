# Stage 2: E0-std at t_loss (50 development seeds)

**Result: T2.1 PASS, T2.2 PASS, T2.3 listed.**

| | |
|---|---|
| E0 | E0-std, frozen at 87b4e69 (`experiments/wpn/wpn_e0_std.m`), not modified. Since the freeze, the estimator and E0-std files are unchanged; `wpn_simulate` gained only the t_loss snapshot (flight unchanged, test) |
| runner | `experiments/wpn/stage2_run.m` |
| check script | `checks/check_stage2.m`, committed before the flights (785aa72) |
| results | `results/stage2*.mat` (not in git) |
| platform | Octave 8.4 |

**Setup:**
- 50 development seeds, 92101–92150. No v2 test seed (93201–93400) was used.
- The v2 design: t_loss ~ U[120, 600] s, 120 s outage, same draws.
- MoTUS wind of the v1 days; G1 on the consolidated platform (drift WORST, heading 1°).
- Estimator D2 drawn per seed (main case); method N2.

**Correction after the flights:** the check script preallocated 19 columns for an 18-value
row and stopped with an error before printing anything. Only that count was fixed
(commit af04cf8); no threshold changed, and no
flight was rerun.

**Definitions at t_loss:**
- **Wind error:** |ŵ − w| with ŵ = mean-wind + gust states. w is the instantaneous true
  wind (as the v1 step 0 check); its 10 s mean is also reported.
- **"M":** √(eᵀP⁻¹e), the Mahalanobis error.
- **Accelerometer bias:** "effective" = turn-on + thermal + the f_z cross-axis term
  S_a(1:2,3) f_z. E0's b_a absorbs that term, since it is a constant body-frame offset.
  "turn-on only" leaves the cross-axis term out, for comparison.

## Checks

| check | criterion | numbers | result |
|---|---|---|---|
| **T2.1** | instantaneous wind error < 1 m/s for ≥ 90 % of the seeds | **45 of 50 (90 %)**; against the 10 s mean, 37 of 50 | **PASS** (at the threshold) |
| **T2.2** | no seed above the v1 maximum of 1.88 m/s | max **1.76 m/s** (92129) | **PASS** |
| **T2.3** | listing | below | listed |

## Summary over the 50 seeds

| quantity | median | 90th percentile | max |
|---|---|---|---|
| wind error, instantaneous | 0.51 m/s | 0.88 | 1.76 |
| wind error, against the 10 s mean | 0.70 m/s | 1.38 | 1.84 |
| tilt error | 10.4 mrad | 31.0 | 86.5 |
| tilt M (2 dof) | **2.04** | 6.64 | 16.87 |
| accelerometer bias M, effective (2 dof) | **4.35** | 20.6 | 71.2 |
| accelerometer bias M, turn-on only | 11.9 | 25.8 | 74.6 |
| gyro bias M (3 dof) | 1.53 | 2.48 | 2.70 |

**Share of seeds within 2σ per axis:**

| state | axes | share |
|---|---|---|
| tilt | N / E | 64 % / 74 % |
| accelerometer bias | x / y | 42 % / 40 % |
| gyro bias | x / y / z | 100 % / 94 % / 90 % |

## Per seed

| seed | t_loss [s] | w err inst [m/s] | w err 10 s [m/s] | tilt [mrad] | tilt x / y [σ] | tilt M | b_a x / y [σ] | b_a M | b_a M (turn-on only) | b_g x / y / z [σ] | b_g M |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 92101 | 454.9 | 0.82 | 0.33 | 19.1 | 4.9 / 0.0 | 4.9 | 7.9 / 3.4 | 8.2 | 20.2 | 0.7 / 2.2 / 1.4 | 2.7 |
| 92102 | 248.9 | 0.71 | 0.59 | 6.0 | 1.4 / 0.6 | 1.5 | 0.4 / 0.2 | 0.5 | 8.8 | 0.8 / 0.9 / 2.2 | 2.5 |
| 92103 | 454.9 | 0.40 | 0.70 | 3.6 | 0.6 / 0.1 | 0.6 | 0.2 / 2.9 | 2.9 | 7.6 | 1.5 / 2.0 / 0.5 | 2.5 |
| 92104 | 451.9 | 0.60 | 1.05 | 9.0 | 1.6 / 0.7 | 1.8 | 1.5 / 0.5 | 1.6 | 4.9 | 0.7 / 0.1 / 1.3 | 1.4 |
| 92105 | 159.6 | 0.08 | 0.24 | 4.5 | 0.9 / 0.8 | 1.2 | 0.2 / 0.0 | 0.2 | 18.4 | 0.6 / 1.6 / 0.7 | 1.9 |
| 92106 | 468.9 | 0.20 | 0.15 | 10.8 | 1.3 / 2.3 | 2.6 | 3.3 / 4.9 | 5.8 | 13.2 | 0.6 / 0.4 / 0.6 | 0.9 |
| 92107 | 584.4 | 0.50 | 0.66 | 14.4 | 2.5 / 0.1 | 2.5 | 3.6 / 3.2 | 4.8 | 9.8 | 0.4 / 0.7 / 1.7 | 1.8 |
| 92108 | 569.8 | 0.63 | 0.67 | 7.2 | 1.3 / 1.2 | 1.7 | 3.0 / 2.2 | 3.7 | 13.4 | 1.1 / 0.5 / 0.8 | 1.5 |
| 92109 | 513.0 | 0.66 | 1.38 | 7.6 | 1.1 / 1.0 | 1.5 | 2.0 / 0.2 | 2.1 | 9.0 | 0.4 / 0.6 / 1.8 | 1.9 |
| 92110 | 124.9 | 0.12 | 1.11 | 4.6 | 1.2 / 0.2 | 1.3 | 0.2 / 1.6 | 1.6 | 6.6 | 0.5 / 0.9 / 0.8 | 1.3 |
| 92111 | 313.5 | 0.62 | 0.98 | 21.4 | 3.1 / 1.0 | 3.2 | 3.0 / 2.7 | 3.9 | 1.2 | 1.0 / 0.2 / 0.5 | 1.2 |
| 92112 | 437.3 | 1.03 | 1.82 | 52.6 | 11.5 / 2.4 | 11.7 | 23.2 / 5.8 | 23.5 | 17.0 | 0.1 / 0.6 / 0.2 | 0.7 |
| 92113 | 511.1 | 0.88 | 0.69 | 9.3 | 1.4 / 0.8 | 1.6 | 1.9 / 1.2 | 2.3 | 8.3 | 0.5 / 0.1 / 2.1 | 2.1 |
| 92114 | 410.4 | 0.23 | 0.08 | 18.5 | 4.2 / 1.8 | 4.6 | 7.5 / 4.4 | 8.2 | 11.7 | 0.6 / 1.3 / 0.3 | 1.4 |
| 92115 | 434.0 | 0.37 | 0.18 | 4.9 | 0.6 / 0.7 | 0.9 | 1.8 / 3.0 | 3.4 | 3.0 | 1.4 / 0.2 / 2.2 | 2.6 |
| 92116 | 410.4 | 0.15 | 0.59 | 5.9 | 0.9 / 1.0 | 1.3 | 2.4 / 0.9 | 2.6 | 6.9 | 0.2 / 0.5 / 2.0 | 2.1 |
| 92117 | 339.8 | 1.55 | 1.84 | 43.2 | 8.6 / 5.4 | 10.2 | 20.3 / 13.1 | 24.4 | 26.8 | 0.5 / 0.4 / 0.8 | 1.0 |
| 92118 | 278.1 | 0.33 | 0.32 | 3.5 | 0.4 / 0.6 | 0.7 | 1.6 / 1.6 | 2.3 | 17.3 | 0.0 / 0.4 / 0.5 | 0.7 |
| 92119 | 567.4 | 0.41 | 0.77 | 4.8 | 0.1 / 0.9 | 1.0 | 1.7 / 0.4 | 1.7 | 14.4 | 0.5 / 0.6 / 0.8 | 1.1 |
| 92120 | 234.7 | 0.17 | 0.52 | 5.2 | 0.9 / 1.1 | 1.4 | 2.2 / 0.4 | 2.2 | 3.7 | 1.4 / 1.5 / 0.1 | 2.0 |
| 92121 | 569.3 | 0.51 | 0.94 | 26.9 | 6.3 / 2.4 | 6.7 | 8.3 / 6.0 | 9.4 | 1.8 | 0.0 / 2.3 / 0.7 | 2.4 |
| 92122 | 422.6 | 0.19 | 0.34 | 11.9 | 1.1 / 2.2 | 2.5 | 1.7 / 4.0 | 4.3 | 13.1 | 1.5 / 0.7 / 1.4 | 2.1 |
| 92123 | 470.0 | 0.15 | 0.22 | 15.8 | 3.2 / 0.0 | 3.2 | 7.4 / 3.0 | 7.9 | 22.8 | 0.6 / 0.4 / 0.0 | 0.7 |
| 92124 | 416.1 | 1.36 | 0.93 | 13.9 | 1.7 / 2.7 | 3.2 | 1.2 / 11.1 | 11.4 | 21.5 | 0.9 / 1.4 / 0.6 | 1.8 |
| 92125 | 351.0 | 0.64 | 0.41 | 27.9 | 1.3 / 5.0 | 5.2 | 11.3 / 18.0 | 21.4 | 28.5 | 0.4 / 1.3 / 1.2 | 1.8 |
| 92126 | 536.7 | 0.45 | 0.79 | 10.4 | 0.3 / 1.9 | 1.9 | 0.6 / 4.4 | 4.4 | 12.2 | 1.0 / 0.3 / 0.6 | 1.2 |
| 92127 | 450.6 | 0.52 | 0.66 | 2.9 | 0.6 / 0.3 | 0.6 | 1.2 / 0.8 | 1.4 | 2.6 | 0.8 / 1.7 / 0.2 | 1.9 |
| 92128 | 451.2 | 0.86 | 1.01 | 5.3 | 1.1 / 0.2 | 1.1 | 3.8 / 0.2 | 3.8 | 13.8 | 0.9 / 1.2 / 1.1 | 1.9 |
| 92129 | 492.1 | 1.76 | 1.67 | 35.5 | 6.7 / 4.7 | 8.2 | 14.9 / 13.7 | 20.6 | 8.3 | 0.6 / 0.0 / 0.2 | 0.7 |
| 92130 | 293.1 | 0.42 | 1.45 | 31.0 | 1.2 / 4.5 | 4.7 | 3.0 / 14.1 | 14.4 | 4.5 | 0.7 / 0.4 / 0.7 | 1.1 |
| 92131 | 422.6 | 0.53 | 0.70 | 12.7 | 1.8 / 1.2 | 2.2 | 3.0 / 3.3 | 4.4 | 10.9 | 1.8 / 0.9 / 0.7 | 2.1 |
| 92132 | 183.0 | 0.68 | 0.84 | 6.2 | 0.0 / 1.4 | 1.4 | 1.4 / 1.3 | 1.9 | 10.0 | 1.3 / 0.2 / 0.2 | 1.3 |
| 92133 | 486.8 | 0.88 | 1.19 | 22.0 | 4.7 / 3.1 | 5.5 | 11.1 / 8.7 | 12.7 | 2.3 | 0.1 / 1.0 / 1.5 | 1.8 |
| 92134 | 582.3 | 0.57 | 0.50 | 8.4 | 1.3 / 0.6 | 1.5 | 1.0 / 5.1 | 5.4 | 5.5 | 0.1 / 0.2 / 1.1 | 1.2 |
| 92135 | 371.8 | 0.38 | 0.36 | 8.1 | 1.8 / 0.0 | 1.8 | 0.6 / 0.4 | 0.8 | 9.8 | 0.3 / 1.0 / 0.5 | 1.1 |
| 92136 | 230.1 | 0.23 | 0.32 | 12.1 | 2.5 / 1.4 | 2.9 | 5.2 / 2.7 | 5.8 | 13.0 | 0.0 / 0.8 / 1.3 | 1.5 |
| 92137 | 334.6 | 0.57 | 0.51 | 16.1 | 0.9 / 3.7 | 3.9 | 3.8 / 8.8 | 9.6 | 4.4 | 0.5 / 1.1 / 0.4 | 1.3 |
| 92138 | 208.8 | 0.40 | 0.46 | 18.0 | 2.2 / 1.6 | 2.7 | 4.3 / 4.3 | 5.7 | 10.4 | 0.8 / 0.3 / 0.0 | 0.8 |
| 92139 | 537.6 | 0.69 | 1.22 | 11.1 | 2.5 / 1.0 | 2.6 | 4.6 / 6.0 | 6.9 | 17.0 | 1.1 / 1.9 / 0.2 | 2.2 |
| 92140 | 139.5 | 0.16 | 0.16 | 6.2 | 1.1 / 1.1 | 1.6 | 0.1 / 0.1 | 0.1 | 25.8 | 0.1 / 0.5 / 0.5 | 0.7 |
| 92141 | 230.3 | 0.71 | 0.90 | 12.0 | 2.4 / 0.8 | 2.5 | 1.3 / 1.1 | 1.8 | 15.9 | 0.7 / 1.6 / 2.0 | 2.7 |
| 92142 | 404.1 | 0.25 | 0.33 | 1.9 | 0.3 / 0.3 | 0.4 | 0.7 / 0.0 | 0.7 | 12.7 | 1.4 / 0.2 / 0.7 | 1.5 |
| 92143 | 177.1 | 0.36 | 0.56 | 3.2 | 0.5 / 0.6 | 0.8 | 0.0 / 0.4 | 0.4 | 10.3 | 0.2 / 0.9 / 1.8 | 2.0 |
| 92144 | 205.8 | 0.47 | 0.82 | 86.5 | 16.7 / 2.2 | 16.9 | 70.7 / 6.3 | 71.2 | 74.6 | 1.1 / 0.2 / 1.1 | 1.6 |
| 92145 | 358.4 | 0.75 | 1.05 | 14.7 | 3.6 / 1.0 | 3.8 | 5.9 / 4.4 | 7.0 | 28.4 | 1.6 / 1.3 / 1.4 | 2.5 |
| 92146 | 279.9 | 1.22 | 1.67 | 36.6 | 3.4 / 5.7 | 6.6 | 12.7 / 17.2 | 21.6 | 27.2 | 0.4 / 1.9 / 0.5 | 2.0 |
| 92147 | 357.1 | 0.33 | 0.99 | 4.3 | 0.5 / 0.6 | 0.8 | 1.5 / 0.8 | 1.7 | 15.4 | 0.5 / 1.0 / 0.3 | 1.1 |
| 92148 | 246.0 | 0.68 | 0.54 | 9.2 | 1.8 / 0.2 | 1.8 | 2.4 / 0.6 | 2.4 | 16.5 | 0.4 / 0.1 / 0.1 | 0.4 |
| 92149 | 346.3 | 0.83 | 0.97 | 10.5 | 2.5 / 0.9 | 2.6 | 5.2 / 2.1 | 5.6 | 16.9 | 0.6 / 0.8 / 0.2 | 1.0 |
| 92150 | 454.0 | 0.41 | 1.26 | 3.6 | 0.6 / 0.5 | 0.8 | 2.8 / 5.1 | 5.8 | 9.3 | 0.7 / 0.1 / 0.3 | 0.8 |

## T2.3: headwind seeds and the 5 worst by tilt M

Wind statistics are those of the measured speed over the GNSS phase [0, t_loss]. Max gust
= max − mean.

| seed | group | day | w err inst | tilt | tilt M | wind mean | std | TI | max gust |
|---|---|---|---|---|---|---|---|---|---|
| 92121 | headwind, also 5th worst tilt | 2018-12-20 | 0.51 m/s | 26.9 mrad | 6.67 | 2.77 m/s | 0.85 | 0.31 | 4.09 |
| 92148 | headwind | 2018-11-15 | 0.68 | 9.2 | 1.82 | 2.73 | 0.42 | 0.15 | 1.37 |
| 92149 | headwind | 2018-12-20 | 0.83 | 10.5 | 2.61 | 1.24 | 0.58 | 0.47 | 1.35 |
| 92144 | worst tilt 1 | 2018-11-25 | 0.47 | 86.5 | **16.87** | **4.19** | 0.89 | 0.21 | 2.91 |
| 92112 | worst tilt 2 | 2018-12-20 | 1.03 | 52.6 | 11.74 | 2.79 | **1.09** | 0.39 | 3.55 |
| 92117 | worst tilt 3 | 2018-12-20 | 1.55 | 43.2 | 10.19 | 2.91 | 1.05 | 0.36 | 3.83 |
| 92129 | worst tilt 4 | 2018-12-20 | 1.76 | 35.5 | 8.16 | 3.11 | 1.03 | 0.33 | 3.81 |
| *median of all 50* | | | *0.51* | *10.4* | *2.04* | *2.53* | *0.62* | *0.30* | *1.98* |

## Findings

1. **Wind.**
   - E0-std meets the v1-style wind check at t_loss, at the threshold: 45 of 50 seeds.
   - The three named headwind seeds pass, at 0.51, 0.68 and 0.83 m/s. In v1, 92148 failed
     at 1.08 m/s.
   - Against the 10 s mean the error is larger (median 0.70 m/s). E0's wind estimate
     follows the instantaneous wind through the gust state.
2. **Tilt is overconfident, as in stage 1c.**
   - The median Mahalanobis error is 2.04 for 2 dof, against an expected median of 1.18.
   - Only 64 / 74 % of the axes are within 2σ.
3. **The accelerometer bias carries the same inconsistency.**
   - The effective M has a median of 4.35, and 40 % of the axes are within 2σ.
   - Tilt and b_a are coupled (g δθ = −R δb_a), so the overconfident tilt shows up here
     too.
   - The turn-on-only comparison (median 11.9) confirms that b_a absorbs the f_z
     cross-axis term.
4. **The gyro bias is consistent:** M at most 2.70 for 3 dof; 90–100 % of the axes are
   within 2σ.
5. **The worst tilt seeds are windy ones.**
   - Four of the five worst are from 2018-12-20, with a speed std of 0.85–1.09 against the
     median of 0.62, and max gusts of 3.5–4.1 against 1.98.
   - The worst, 92144, is the windiest segment of all, with a mean of 4.19 m/s.
   - The largest wind errors (92129 1.76 m/s, 92117 1.55 m/s) are among them.

**Stopped after stage 2.**
