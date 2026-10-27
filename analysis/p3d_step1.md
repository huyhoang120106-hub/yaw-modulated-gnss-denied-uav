# Phase 3D, Step 1: 6-DoF truth, Dryden 3-axis, sensors, random GNSS loss

The criterion is `analysis/decision_criterion_p3d_step1.md`, committed before any result
(65e30b2). It has three amendments, each made before the result it governs:
1. Dryden PSD sampling (d62aa26).
2. The user's rule of no unsourced single value (104428c).
3. SK8 from the manufacturer bench data, NEO-M8 GNSS (7de7ab8).

**Platform: SK8 airframe with Pixhawk 4 sensor suite.** CB flew the SK8 with a Cube
Orange and a Here2 GPS (CB Table II). The sensors here are the Pixhawk 4 suite:
ICM-20689, IST8310, MS5611, and an M8N-class GNSS. Iris is kept as a second airframe.

**Result after amendment 3: `check_p3d_step1` PASS** (C1, C2, C3), in GNU Octave 8.4.
- C1 covers SK8-X, SK8-+ and Iris.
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
| SK8 mass | 7.910 kg | SOURCE | CB Table II |
| SK8 body drag | D2 = diag(0.36, 0.28, 0.35), d0 = D1 = 0 | SOURCE | CB Sec. IV-B quadratic fit; user decision 2026-10-13 |
| SK8 rotor: thrust, yaw torque, current, RPM vs throttle | T-Motor table rows (40–100 %), piecewise linear | SOURCE | [TM] MN505-S KV320, P20*6 (closest 20-inch prop; no MF2009 row), 24 V |
| SK8 layout | {X with 1.0414 m diagonal, + with 1.0414 m opposite motors}; runs X | RANGE | user (CB do not state it) |
| SK8 motor time constant | τ_up {0.0125, 0.05, 0.1} s; τ_down = 2 τ_up | RANGE | user (not published); lower end and ratio from PX4 Iris |
| SK8 thrust-model error | {0, 5, 10} % | RANGE | user (CB report no fit residual) |
| SK8 J | frame-geometry estimate × {0.7, 1, 1.3} | RANGE | user 2026-10-13 |
| CB eq. (30) | a = [78.2270 1.0525 0.6386 0.8445 1.1095] | cited only | the paper's hover fit; normalization not published, not used |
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
| motor interference | k_mc · c, c = mean_i I_i / I(100 %) for SK8 ([TM] current), Σ Ω²/(4 Ω_max²) for Iris; \|k_mc\| = 30 % (main) or 60 % (stress) of \|B\| at full current; direction random | STATE | user; ArduPilot CompassMot (< 30 % acceptable, 31–60 % grey zone; `compassmot.cpp` % of the expected field at full throttle / current) |
| barometer noise | 0.012 mbar per sample, 20 Hz | SOURCE | MS5611-01BA03 datasheet 06/2017, resolution at OSR 4096; PLAN rate |
| barometer bias | ±1.5 mbar | STATE | MS5611 accuracy at 25 °C, 750 mbar |
| barometer pressure-to-height | ρ = 1.225 kg/m³ | SOURCE | ISA |
| GNSS horizontal accuracy | CEP {2.0 (SBAS), 2.5} m; runs 2.5 m, per-axis σ = CEP / 1.1774 = 2.12 m | RANGE | [UBX] NEO-M8 Table 1 (CEP 50 %, 24 h static) |
| GNSS white share of σ | {0, 0.3, 0.5}; runs 0.3 (σ_GM 2.03 m, σ_white 0.64 m) | RANGE | [UBX] does not split the error |
| GNSS rate | 5 Hz | SOURCE | [UBX] NEO-M8N maximum (GPS & GLONASS); CB Table II |
| GNSS τ | {12, 60, 300} s | RANGE | PLAN, PX4 SITL 60 s |
| GNSS vertical factor | {1, 1.5, 2} | RANGE | [UBX] gives no vertical accuracy |
| t_loss | uniform [120, 600] s | SOURCE | user |
| outage | {30, 120, 300} s | RANGE | PLAN sweep |
| mean wind speed | {6.13, 7.00, 8.49} m/s | RANGE | CB Table III |
| mean wind direction | {0, 30, 90}° | RANGE | — |
| σ_u | {0.5, 1.5, 3} m/s | RANGE | PLAN |
| altitude | {10, 20, 50} m | RANGE | PLAN |
| V_min | {1, 2, 4} m/s | RANGE | — |
| Dryden σ_v, σ_w, L_u, L_v, L_w | from σ_u and altitude | SOURCE | MIL-F-8785C low altitude |

**Remaining single-value assumptions in `config/p3_params.m`: none** (class checker passes).

**Caveats that are sourced but not exact:**
- **Propeller.** The SK8 rotor uses the P20*6 rows, not the MF2009 (20.4 in × 7.3 in).
  T-Motor publishes no MN505-S + MF2009 table.
- **Battery.** The bench table is at 24 V. The SK8 battery voltage is not given in CB.
- **SK8 J.** Its nominal is the `params_default` frame-geometry estimate, whose inputs
  (motor, arm and body masses) are ASSUMPTION there. It is used only through the user's
  RANGE × {0.7, 1, 1.3}.

**Model scope** — modelling decisions in the criterion, not parameters:
- no rotational aerodynamic damping;
- no ground effect;
- no rotational gust;
- Dryden components in the mean-wind frame;
- SK8 rotors outside the bench table (throttle < 40 %): steady speed linear from 0;
  thrust, torque and current ∝ Ω² from the 40 % row;
- no battery-voltage sag;
- the rotor height does not enter (thrust along body z, no rotor drag moment);
- IMU samples are means over 5 ms.

## SK8 rotor model (T-Motor bench table)

**CB eq. (30)** is cited only, as the paper's hover fit (user, 2026-10-27):
- its normalization constants are not published;
- a1 − a3 ≈ m g.

**Model.** The rotor model comes from [TM], the MN505-S KV320 test table with the P20*6
propeller at 24 V. P20*6 is the closest 20-inch propeller to the CB MF2009.
- The throttle u_i sets the steady rotor speed through the RPM column.
- The rotor speed follows it with τ_up / τ_down.
- Thrust, torque and current are the table columns, piecewise linear in Ω.

**Derived from the table:**

| quantity | value |
|---|---|
| hover thrust per rotor (m g / 4) | 19.40 N (1978 g) |
| hover throttle and speed | 56.0 %, 3708 rpm (388 rad/s) |
| hover current, interference fraction c | 9.32 A, c = 9.32 / 38.5 = 0.242 |
| yaw-torque / thrust | 0.0181 m at hover; 0.0151–0.0209 m over 40–100 % |
| T / Ω² (equivalent k_T) | 1.22–1.30 × 10⁻⁴ N s² (not used; the table is) |
| thrust / weight at 100 % | 2.72 |

**Layout.** The layout is a RANGE:
- **X:** 1.0414 m diagonal; PX4 quad X rotor order and spins.
- **+:** 1.0414 m between opposite motors; PX4 quad +.

Both have a 0.5207 m arm, so the J estimate is the same for both.

**Motor time constant:** RANGE τ_up {0.0125, 0.05, 0.1} s, with τ_down = 2 τ_up.
**Thrust-model error:** RANGE {0, 5, 10} % (no fit residual in CB).

## Checks (after amendment 3)

### C1, hover trim

| check | SK8-X | SK8-+ | Iris |
|---|---|---|---|
| trim residual | 1.8e-14 | 1.9e-14 | 1.8e-15 |
| rotor speeds | 388 × 4 rad/s (max 657) | 388 × 4 rad/s (max 657) | 807 × 4 rad/s (max 1100) |
| trim throttle | 56.05 % | 56.05 % | — |
| 10 s open-loop hold | \|Δp\| 7e-11 m, Δatt 0 | \|Δp\| 8e-11 m, Δatt 0 | \|Δp\| 9e-14 m, Δatt 0 |
| trim in a 7 m/s wind | residual 1.6e-14, tilt 12.2°, throttle 56.93 % | residual 2.1e-14, tilt 12.2°, throttle 56.93 % | residual 1.6e-14, tilt 14.6° |

The SK8 throttles lie inside the bench table (40–100 %).

**Result: PASS.**

### C2, Dryden PSD

The test points are V = 2 and 7 m/s, with the u, v and w axes.
- **Band ratios:** estimated/theoretical PSD in 8 bands, 0.983–1.03.
- **Variance ratios:** 0.998–1.004.

**Result: PASS** (±10 %).

### C3, sensor statistics

SK8-X at the trim (interference fraction c = 0.242 from the [TM] current); 20 seeds of 600 s.
- **White-noise std / model:** gyro 1.000, accelerometer 1.000, barometer 1.004
  (±5 %).
- **Magnetometer:**
  - every sample is on the 0.3 µT grid;
  - each is within half an LSB of the unquantized model;
  - the motor interference is linear, with k_mc recovered to 1 %.
- **Drawn values** — hard iron, soft iron, \|k_mc\| = 0.30 \|B\| and barometer bias —
  are within their priors in every seed.
- **G1 gyro Gauss–Markov bias:** std / σ = 0.979; τ = 83 s against the model's 100 s.
- **GNSS horizontal** (σ_GM 2.03 m, σ_white 0.64 m): Gauss–Markov std ratio 0.979;
  white std ratio 1.020.
- **No fix** at or after t_loss.
- **t_loss:** KS distance 0.067 (critical 0.096).

**Result: PASS.**

## Change after amendment 3: Dryden filters in the spatial form

**Problem.** `wind/dryden3_disc.m` discretized the shaping filters in time, with
T = L/V. The caller recomputes the discretization when V changes by more than
`p3.wind.V_rel_step` = 1 %. The v and w filters have two states, and their output
C = [1/T², √3/T] depends on V. Keeping the old state with the new (Φ, L, C) makes the
gust jump. In closed loop this feeds back and runs away:
- a bigger gust gives a bigger airspeed;
- a bigger airspeed gives a bigger V;
- a bigger V gives a bigger gust.

The same fault was found in the 2D WP-N truth and fixed there in 64d88c9
(`wind/wpn_dryden2.m`, branch `claude/modest-euler-f9qmgh`). After the merge of that
branch, `wpn_dryden2` returns the u and v blocks (states 1–3) of `dryden3_disc`, so the
filter code exists once. Its output is bitwise identical to the 64d88c9 version (checked
for V = 1–15 m/s, steps 1–10 ms, σ_u = eps, 0.5, 1.5, L = 30, 116, 300 m).
`tests/test_wpn.m` no longer compares it with the time-domain form; the test below does
that for all three axes.

**Fix.** The filters are written in the spatial variable s, the distance flown through
the gust field:
- u: 1/(1 + L_u d/ds);
- v, w: (1 + √3 L d/ds)/(1 + L d/ds)², with L_v and L_w = altitude.

Each step is the distance V dt (Van Loan, as before). As a result:
- C and the new stationary covariance `D.P0` do not depend on V. A state kept across a
  change of V gives the same gust.
- At constant V the output process is the same as before. The two state bases differ
  by a positive diagonal scaling, so the Cholesky factor scales the same way.
- The interface (`D.Phi`, `D.L`, `D.C`, `D.V`) is unchanged.
- When the step covariance is numerically singular, `D.L` falls back to an
  eigendecomposition root (from 64d88c9's `wpn_dryden2`). It did not trigger at
  `p.sim.dt_truth` = 1 ms for altitudes 10, 20, 50 m and V = 1–15 m/s.
- `experiments/p3d/p3_dryden_samples.m` starts from `D.P0` instead of iterating the
  covariance recursion.

**Size of the old jump.** V changed from 7 to 7.07 m/s (one 1 % recompute) with the
state kept. At σ_v = 1.5 and σ_w = 0.78 m/s, the rms gust jump was 0.020 m/s (v) and
0.010 m/s (w). The new form gives no jump.

**Test** (`tests/test_p3d_step1.m`, section "Dryden: spatial state"). It runs at
V = 2 and 7 m/s with dt = 0.01 s and checks:
- `D.C` and `D.P0` are identical at both speeds;
- `D.P0` is stationary under (Φ, L), with gust variance σ² on each axis;
- the 3 × 3 lagged output covariances C Φ^lag P0 Cᵀ, for lag 0–10⁴ steps, match the
  previous time-domain discretization (rebuilt inside the test) within 10⁻⁶ σ_max².
  The measured gap is ≤ 1.1 × 10⁻¹¹ relative, at dt = 1 ms, 10 ms and 50 ms.

Against the old file, the test fails on `D.C` (and on the missing `D.P0`). Driven by
the same noise, old and new gust paths agree to 10⁻¹⁴ m/s.

**Re-run of `check_p3d_step1`** (thresholds unchanged; GNU Octave 8.4): **PASS** (C1, C2, C3).
C2 (±10 %):
- Band ratios 0.983–1.03 and variance ratios 0.998–1.004, at V = 2 and 7 m/s on u, v
  and w.
- Every printed value is the same as before the change: same seeds, same gust paths
  to round-off.

## Reproduce

```
addpath('checks'); check_p3d_step1                     % PASS / FAIL, results/p3d_step1.mat
addpath('checks'); add_project_paths; results = runtests('tests/test_p3d_step1.m')
```
