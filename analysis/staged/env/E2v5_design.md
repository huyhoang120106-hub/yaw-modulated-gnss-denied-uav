# E2 v5: strapdown base, drag as a measurement (design, Engineering, 2026-12-21)

Ticket E2v5 (user 2026-12-21: "Thử kiến trúc nền mới e2"). Design written BEFORE the code. No flight on GitHub, no 93xxx / S8, no change to any evaluator, criterion, `S7_calib.json` or old flyer. Labels: **ĐÃ KIỂM CHỨNG** = computed from the named file; **GIẢ THUYẾT** = not checked or estimated (cách tính ghi kèm).

## 0. Why (the cause, from L31d)

`analysis/staged/env/L31d_diag.md` Section 4: in e3x the horizontal acceleration of the PREDICTION is the drag model of (v - estimated wind) (`estimator/e3x_dyn.m:22` `fb = [fd(1:2)/m; acc(3) - ba(3)]`, `:44` `a = [0;0;g] + R*fb`), the horizontal accelerometer enters only as a measurement (`estimator/e3x_meas.m`). So after the GNSS loss the ground velocity follows the wind estimate (regression 0.72 of the velocity error on the wind-estimate error at 10 s, L31d Section 3). PX4 with drag off (e0p_def) accumulates the accelerometer (strapdown, `estimator/e3p_pred.m`: `vinc = R*dvc`, `vn = v + vinc + g dt`) and kept 0.27 / 0.29 m/s at 10 / 20 s against E2's 1.37 / 2.00 m/s (L31d Section 3, median of 6 tail seeds, in-sample).

E2 v5 changes the PREDICTION only: strapdown from the accelerometer, the drag as a measurement (which e3x already has), the wind states and the in-flight wind law unchanged.

## 1. State (unchanged layout: reuses E3X_INDEX, E3X_INIT, E3X_MODEL)

Error state 39, nominal 40, exactly `estimator/e3x_index.m`: p 1:3, v 4:6, th 7:9, b_a 10:12, b_g 13:15, mean wind wbar 16:17, gust wg 18:20, GNSS error beta 21:23, baro bias 24, gyro z scale s 25, c 26:27, drag scale kd 28:30 (consider), S_a 31:34 (consider), S_g 35:38 (consider), vertical mean wind wz 39 (nominal 40). Same layout so that E3G_PRE, E3G_POST (the in-flight law), E3G_CAL_APPLY, P3N_FLYER_NAV / _LOG / _EMV and the controller run on it unchanged. Wind = wbar (random walk, q_wbar) + wg (3-axis Gauss-Markov, sigma, tau) + wz (random walk q_wz).

## 2. Prediction (new: `estimator/e5x_dyn.m`)

Specific force in the body frame, from the sensor (first order in S_a, as the measurement's own model `acc_xy = (I + S_a) f_xy + b_a`):

    u    = acc_xy - ba_xy                      (2 x 1)
    fb   = [ (I - S_a) u ; acc_z - ba_z ]      (3 x 1)
    a    = [0; 0; g] + R fb                    (NED; v_dot = R (f_meas - b_a) + g, as INS / PX4)
    om   = the corrected body rate of E3X_DYN, copied (same gyro model: s, c, S_g)

Error-state Jacobian F (39 x 39) = E3X_DYN's with the velocity rows replaced:

    F(p, v)  = I
    F(v, th) = -skew(R fb)                     (E3X_DYN had  -skew(R fb) + G skew(vr))
    F(v, ba) = R * blkdiag(-(I - S_a), -1)     (E3X_DYN: only ba_z, -R(:,3))
    F(v, S_a)= R * [-u1 -u2 0 0; 0 0 -u1 -u2; 0 0 0 0]
    F(v, v) = 0, F(v, wbar) = F(v, wz) = F(v, wg) = F(v, kd) = 0     (the drag no longer drives the velocity)
    F(th, bg, s, c, S_g) as E3X_DYN; F(wg, wg) = -diag(1/tau); F(beta, beta) = -I / beta_tau

(S_a, kd, S_g are consider states: their gain rows are zero, so S_a stays at its nominal; its covariance still enters P through F(v, S_a), the Schmidt-consistent choice.)

Process noise (E5X_STEP, per step dt): as E3X_STEP_V2 except the accelerometer noise acts on all three axes, `Q(v,v) += acc_nd^2 dt R R' = acc_nd^2 dt I` (E3X_STEP_V2 added only `R(:,3) R(:,3)'`, the vertical axis). `q_v^2 dt` (em.q_v, already in E3X_STEP_V2) is kept (class: ASSUMPTION inherited, `config/params_default.m:260`, see Section 7).

## 3. Measurements

Unchanged from E3X_STEP_V2, all by the same code path:

1. Drag as a measurement: `E3X_MEAS` as it is (h_xy = f2 + b_a + S_a f2 with f2 = drag(R' (v - wind))/m; heading row; kd 'inflate' mode R += H_kd P_kd H_kd'). It already has the right form for v5; no new file. H columns: v, th, wbar, wz, wg, kd, ba_xy, S_a.
2. Baro (1 row), GNSS position (3 rows), GNSS velocity (3 rows, `H = [0 I 0]` on v, `R = em.R_vel` from the receiver's reported speed accuracy): E2 v2 base kept (decision 2026-12-14). Reason to keep it: the L31d replays and the PX4 diagnosis (decisions.md 2026-12-14) tie the pre-loss velocity at the loss to this measurement; without it e2cm5 would differ from e2cm3 in two things at once.

Known limitation (GIẢ THUYẾT-free statement of the model): the accelerometer sample is used twice, as input of the prediction and as the drag measurement (noise correlation neglected). PX4's drag fusion does the same (`e3p_step.m` drag block, the bias-corrected IMU sample). The per-step effect is O(dt) in the innovation (the step moves v by < a dt); the persistent part (bias) is estimated (ba_xy is in both the prediction and the measurement).

## 4. Where the in-flight wind law enters (the paper's contribution, kept)

Unchanged mechanism, and now it has a role it did not have in e3x: the wind states (wbar, wg, wz) are driven ONLY by their process noise and by the drag measurement, so Q of the wind (sigma, T, q) decides how fast the filter attributes the drag innovation to wind versus to velocity / bias / tilt.

- Identification: `E3G_POST` (v3 branch: the vertical airspeed from sensors only, known noise of the leaked vertical wind, `E2_WIND_LAW_V3`) writes the law (sigma, T, q) from the observed wind `u_GNSS - R [v_air; vbz]` every `e2_dt`, window `e2_win`. Not edited; independent of the filter's velocity.
- Application: `E3G_POST` sets `em.sig_h = max(law.sig, sig_floor)`, `em.tau_h = law.T`, `em.q_wbar = max(law.q, e2_qfloor)` (only when `g.e2_apply`); `E5X_STEP` rebuilds Q at every step from them: `qd(wbar) = q_wbar^2 dt`, `qd(wg) = sw^2 (1 - exp(-2 dt/tw))`, `F(wg, wg) = -1/tw` (E3X_DYN lines kept in E5X_DYN). PX4 uses a fixed wind noise (EKF2_WIND_NSD, `e3p_step.m:73`); learning the day's law and applying it is E2's difference.
- Before the first identification (before `g.t0 + g.T_min` or until the first law): the nominal law given to the filter (`E3X_MODEL`: nominal sigma, tau with the +-20 % estimator error, `q_wbar` = `e.q_wbar`), as in e3x. Simplest choice, same for e2cm5, e0cm5 and the older flyers.
- The law is frozen from the loss on (E3G_POST returns at `k >= k_loss`).

## 5. Initialisation

`E3X_INIT` unchanged (position from GNSS, v = 0, wind and trim from the drag inverse of the accelerometer, heading, baro bias, biases 0). Hover: acc = [0;0;-g], zero wind: a = 0.

## 6. Flyers and the control experiment

| flyer | = | difference |
|---|---|---|
| e2cm5 | e2cm3 (`p3n_flyers('e2cm3')`) + `fc.strap = true` | prediction strapdown (E5X_STEP, E5X_DYN); law identified AND applied |
| e0cm5 | e0cm3 + `fc.strap = true` | the same base; law identified (the calibration uses it) but NOT applied (`e2_apply` false): ablation as e0cm3 |

`fc.strap` becomes `em.strapdown = true` in `P3N_FLYER_MAKE`; `P3N_FLYER_STEP` runs E5X_STEP when it is set. Flyers without the field run the old code path, line for line. Kind stays 'e3x' (nav, log, emv, mission unchanged).

e2cm5 vs e0cm5 isolates the law (as e2cm3 vs e0cm3). e2cm5 vs e2cm3 isolates the base (prediction). Both comparisons exist only as design here; no verdict in this ticket.

Difference to e0p (PX4 drag on): e0p = 23-state PX4 error state (`e3p_index`), wind N, E only (no vertical, no gust), fixed wind noise, the drag coefficients BCOEF / MCOEF (nominal or in-flight fit), innovation gating, no kd / S_a / S_g states, no GNSS-error state. e2cm5 keeps the E2 error state (39) with the Gauss-Markov gust, vertical wind, kd consider, FOGM GNSS error, and learns sigma, T, q. Common to both: strapdown prediction and the drag specific force as a measurement. Not "plugged into PX4": no PX4 file is called; `e5x_*` is written from the equations.

Difference to v3 (e2cm3): only E5X_DYN and the three-axis accelerometer noise in Q. The law (E3G_PRE, E3G_POST), the calibration, the GNSS velocity, E3X_MEAS are the same files.

## 7. Parameters (class tags; no new numerical parameter)

| parameter | value / source | class |
|---|---|---|
| `em.strapdown` | true for e2cm5 / e0cm5 (flag) | NUMERIC (`config/p3n_flyers.m`: `fc.strap`) |
| accelerometer noise density `em.acc_nd` | `p.imu.acc.noise_density`, ICM-20689 DS-000114 | SOURCE (inherited) |
| `em.q_v` (velocity process noise, extra to acc_nd) | 0.02 m/s^2/sqrt(Hz), `config/params_default.m:260` | ASSUMPTION inherited from e3x ("drag and tilt linearisation"; in v5 the drag no longer enters the prediction, so its original reason is smaller): sensitivity RANGE not run in this ticket, **chưa có số** |
| accelerometer measurement variance `em.R_acc` | acc_nd^2/dt + acc_model_sigma^2 (+ E3G_PRE excess) | SOURCE (PX4 EKF2_DRAG_NOISE 2.5, `params_default.m:266`), inherited |
| `em.R_vel` | receiver-reported speed accuracy, P3N_FLYER_MAKE | SOURCE (inherited, v2) |
| initial wind law | nominal sigma, tau, q_wbar of E3X_MODEL | SOURCE/RANGE inherited (E3_MODEL) |
| law window and update | `e2_win`, `e2_dt`, `T_min`, floors of E1G_PARAMS | inherited, unchanged |

## 8. Files (this ticket)

New: `estimator/e5x_dyn.m`, `estimator/e5x_step.m`, `tests/test_e5x.m`, `analysis/e5x/e5x_smoke.m`, this file. Edited (each by an added branch that old flyers never take): `estimator/p3n_flyer_make.m` (em.strapdown), `estimator/p3n_flyer_step.m` (dispatch), `config/p3n_flyers.m` (cases e2cm5, e0cm5). Untouched: every other file, E0-std (tag e0-std), e3x_*, akf3_*, e3g_*, e3p_*, evaluators, criteria, `S7_calib.json`.

## 9. Smoke test plan "E2v5 smoke" (written before any flight)

Purpose: a mechanism check that e2cm5 and e0cm5 fly the mission to its end without a flip, and a first description of the horizontal velocity error and the NEES after the loss. Not a gate, no threshold, no winner is declared, no criterion is derived from it.

Seeds (dev, s3 set, `data/s3_segments.csv`; none is in the DG or DG2 gate lists `DG_dev_segments.csv`, `DG2_dev_segments.csv`, none is rejected by `s3_qc.csv`; checked by script): 92663 (light), 92713 (moderate), 92765 (strong). Octave (RNG differs from MATLAB's, `rand_stream.m`, so the loss time and noise differ from any GitHub run: numbers are not comparable with S7 tables). Flyers: e2cm5, e0cm5 (the context flyers e2cm3 / e0p_def planned here were NOT flown: one Octave flight takes 25-30 CPU-min on this machine; one e2cm3 context flight was started and killed unfinished, no number from it). Reported per flight: mission ended (entered, regained, out), flip (max true tilt in the log), |horizontal velocity error| at 10 / 20 / 45 s after t_loss (estimate - truth, from the 1 Hz record of the recording shadow of L31b/d, read after the flight), position NEES60 (P3N_EXPORT_EVAL, `nees60`, read-only), L20. n = 3: description only.

## 10. Smoke result (Octave, 6 flights, ĐÃ KIỂM CHỨNG as printed by `analysis/e5x/e5x_table.m` on the six files; description only, n = 3, no criterion, no winner)

Run: `analysis/e5x/e5x_smoke.m` (flights) then `e5x_table.m` (numbers); files in the session folder, not committed. Reference time = the final entry t_entry (the start of the final GNSS-denied pass, 514.9 / 514.9 / 515.2 s after the first loss in the three flights, the reference of the L31d tables). All 6 flights: entered 1, regained 1, out 0, max true tilt 46.2-47.1 deg (no flip). |v error| horizontal [m/s] at 10 / 20 / 45 s after t_entry; NEES of the horizontal velocity (2 dof, the flyer's own P); nees60, L20 from P3N_EXPORT_EVAL.

| seed (class) | flyer | |ev| 10 / 20 / 45 s | NEES vel 10 / 20 / 45 | nees60 | L20 [m] |
|---|---|---|---|---|---|
| 92663 (light) | e2cm5 | 0.09 / 0.54 / 1.46 | 0.06 / 0.47 / 2.39 | 2.29 | 210.8 |
| 92663 | e0cm5 | 0.12 / 0.62 / 1.59 | 0.11 / 0.54 / 2.37 | 2.35 | 173.7 |
| 92713 (moderate) | e2cm5 | 0.19 / 0.83 / 1.06 | 0.47 / 2.02 / 2.82 | 7.95 | 163.7 |
| 92713 | e0cm5 | 0.09 / 0.39 / 0.33 | 0.10 / 0.25 / 0.10 | 1.37 | 159.2 |
| 92765 (strong) | e2cm5 | 0.60 / 1.63 / 1.40 | 3.07 / 4.82 / 1.97 | 0.77 | 85.5 |
| 92765 | e0cm5 | 0.62 / 1.87 / 2.47 | 3.24 / 5.18 / 4.06 | 3.07 | 81.0 |

Reading (description): at 10 s after entry the horizontal velocity error is 0.09-0.62 m/s in all six flights, against the L31d medians of e2cm3 1.37 m/s and e0p_def 0.27 m/s at 10 s (L31d Section 3: 6 TAIL seeds of MATLAB S7 flights, in-sample, other seeds and RNG: NOT a same-seed comparison, shown as scale only). At 20 s 0.39-1.87 m/s and at 45 s 0.33-2.47 m/s. The velocity error at 45 s is larger than at 10 s in 6 of 6 flights (at 20 s versus 45 s it falls in 2 of 6). Nees60 spans 0.77-7.95 (92713 e2cm5 the highest); the reason is not checked (**chưa kiểm**). No conclusion on e2cm5 vs e0cm5 (the two disagree in sign across the three seeds) nor on e2cm5 vs e2cm3 (not flown). Next step needs the director: same-seed e2cm3 / e0p_def flights on GitHub (MATLAB RNG) to compare like with like.
