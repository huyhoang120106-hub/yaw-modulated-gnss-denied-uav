# Stage 1b: derivation and values (committed before any stage 1b flight)

The fixes address only the two causes found in stage 1a (`analysis/staged/stage1a.md`).

## F1: coloured accelerometer-model error (wind above the E0 gust-state bandwidth)

E0's gust state is a first-order Gauss–Markov process with τ_gust = L_u/V. The drag of the
wind *above* its bandwidth 1/τ_gust reaches the accelerometer as an error correlated in
time. E0 so far treated it as white (`acc_model_sigma` 0.05 m/s²).

**Source: the Dryden spectra only** (MIL-F-8785C, low altitude). No MoTUS data enter.

| quantity | value | basis |
|---|---|---|
| L_u = L_v | 116.1 m | MIL-F-8785C at 20 m, h in ft (erratum fixed) |
| σ_u = σ_v | 1.5 m/s | the E0 gust-model intensity (DESIGN, PLAN.md middle) |
| V | 7.00 m/s | the E0 gust-model airspeed ([CB] Table III) |
| τ_gust | L_u/V = 16.58 s | the E0 gust-state bandwidth |

With x = L ω / V, the one-sided temporal spectra are:
- u: Φ_u = σ² (2L/πV) / (1 + x²) (first order);
- v: Φ_v = σ² (L/πV) (1 + 3x²)/(1 + x²)² (second order).

Variance in the band above the gust bandwidth (x > 1):
- u: σ_uh² = σ² (2/π) ∫₁^∞ dx/(1 + x²) = σ²/2 = 1.125 m²/s².
- v: σ_vh² = (σ²/π) ∫₁^∞ (1 + 3x²)/(1 + x²)² dx = σ² (1/2 + 1/(2π)) = 1.483 m²/s².

**Correlation time.** Use the Gauss–Markov process with the band variance and the same
high-frequency ω⁻² asymptote. A Gauss–Markov process has Φ ≈ 2σ_h²/(πτω²) at high ω.
- u: the asymptote 2σ²V/(πLω²) gives τ_u = (σ_uh²/σ²) τ_gust = **8.29 s**.
- v: the asymptote 3σ²V/(πLω²) gives τ_v = (2/3)(σ_vh²/σ²) τ_gust = **7.29 s**.

**Map to body acceleration.**
- The drag Jacobian at airspeed V along the unit vector e is A = −D2 (V I + V e eᵀ), with
  [CB] D2 = diag(0.36, 0.28) N s²/m² and m = 7.91 kg.
- So A e = −2V D2 e and A e⊥ = −V D2 e⊥.
- A wind perturbation δw = u e + v e⊥ gives δa = A δw/m.
- Averaged over the airspeed direction relative to the body:

  var(δa_i) = (D2_ii V/m)² (2 σ_uh² + σ_vh²/2), with 2 σ_uh² + σ_vh²/2 = 2.991 m²/s².

| F1 parameter | value |
|---|---|
| σ_a, body x | 0.36 × 7/7.91 × √2.991 = **0.551 m/s²** |
| σ_a, body y | 0.28 × 7/7.91 × √2.991 = **0.429 m/s²** |
| τ_a | (2σ_uh² τ_u + ½σ_vh² τ_v)/2.991 = **8.04 s** (variance-weighted) |

**In E0:**
- two states e_a (body x, y), estimated;
- e_{k+1} = e^(−dt/τ_a) e_k, Q = σ_a² (1 − e^(−2dt/τ_a)), prior σ_a²;
- accelerometer prediction f_d/m + b_a + e_a.

The white `acc_model_sigma` stays.

**Note:** these values follow from the design intensity (σ_u 1.5 m/s at 7 m/s). They are
large against the white 0.05 m/s². The measured winds of the test segments are weaker:
stage 1a gives a speed std of 0.3–1.3 m/s at a mean of 0.9–3.7 m/s. F1 may therefore be
conservative there; this is not tuned on MoTUS.

## F2: Schmidt consider states for IMU scale / cross-axis

Not estimated: the gain rows are zero, and the prior stays in the covariance.

| states | entries | prior σ | basis |
|---|---|---|---|
| 26:29 accelerometer | S_xx, S_xy, S_yx, S_yy on the horizontal specific force f_d/m (Jacobian columns f_d/m) | 0.02/√3 = 0.01155 | [ICM] Table 2 sensitivity ±2 %, cross-axis ±2 %, uniform like the truth draw |
| 30:33 gyro | S_xx, S_xy, S_yx, S_yy on the x / y rates (Jacobian columns −RS(:, i) ω_j dt into the tilt) | 0.01155 | [ICM] Table 1 scale ±2 %, cross-axis ±2 % |

**Left out, with reasons:**
- The accelerometer x, y response to f_z (S_xz, S_yz) is −g S, a constant body-frame
  offset identical to b_a, which E0 estimates. A consider state would add a permanent
  uncertainty that does not exist.
- The gyro x, y response to the yaw rate (S_xz, S_yz) is already E0's c states.
- The gyro z row is not part of "gyro x/y".

## Code

| file | role |
|---|---|
| `estimator/wps_ekf_step_aug.m` | the 33-state step; the 23-state part is the same code as `wps_ekf_step` |
| `estimator/wps_ekf_consts_aug.m` | its constants |
| `config/sk8_px4_params.m` (`c.e0x`) | the values above |
| `experiments/wpn/wpn_simulate.m` | `opt.e0_aug`, N2 only |
| `tests/test_wpn.m` | test: with all new σ = 0 the 33-state E0 reproduces the 23-state E0 (states and covariance to 1e-9 / 1e-12); consider states stay at 0 with their prior |

## Runs (after this commit)

- **Stage 1 checks unchanged** (`checks/check_stage1.m`, same thresholds; the file pattern
  and seed list are now arguments):
  - set A = 92101–92120;
  - set B = hold-out 92121–92140.
- **If T1.1 fails, set A with truth D4 and the stage 1b E0**, plus F_D4 on set A as the
  reference:
  - D5: wind as the 60 s moving mean;
  - D6: take-off sweeps at 10°/s;
  - D7: D4 on 92151–92190.
- Check script: `checks/check_stage1b.m`.
