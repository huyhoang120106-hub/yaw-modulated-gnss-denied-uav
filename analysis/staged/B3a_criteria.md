# Stage B3a criteria: 3D controller, mission and physics checks (truth-state feedback)

Committed before any B3a code. Plant: P3D Step 1 truth (`p3_deriv`, SK8-X, rotor lag,
`p3_params` middle values), RK4 at h = 2.5 ms (NUMERIC; checked against 1 ms in A6).
Controller at the IMU rate (200 Hz), fed the **truth** state in B3a (no estimator).

## Controller (control/p3_controller.m)

- Position: a_cmd = a_ref + K_p (p_ref − p) + K_d (v_ref − v); horizontal K_p = 0.64, K_d = 1.44
  (the 2D gains, ω = 0.8 rad/s, ζ = 0.9); vertical K_pz = 1.0, K_dz = 2.0 (NUMERIC).
- Thrust vector F = m (a_cmd − g e3 − d), d = drag specific force (NED) of the controller's drag
  model at the estimated wind; T = |F|, body z = −F / T; tilt clamped to 45° (PX4
  MPC_TILTMAX_AIR) by scaling the horizontal part.
- Attitude: R_des from body z and the reference heading; e_R = ½ vee(R_desᵀR − RᵀR_des);
  ω_des = −K_R e_R, K_R = 3 rad/s; torque τ = J K_ω (ω_des − ω) + ω × Jω, K_ω = 8 rad/s (NUMERIC).
- Mixer: [T; τ] = M T_i (rotor geometry, yaw torque ratio Q/T at hover); T_i clamped to the
  table range; rotor speed commands from the inverse thrust table.

## Mission (experiments/p3d/p3_mission.m)

Take-off state = hover trim at 20 m; 0–50 s the 2D pre-loss manoeuvre (figure-eight with its
heading pattern, `p2d_reference` via `wpr_reference`), then straight North, minimum-jerk ramp
to 5 m/s, altitude held. GNSS denied from t_loss (P3D: uniform 120–600 s) at the true position.
Wind: mean (NED, horizontal) + 3-axis Dryden at convection speed max(|v_air|, V_min).

## Checks (all with truth feedback; PASS needs every one)

| id | case | pass |
|---|---|---|
| A1 | hover in mean wind 0 / 7 / 14 m/s (4 directions), no gust, 60 s | after 20 s: |p − p_ref| ≤ 0.1 m, attitude within 0.5° of `p3_trim` |
| A2 | straight flight at 5 m/s North in mean wind 3 / 8 / 14 m/s × 4 directions (feasible cases: airspeed ≤ 14.7 m/s), no gust | steady tracking error ≤ 0.2 m; tilt within 0.5° of the trim tilt of that airspeed |
| A3 | A2 at 8 m/s with Dryden σ_u = 1.5 m/s, 300 s, 5 seeds | horizontal tracking RMS ≤ 2 m, altitude RMS ≤ 1 m, tilt-limit active ≤ 5 % of the time, rotor clamp ≤ 5 % |
| A4 | 2D consistency: A2 steady tilt vs the 2D model's trim tilt (`p2d_trim_tilt`, same airspeed). The 2D tilt variable is horizontal acceleration / g, so it is compared with **tan** of the 3D tilt (amendment before any run) | within 5 % (relative) for airspeed ≥ 3 m/s |
| A5 | coupling at 5 m/s, 8 m/s wind: 90° heading step; 2 m altitude step | horizontal deviation ≤ 1 m (heading), ≤ 0.5 m (altitude); altitude deviation ≤ 0.5 m in the heading step |
| A6 | numerics: h = 2.5 ms vs 1 ms, 60 s straight flight with gust | position difference ≤ 0.05 m |
| A7 | smoke: full mission, 1 seed (92101), moderate-like wind (8 m/s, σ_u 1.5) | finite, GNSS denied from t_loss, wall-clock time reported |

Report `analysis/staged/B3a.md`. If a check fails: diagnose, fix, re-run that check (thresholds
unchanged), log the fix.
