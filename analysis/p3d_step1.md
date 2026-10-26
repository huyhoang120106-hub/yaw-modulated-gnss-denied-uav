# Phase 3D, Step 1: 6-DoF truth (SK8 + Iris), Dryden 3-axis, sensors, random GNSS loss

The criterion was committed before any result (`analysis/decision_criterion_p3d_step1.md`,
65e30b2). It was amended once, also before any result (d62aa26): the Dryden PSD sampling is
now scaled per axis and speed, because 1024 s segments cannot resolve the lowest u band.
The pass rule is unchanged.

**Result: `check_p3d_step1` PASS (C1, C2, C3)**, in GNU Octave 8.4 (about 10 min).
The MATLAB run and the `phase3d-step1` tag are the user's.

## What was built

| file | content |
|---|---|
| `config/p3_params.m` | Platforms SK8 (main) and Iris; wind; G1 IMU; magnetometer residuals; baro; motor speeds; GNSS; t_loss; check thresholds. Every value tagged. |
| `model/p3_deriv.m`, `p3_truth_step.m` | PLAN.md 6-DoF model (NED, Hamilton quaternion body → NED), rotor thrust and yaw reaction, first-order motors (τ_up / τ_down), quadratic and linear body drag; RK4 at 1 ms. |
| `model/p3_trim.m` | Hover trim in still air (linear mixer solve) and in a mean wind (Newton on roll, pitch, thrust). |
| `wind/dryden3_disc.m`, `dryden3_psd.m`, `dryden3_frame.m` | MIL-F-8785C low-altitude Dryden on 3 axes. Exact discretization of the shaping filters (Van Loan), with variance set by the Lyapunov equation. Mean-wind frame. |
| `sensors/p3_draw_run.m` | One `RAND_STREAM(seed)` per run, fixed draw order. IMU errors, magnetometer residuals, initial Gauss–Markov states and t_loss, then all noise sequences. |
| `sensors/p3_imu.m`, `p3_mag.m` | G1 IMU: ICM errors, Rudyk Gauss–Markov gyro bias, accelerometer warm-up drift. Magnetometer (I + S_si) Rᵀ B + b_hi + k_mc ΣΩ²/ΣΩ_h² + n. |
| `experiments/p3d/*` | Check helpers: Dryden sampler, Welch PSD, sensors at the trim. |
| `checks/check_p3d_step1.m`, `tests/test_p3d_step1.m` | The checks below, and unit tests (Octave: pass). |

**Not sourced** (NO_SOURCE, sweep variables):
- SK8 rotor constants. CB give only a PWM thrust model, so these are assumed: hover
  rotor speed 450 rad/s, k_Q/k_T = 0.016 m, motor time constant 0.05 s,
  Ω_max = 1.6 Ω_h.
- Magnetometer residual bounds: soft iron ±0.02, hard iron ±0.02 |B|, motor-current
  field ≤ 0.03 |B|.
- Rotor-speed telemetry noise: 0.5 % of hover speed.

The Iris values are re-read from PX4 `iris.sdf.jinja` (2026-10-26).

## Checks

### C1, hover trim

| platform | trim residual | rotor speeds [rad/s] | 10 s open-loop hold | trim in a 7 m/s wind |
|---|---|---|---|---|
| SK8 | 2.2e-14 | 450 × 4 (max 720) | \|Δp\| 9e-11 m, Δatt 0 | residual 2.4e-14, tilt 12.2° |
| Iris | 1.3e-14 | 807 × 4 (max 1100) | \|Δp\| 3e-11 m, Δatt 0 | residual 1.7e-14, tilt 14.6° |

### C2, Dryden PSD

Ratio of estimated to theoretical PSD in 8 log bands from 0.1 f_c to 10 f_c, then
the variance ratio. Pass is ±10 %.

| V | axis | band ratios | variance |
|---|---|---|---|
| 2 m/s | u | 0.995–1.02 | 1.000 |
| 2 m/s | v | 0.994–1.03 | 1.004 |
| 2 m/s | w | 0.990–1.01 | 0.999 |
| 7 m/s | u | 0.986–1.01 | 0.998 |
| 7 m/s | v | 0.994–1.01 | 1.004 |
| 7 m/s | w | 0.983–1.02 | 1.001 |

### C3, sensor statistics

SK8 at the trim; 20 seeds of 600 s (80001–80020).
- **White-noise std / model** (gyro, accelerometer, magnetometer, rotor speed,
  barometer): 1.000–1.001. Pass is ±5 %.
- **Drawn errors** within their bounds in every seed. **No GNSS fix** at or after
  t_loss.
- **G1 gyro Gauss–Markov bias:** std / σ = 0.979 (±15 %); τ = 83 s against the
  model's 100 s (±25 %).
- **GNSS horizontal:** 1 s mean std / σ_GM = 1.022 (±15 %); white std / σ = 1.011
  (±10 %).
- **t_loss over 200 seeds:** KS distance 0.067 (critical 0.096); range 125–599 s.

## Choices and caveats

- **Not included** (stated as ASSUMPTION in the criterion): rotational aerodynamic
  damping, ground effect, rotational gusts, rotor z offsets (Iris, 0.023 m) and
  battery voltage sag.
- **Accelerometer temperature drift** is a warm-up over the first 600 s of flight,
  no longer tied to t_loss, because t_loss is now random.
- **Not in Step 1:** no controller and no estimator.
  - The truth was checked open loop at the trim, and the sensors with the truth held
    at the trim.
  - Closed-loop flight (SE(3) on the estimate) and the 0.3 m tracking gate of
    PLAN P3 come in Step 3.
- **The gyro τ estimate (83 s)** is inside the band. With 20 × 600 s it is a short
  sample of a 100 s process, and the lag-1 estimator is biased low.

## Reproduce

```
addpath('checks'); check_p3d_step1                     % prints PASS / FAIL, results/p3d_step1.mat
addpath('checks'); add_project_paths; results = runtests('tests/test_p3d_step1.m')
```
