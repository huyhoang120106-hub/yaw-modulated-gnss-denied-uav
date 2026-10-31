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
