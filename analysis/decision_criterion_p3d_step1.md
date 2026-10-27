# Phase 3D, Step 1 decision criterion: 6-DoF truth (fixed before any result)

Fixed on 2026-10-26, before any Step 1 number was computed.

- **Builds on** PLAN.md (system model, P3) and `analysis/lessons_2d.md`.
- **Not changed:** the 2D results, `params_default.m` (the 3D values go in a new
  `config/p3_params.m`), and the earlier criteria.
- **Results:** `analysis/p3d_step1.md`.

## Request (user, verbatim)

> Start Phase 3D (one session = one step, commit after each). Criterion file first per step.
> Step 1 - 6-DoF truth: SK8 (+ Iris), Dryden 3-axis, ICM-20689 IMU (G1), 3-axis magnetometer
>   with hard/soft-iron + motor-current disturbance, baro, motor speeds, GNSS with RANDOM
>   loss time. Checks: hover trim, Dryden PSD, sensor statistics.

**Order versus PLAN.md P3.** The user's steps reorder P3 and P4: the SE(3) controller
and the trajectories move to Step 3. PLAN's P3 gate is used here only for the parts
that belong to Step 1: hover trim and the Dryden PSD within ±10 %. The tracking-error
gate (0.3 m RMS) is checked in Step 3.

## Truth model (what is built)

**Rigid body, PLAN.md equations, NED, Hamilton quaternion [w x y z] body → NED:**
- Equations:
  - p' = v
  - v' = g e3 + R(−T e3 + f_d(v_r))/m, with v_r = Rᵀ(v − w)
  - f_d = −(d0 + D1 v_r + D2 |v_r| v_r)
  - q' = ½ q ⊗ [0; ω]
  - J ω' = τ − ω × J ω
- **Rotors:** T_i = k_T Ω_i² along −body z, at positions r_i (body FRD). The yaw
  reaction is s_i k_Q Ω_i², with s_i = +1 for a rotor turning counter-clockwise seen
  from above.
- **Motor dynamics:** first order toward Ω_cmd, with time constants τ_up and τ_down.
- **Integration:** RK4 at `p.sim.dt_truth` = 1 ms. Ω_cmd is held over a 5 ms
  filter step; the wind is held over a 1 ms step.
- No rotational aerodynamic damping and no ground effect (ASSUMPTION).

**Platforms** (`config/p3_params.m`; every value tagged SOURCE / ASSUMPTION /
NO_SOURCE):
- **SK8, main** (Chen & Bai, Table II and Sec. IV-B):
  - m = 7.91 kg; X frame with motor-to-motor 1.0414 m; body drag
    D2 = diag(0.36, 0.28, 0.35); J from frame geometry (as in `params_default`).
  - CB give no rotor-speed model, so the rotor constants are not sourced. They are
    NO_SOURCE and flagged:
    - k_T from an assumed hover rotor speed;
    - k_Q/k_T, the motor time constant and Ω_max are assumed.
- **Iris, second platform** (PX4 SITL `models/iris/iris.sdf.jinja`, read
  2026-10-26):
  - mass 1.5 + 0.015 + 4 × 0.005 + 0.015 kg; J = diag(0.029125, 0.029125, 0.055225);
  - rotor poses (±0.13, ±0.22 / ±0.20) m;
  - motorConstant 5.84e-6, momentConstant 0.06, timeConstantUp / Down
    0.0125 / 0.025 s, maxRotVelocity 1100 rad/s;
  - turning directions from the file;
  - linear rotor drag D1 = 4 Ω_hover c_d diag(1, 1, 0), as in WP1b-sourced.

**Wind:**
- **Mean wind:** `p.wind.mean_speed` toward `p.wind.mean_dir`; horizontal, constant.
- **Gust:** Dryden MIL-F-8785C, low altitude, 3 axes. The components are along the
  mean-wind direction (u), horizontal across it (v) and vertical (w), rotated into
  NED.
- **Gust spectra** (one-sided, per rad/s, with T = L/V):
  - Φ_u(ω) = σ_u² (2 L_u / πV) / (1 + (T_u ω)²)
  - Φ_v,w(ω) = σ² (L / πV) (1 + 3 (T ω)²) / (1 + (T ω)²)²
- **Parameters:**
  - L_u = L_v = h / (0.177 + 0.000823 h)^1.2 = `p.wind.L_u`, and L_w = h
    (h = `p.wind.altitude` = 20 m);
  - σ_v = σ_u;
  - σ_w = σ_u (0.177 + 0.000823 h)^0.4 (MIL-F-8785C ratio).
- **Convection speed:** V = max(|v_r|, V_min).
- **Simulation:** the shaping filters' state-space form, discretized exactly
  (matrix exponential and Van Loan) for the current V and step. The input intensity
  is set so that the stationary variance of each output equals σ² (Lyapunov
  equation).
- No rotational gust (ASSUMPTION).

**Sensors** (G1 IMU as WP-R; magnetometer as PLAN m = Rᵀ B + δ_m + n):
- **IMU at 200 Hz** (ICM-20689, G1):
  - gyro (I + S_g) ω̄ + b_g0 + b_GM + n_g;
  - accelerometer (I + S_a) f̄ + b_a0 + c_a ΔT + n_a;
  - ω̄ and f̄ are the means over the 5 ms interval (ASSUMPTION, integrating sensor);
    f = (−T e3 + f_d)/m is the specific force.
  - The turn-on biases, scale factors and cross-axis terms are uniform within the
    ICM bounds (`IMU_DRAW_ERRORS`).
  - **Gyro bias:** Gauss–Markov per Rudyk (σ, τ of WP-R G1). There is no gyro
    thermal term, as in G1.
  - **Accelerometer thermal drift:** coefficient × ΔT(t), with ΔT(t) = `p.imu.temp.dT`
    · min(t / t_warm, 1) and t_warm = 600 s.
    - This is a warm-up over the flight (ASSUMPTION), no longer tied to t_loss
      because t_loss is random.
- **Magnetometer at 200 Hz,** unit field (inclination 30°):
  m = (I + S_si) R_nbᵀ B_n + b_hi + k_mc Σ Ω_i² / Σ Ω_hover,i² + n_m.
  - **Soft-iron residual S_si:** symmetric, entries uniform ±0.02.
  - **Hard-iron residual b_hi:** components uniform ±0.02 (|B| = 1).
  - **Motor-current field k_mc:** magnitude uniform in [0, 0.03], direction uniform
    on the sphere. The motor current is taken ∝ Σ Ω² (∝ rotor torque).
  - All three are residuals after calibration, drawn per run (NO_SOURCE: sweep
    variables).
  - **Noise:** n_m per axis σ_m = 0.5° · cos 30° (as WP-S Part B).
- **Barometer at 20 Hz:** −p_z + n_h, with σ 0.3 m (PLAN). Bias drift 0 nominal
  (NO_SOURCE).
- **Motor speeds at 200 Hz:** Ω_i + n_Ω, with σ_Ω = 0.5 % of the hover speed
  (NO_SOURCE, ESC telemetry).
- **GNSS at 5 Hz:**
  - **Horizontal:** first-order Gauss–Markov σ 1.5 m, τ 60 s, plus white 0.5 m
    (PLAN / params).
  - **Vertical:** GM σ 2.25 m and white 0.75 m (1.5 × horizontal, ASSUMPTION).
  - **Loss:** fixes only for t < t_loss.
  - **t_loss** = 120 + 480 u s with u ~ U(0, 1) from the run's stream, independent
    of everything else (as WP-S). The flight ends at t_loss + 120 s.
- **Random numbers.** One `RAND_STREAM(seed)` per run, with a fixed draw order. The
  seed is stored with the run.

## Checks (`checks/check_p3d_step1.m`; PASS / FAIL, thresholds fixed here)

### C1, hover trim (SK8 and Iris)

1. **Still air, level, v = 0:**
   - the trim rotor speeds solve Σ T_i = m g and τ = 0;
   - |v'| + |ω'| < 1e-9 at the trim;
   - 0 < Ω_i < 0.9 Ω_max.
2. **Open loop from the trim, still air, 10 s:** |Δp| < 1e-6 m and the attitude
   change < 1e-9 rad.
3. **Mean wind 7 m/s, no gust:** the trim (roll, pitch, rotor speeds, with the
   heading fixed) has |v'| + |ω'| < 1e-6.

### C2, Dryden PSD

Amended on 2026-10-26, before any result. The first version sampled every case for
7200 s at 20 Hz with 1024 s segments. That resolution (0.001 Hz) leaves the lowest
bands of the u axis at V = 2 m/s (0.1 f_c ≈ 0.0003 Hz) without any frequency bin.
The sampling is now scaled to each axis and speed; the pass rule is unchanged.

- **Test points:** V ∈ {V_min = 2 m/s, 7 m/s}; σ_u = 1.5 m/s.
- **Bands.** For each axis (u, v, w) and V, the band is [0.1 f_c, f_hi], with
  f_c = V/(2πL) and f_hi = min(10 f_c, 1 Hz).
- **Sampling.**
  - Sample interval 1/(20 f_hi). The generator is exact at any step; aliasing at
    f ≤ f_hi is below 1 %.
  - Welch segments of 100/f_c (resolution 0.01 f_c), Hann window, 50 % overlap.
  - 20 independent runs of 10.5 segments each, so about 400 averaged segments.
- **Pass, per axis and V:**
  - in each of 8 log-spaced bands between 0.1 f_c and f_hi, the band mean of
    estimated/theoretical PSD is within ±10 %;
  - the sample variance is within ±10 % of σ².

### C3, sensor statistics

- **Data:** SK8 at the still-air trim, 20 seeds (80001–80020), 600 s each. The truth
  is held at the trim, so only the sensor models are tested.
- **Pass:**
  - gyro, accelerometer, magnetometer, motor-speed and barometer white noise:
    std from first differences / √2 within ±5 % of the model value;
  - turn-on biases, scale factors, cross-axis, hard / soft iron and motor-current
    magnitudes within their bounds in every seed;
  - gyro Gauss–Markov bias, pooled over seeds and axes, at 1 Hz: std within ±15 % of
    σ, and τ from the lag-1 coefficient within ±25 %;
  - GNSS horizontal: the GM std (fixes averaged over 1 s, pooled) within ±15 % of
    1.5 m, and the white std (first differences) within ±10 %;
  - no GNSS fix at or after t_loss, in any seed;
  - t_loss over 200 seeds (80001–80200): Kolmogorov–Smirnov distance to
    U[120, 600] < 1.36/√200 (5 % level).

**Step 1 passes** when C1, C2 and C3 all pass.

## Amendment 2 (user, 2026-10-26, before the re-run): no unsourced single value

User request (verbatim):

> Remove all NO_SOURCE single-value assumptions from Step 1 before Step 2.
> Add to CLAUDE.md: "No unsourced single-value assumption. Every parameter is either
> sourced, estimated as a filter state with a broad prior, or a reported sensitivity range."
> 1. SK8 rotor speed / motor-speed sensor: remove. Use Chen & Bai's PWM-thrust model
>    (eq. 30) with PWM as the known input. No motor-speed sensor for SK8. If the paper
>    reports the fit residual, use it as thrust-model noise; otherwise make thrust-model
>    error a sensitivity range (0, 5, 10 %) reported separately, not a default.
> 2. Iris: motor constant and max rotor speed from PX4 iris.sdf.jinja (already sourced).
>    Motor-speed sensor only if a sourced ESC-telemetry resolution is found; otherwise drop it.
> 3. Magnetometer motor interference: linear in current (or throttle for SK8), magnitude
>    30% (main) and 60% (stress) of the Earth field at full throttle. Source: ArduPilot
>    "Advanced Compass Setup" (CompassMot: <30% acceptable, 31-60% grey zone).
>    The estimator will estimate the linear compensation coefficients during the GNSS phase.
> 4. Hard/soft iron: model as offsets estimated by the filter with a broad prior.
> 5. Magnetometer noise/resolution: take from the Pixhawk 4 magnetometer datasheet; cite it.
> Re-run check_p3d_step1, update analysis/p3d_step1.md, list remaining assumptions (should be none).

**Classes.** Every value in `config/p3_params.m` carries one of these tags, checked by
`checks/p3_param_classes.m`; ASSUMPTION and NO_SOURCE are not allowed:
- `SOURCE:` sourced, or computed from sourced values;
- `STATE:` estimated by the filter. The truth is drawn per run from the stated
  sourced prior;
- `RANGE:` a reported sensitivity range. Runs use its middle value unless a sweep
  says otherwise;
- `NUMERIC:` / `CHECK:` numerical settings and the thresholds of this criterion.

**Changes to the truth and sensors** (they replace the corresponding lines above):
- **SK8.**
  - The rotor-speed model and the motor-speed sensor are removed. The thrust is CB
    eq. (30), with PWM as the known input.
  - **Blocked.** The normalization of PWM and battery voltage in eq. (30), and
    whether CB report its fit residual, are not in the repository (the paper is the
    user's PDF). With the battery voltage normalized to 1, eq. (30) has no hover
    solution.
  - SK8 is therefore not simulated in this step. It is reported as blocked on
    information, not assumed.
  - The thrust-model error is the range {0, 5, 10} %.
- **Iris.** Rotor constants from PX4 `iris.sdf.jinja`, including the rotor z offset
  0.023 m. The motor-speed sensor is dropped: no sourced ESC-telemetry resolution.
- **Magnetometer, Pixhawk 4 IST8310** (iSentek IST8310 datasheet v1.5, Sec. 4.4):
  - output quantized to 0.3 µT/LSB; ODR 200 Hz; clipped at ±1600 µT (x, y) and
    ±2500 µT (z);
  - the datasheet gives no noise density, so the quantization is the only noise.
  - **Earth field:** |B| ∈ {25, 50, 65} µT (NOAA WMM range 25,000–65,000 nT) and
    inclination ∈ {0, 30, 60}°, as RANGE. Middle values: 50 µT, 30°.
  - **Hard iron (STATE):** truth uniform ±60 µT per axis (ArduPilot: "offsets
    exceeds 600 [mGauss] indicating likely magnetic interference"). Filter prior
    bound ±180 µT (ArduPilot `COMPASS_OFFS_MAX` default 1800 mGauss).
  - **Soft iron:**
    - truth (I + S), with S symmetric and entries uniform within ±{0, 0.05, 0.2}
      (RANGE, middle 0.05);
    - filter prior (STATE): ArduPilot `CompassCalibrator` acceptance, diagonal in
      (0.2, 5) and |off-diagonal| < 1.
  - **Motor interference (STATE coefficients):** k_mc · c(t).
    - |k_mc| = 0.30 |B| (main) or 0.60 |B| (stress) at full current (ArduPilot
      CompassMot, `compassmot.cpp`: interference % of the expected field at full
      throttle / current; docs: < 30 % acceptable, 31–60 % grey zone).
    - Direction uniform on the sphere per run.
    - c(t) = Σ Ω_i² / (4 Ω_max²) for Iris: motor current ∝ rotor torque ∝ Ω² (PX4
      motor model).
- **Barometer, Pixhawk 4 MS5611** (TE MS5611-01BA03 datasheet, 06/2017):
  - noise 0.012 mbar (resolution at OSR 4096) per sample;
  - bias (STATE) uniform ±1.5 mbar (accuracy at 25 °C, 750 mbar);
  - converted to height with the ISA sea-level density 1.225 kg/m³;
  - 20 Hz (PLAN; conversion 8.22 ms at OSR 4096).
- **GNSS** (5 Hz: CB Table II, PX4 SITL default):
  - horizontal Gauss–Markov σ ∈ {0.75, 1.5, 3} m;
  - τ ∈ {12, 60, 300} s (60 s: PLAN and PX4 SITL `gps_corellation_time_`);
  - white noise ∈ {0, 0.5, 1} m;
  - vertical factor ∈ {1, 1.5, 2};
  - all RANGE, middle values used.
- **Other RANGE parameters:**
  - mean-wind speed {6.13, 7.00, 8.49} m/s (CB Table III) and direction
    {0, 30, 90}°;
  - σ_u {0.5, 1.5, 3} m/s, altitude {10, 20, 50} m and outage {30, 120, 300} s
    (PLAN sweeps);
  - V_min {1, 2, 4} m/s;
  - accelerometer temperature change dT {0, 2, 5} °C (user sweep), linear over the
    flight;
  - SK8 J × {0.7, 1, 1.3} (user).

**Changes to the checks:**
- **C1:** Iris only. SK8 is blocked, see above.
- **C3:**
  - The motor-speed check is removed.
  - The magnetometer is checked instead of a white-noise std:
    - every sample is an integer multiple of 0.3 µT;
    - |sample − model before quantization| ≤ 0.15 µT;
    - the drawn hard iron, soft iron and |k_mc| are within their bounds;
    - the interference is linear in c(t): k_mc recovered from two throttle levels
      to < 1 % of |k_mc|.
  - **Barometer:** noise std / 0.012 mbar within ±5 %; bias within ±1.5 mbar.
  - **GNSS:** checked at the middle of its ranges, with the same tolerances.
- The other thresholds are unchanged.

## Amendment 3 (user, 2026-10-27, before the re-run): SK8 from the manufacturer bench data

User answers (summary of the user message of 2026-10-27; Chen & Bai Sec. IV-B and Table II):
1. **Eq. (30).** The normalization constants are not published, and a1 − a3 ≈ m g,
   so eq. (30) is a local fit around hover. It is **not used for simulation**; it is
   cited only as the paper's hover fit. Instead, the rotor model comes from the
   manufacturer bench data of the CB Table II hardware: motor T-Motor MN505-S 320 kV,
   propeller T-Motor MF2009.
2. **Fit residual:** not reported. The thrust-model error stays RANGE {0, 5, 10} %.
3. **Layout:** not stated. RANGE {X with 1.0414 m diagonal, + with 1.0414 m
   opposite-motor distance}.
4. **Yaw moment:** from the T-Motor torque column. **Motor time constant:** not
   published, so RANGE.
5. **Sensor suite:** SK8 flew with a Cube Orange and a Here2 GPS (CB Table II). Ours is
   the Pixhawk 4 suite (ICM-20689, IST8310, MS5611); the platform is stated as "SK8
   airframe with Pixhawk 4 sensor suite".
6. **GNSS:** horizontal accuracy from the u-blox NEO-M8 data sheet (Here2 / M8N class),
   if it can be fetched; otherwise keep the RANGE.

**Data used** (fetched 2026-10-27, before any SK8 result):
- **[TM] T-Motor MN505-S KV320 test data**, store.tmotor.com goods.php?id=698. The test
  is at 24 V and ambient 9.5 °C. Its columns are throttle, thrust, torque, current, RPM,
  power and efficiency, at throttle 40, 42, …, 70, 75, 80, 90, 100 %.
  - The page lists two propellers, P20*6 and P22*6.6. **There is no MF2009 row.** The
    MF2009 is 20.4 in (515.8 mm) with a 7.3 in pitch (T-Motor store), and no
    MN505-S + MF2009 table was found.
  - The **P20*6 rows** are used as the closest 20-inch propeller, and labeled as such.
- **[UBX] u-blox NEO-M8 data sheet**, UBX-15031086 R14 (30-Sep-2025), Table 1:
  - horizontal position accuracy 2.5 m CEP (GPS & GLONASS), 2.0 m with SBAS;
  - conditions: CEP 50 %, 24 h static, −130 dBm, > 6 SVs;
  - NEO-M8N maximum navigation rate 5 Hz (GPS & GLONASS).

**Changes to the truth:**
- **SK8 rotors** (the rotor-speed state Ω and its first-order lag stay):
  - **Command.** The command is the throttle u_i. The steady rotor speed is the
    [TM] RPM column, piecewise linear in u.
  - **Forces.** Thrust and torque are the [TM] columns, piecewise linear in Ω. The yaw
    reaction is s_i · Q_i, so the yaw-torque/thrust ratio comes from the table.
  - **Outside the table** (u < 40 %): the steady speed is linear from 0 at u = 0;
    thrust, torque and current scale as Ω² from the 40 % row. This is model scope;
    the trims of C1 lie inside the table.
  - **Current.** It is the [TM] current column. The motor-interference fraction is
    c(t) = mean_i I_i / I(100 %).
  - **Bench voltage.** The table is at 24 V. Battery-voltage sag is not modelled
    (model scope).
  - **Motor time constant.** τ_up is RANGE {0.0125, 0.05, 0.1} s; the lower end is
    the PX4 Iris value. τ_down = 2 τ_up (the PX4 Iris ratio).
  - **Rotor height.** It does not enter the model: thrust is along body z, and there
    is no rotor drag moment.
- **SK8 layout** RANGE:
  - X (default): rotors at 45° on a 1.0414/2 m arm;
  - +: rotors on the body axes at 1.0414/2 m.
  - Spin directions are those of the PX4 quad X / quad + mixers.
  - J is the same for both: the point-mass frame-geometry estimate of
    `params_default` is invariant under a 90°-symmetric rotation. It is scaled by the
    user's RANGE × {0.7, 1, 1.3}.
- **SK8 mass and body drag:** CB Table II (7.910 kg) and the CB quadratic fit D2,
  with d0 = 0 and D1 = 0 (user decision 2026-10-13).
- **Eq. (30):** kept in `p3_params` as a citation only, not used.
- **GNSS horizontal error.** The total per-axis std is σ = CEP / 1.1774 (circular
  Gaussian), with CEP RANGE {2.0 (SBAS), 2.5} m; runs use 2.5 m, so σ = 2.123 m.
  - It is split into a Gauss–Markov part σ √(1 − w²) and a white part σ w, with the
    white fraction w RANGE {0, 0.3, 0.5}; runs use 0.3.
  - τ and the vertical factor stay RANGE. The rate is 5 Hz ([UBX] NEO-M8N maximum
    with GPS & GLONASS; CB Table II).

**Changes to the checks:**
- **C1:**
  - Run for SK8-X, SK8-+ and Iris. The pass rule is unchanged, with Ω_max of SK8 =
    the [TM] 100 % RPM.
  - Added for SK8: the still-air and wind trim throttles lie inside the table,
    40 % ≤ u ≤ 100 %.
- **C3:**
  - Run on SK8-X (the first platform); c(t) from the [TM] current.
  - The GNSS checks use σ_GM and σ_white above, with unchanged tolerances.
- No other threshold changes.

## Not changed

The values above are not tuned after seeing results. A change would be a new,
separately committed criterion. No tag: the MATLAB run is the user's.
