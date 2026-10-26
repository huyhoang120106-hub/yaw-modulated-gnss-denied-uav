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

## Not changed

The values above are not tuned after seeing results. A change would be a new,
separately committed criterion. No tag: the MATLAB run is the user's.
