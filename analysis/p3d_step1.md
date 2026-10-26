# Phase 3D, Step 1: 6-DoF truth, Dryden 3-axis, sensors, random GNSS loss

The criterion is `analysis/decision_criterion_p3d_step1.md`, committed before any result
(65e30b2). It has two amendments, both made before the result they govern:
1. Dryden PSD sampling (d62aa26).
2. The user's rule of no unsourced single value (104428c).

**Result after amendment 2: `check_p3d_step1` PASS** (C1, C2, C3), in GNU Octave 8.4.
- **Iris** is simulated.
- **SK8 is blocked** on information from Chen & Bai eq. (30); see "Blocked" below.
- The MATLAB run and the tag are the user's.

## Rule (CLAUDE.md, user 2026-10-26)

**No unsourced single-value assumption.** Every parameter is one of:
- **sourced**;
- **estimated** as a filter state with a broad prior;
- **a reported sensitivity range**.

In `config/p3_params.m` every value carries one class tag, checked by
`checks/p3_param_classes.m` (and in `tests/test_p3d_step1.m`). ASSUMPTION and NO_SOURCE
no longer appear in the file.

| tag | meaning |
|---|---|
| `SOURCE:` | sourced, or computed from sourced values |
| `STATE:` | estimated by the filter (Step 2); the truth is drawn per run from the sourced prior |
| `RANGE:` | reported sensitivity range; runs use the middle value |
| `NUMERIC:`, `CHECK:` | numerical settings; thresholds of the criterion |

## Parameters by class

| group | value | class | source |
|---|---|---|---|
| Iris mass, inertia, rotor poses and directions | as in `iris.sdf.jinja` | SOURCE | PX4 `iris.sdf.jinja` |
| Iris k_T, k_Q / k_T, τ_up / τ_down, Ω_max | 5.84e-6, 0.06 m, 0.0125 / 0.025 s, 1100 rad/s | SOURCE | PX4 `iris.sdf.jinja` |
| Iris rotor drag | D1 = 4 Ω_h c_d diag(1, 1, 0) | SOURCE | PX4 `iris.sdf.jinja` (c_d), PX4 motor model |
| Iris motor-speed sensor | dropped | — | no sourced ESC-telemetry resolution |
| IMU (ICM-20689, G1) | noise, bias, scale factor, cross-axis; Gauss–Markov gyro bias | SOURCE | ICM DS-000114 Tables 1–2; Rudyk et al. (G1) |
| accelerometer temperature change dT | {0, 2, 5} °C, linear over the flight | RANGE | user sweep |
| magnetometer resolution, rate, full scale | 0.3 µT/LSB (quantization only: no noise density given), 200 Hz, ±1600 / ±2500 µT | SOURCE | IST8310 datasheet v1.5, Sec. 4.4 (Pixhawk 4) |
| Earth field | \|B\| {25, 50, 65} µT; inclination {0, 30, 60}° | RANGE | NOAA WMM: 25,000–65,000 nT |
| hard iron | truth uniform ±60 µT; filter prior ±180 µT | STATE | ArduPilot: offsets > 600 mGauss indicate interference; `COMPASS_OFFS_MAX` default 1800 mGauss |
| soft iron | truth S symmetric, entries ±{0, 0.05, 0.2} | RANGE | — |
| soft iron, filter prior | diagonal (0.2, 5), \|off-diagonal\| < 1 | STATE | ArduPilot `CompassCalibrator` acceptance |
| motor interference | k_mc · Σ Ω²/(4 Ω_max²); \|k_mc\| = 30 % (main) or 60 % (stress) of \|B\| at full current; direction random | STATE | user; ArduPilot CompassMot (< 30 % acceptable, 31–60 % grey zone; `compassmot.cpp` % of the expected field at full throttle / current) |
| barometer noise | 0.012 mbar per sample, 20 Hz | SOURCE | MS5611-01BA03 datasheet 06/2017, resolution at OSR 4096; PLAN rate |
| barometer bias | ±1.5 mbar | STATE | MS5611 accuracy at 25 °C, 750 mbar |
| barometer pressure-to-height | ρ = 1.225 kg/m³ | SOURCE | ISA |
| GNSS Gauss–Markov σ_h | {0.75, 1.5, 3} m | RANGE | PLAN nominal 1.5 |
| GNSS τ | {12, 60, 300} s | RANGE | PLAN, PX4 SITL 60 s |
| GNSS white noise | {0, 0.5, 1} m | RANGE | — |
| GNSS vertical factor | {1, 1.5, 2} | RANGE | — |
| GNSS rate | 5 Hz | SOURCE | CB Table II, PX4 SITL |
| t_loss | uniform [120, 600] s | SOURCE | user |
| outage | {30, 120, 300} s | RANGE | PLAN sweep |
| mean wind speed | {6.13, 7.00, 8.49} m/s | RANGE | CB Table III |
| mean wind direction | {0, 30, 90}° | RANGE | — |
| σ_u | {0.5, 1.5, 3} m/s | RANGE | PLAN |
| altitude | {10, 20, 50} m | RANGE | PLAN |
| V_min | {1, 2, 4} m/s | RANGE | — |
| Dryden σ_v, σ_w, L_u, L_v, L_w | from σ_u and altitude | SOURCE | MIL-F-8785C low altitude |
| SK8 mass, motor-to-motor distance, body drag D2, thrust polynomial (eq. 30) | as in CB | SOURCE | CB |
| SK8 thrust-model error | {0, 5, 10} % | RANGE | user |
| SK8 J | × {0.7, 1, 1.3} | RANGE | user |

**Remaining single-value assumptions in `config/p3_params.m`: none** (class checker passes).

**Model scope** — modelling decisions in the criterion, not parameters:
- no rotational aerodynamic damping;
- no ground effect;
- no rotational gust;
- Dryden components in the mean-wind frame;
- IMU samples are means over 5 ms.

## Blocked: SK8 (CB eq. 30)

The rotor-speed model and the motor-speed sensor are removed. The thrust is CB eq. (30):

f_c = a1 − a2 Σ p_i − a3 V + a4 Σ p_i² + a5 Σ p_i V,

where p_i is the normalized PWM and V the normalized battery voltage. To use it, the
following are needed from the paper:
1. **How p_i and V are normalized**, and the battery voltage range in the flights.
   With V = 1, eq. (30) never reaches m g (minimum 77.59 N > 77.57 N), so V cannot
   be normalized to 1 at full charge.
2. **Whether CB report the fit residual** (RMS or R²). It would be the thrust-model
   noise; otherwise the error stays the range {0, 5, 10} %.
3. **Whether the SK8 is in X or + configuration.** Is the motor-to-motor 1.0414 m
   the diagonal?
4. **A yaw-torque model and the motor response time**, if CB give any. Otherwise both
   become ranges.

Until then SK8 is not simulated, and C1 runs on Iris only.

## Checks (after amendment 2)

### C1, hover trim (Iris)

| check | result |
|---|---|
| trim residual | 1.3e-14 |
| rotor speeds | 807 × 4 rad/s (max 1100) |
| 10 s open-loop hold | \|Δp\| 3e-11 m, Δatt 0 |
| trim in a 7 m/s wind | residual 1.7e-14, tilt 14.6° |

**Result: PASS.**

### C2, Dryden PSD

The test points are V = 2 and 7 m/s, with the u, v and w axes.
- **Band ratios:** estimated/theoretical PSD in 8 bands, 0.983–1.03.
- **Variance ratios:** 0.998–1.004.

**Result: PASS** (±10 %).

### C3, sensor statistics

Iris at the trim; 20 seeds of 600 s.
- **White-noise std / model:** gyro 1.000, accelerometer 1.000, barometer 1.004
  (±5 %).
- **Magnetometer:**
  - every sample is on the 0.3 µT grid;
  - each is within half an LSB of the unquantized model;
  - the motor interference is linear, with k_mc recovered to 1 %.
- **Drawn values** — hard iron, soft iron, \|k_mc\| = 0.30 \|B\| and barometer bias —
  are within their priors in every seed.
- **G1 gyro Gauss–Markov bias:** std / σ = 0.979; τ = 83 s against the model's 100 s.
- **GNSS horizontal:** Gauss–Markov std ratio 0.981; white std ratio 1.018.
- **No fix** at or after t_loss.
- **t_loss:** KS distance 0.067 (critical 0.096).

**Result: PASS.**

## Reproduce

```
addpath('checks'); check_p3d_step1                     % PASS / FAIL, results/p3d_step1.mat
addpath('checks'); add_project_paths; results = runtests('tests/test_p3d_step1.m')
```
