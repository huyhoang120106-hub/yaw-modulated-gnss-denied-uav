# B2 criteria: the strapdown base (the drag model fused once)

Written 2026-12-02, before any B2 flight. The user chose B2 ("làm b2 đi").

## Why (`CF_criteria.md`, F2)

- With the drag right (the faster figure-eight), E2 YC still flies short and is over-confident whenever its claimed drag uncertainty is about 4 % or more.
  - Example: 92754, half width 60: drag error 7–10 %, claim 7–10 %, L\*200 334 m, NEES60 9.2.
  - At about 2 % it ties or beats the set 1 %: 92758, 1152 vs 835 m.
- Cutting the drag scale's measurement path restores honesty (NEES60 1.06).
- **Hypothesis H-form:** the drag force enters twice: in the velocity dynamics (v' = g·tilt + kd·D(v_air)/m) and in the accelerometer measurement (acc = kd·D(v_air)/m + b), two uses of one quantity.
- PX4 EKF2 predicts the velocity from the IMU (strapdown) and fuses drag once, as a measurement (`drag_fusion.cpp`, `LIT_competitors.md` §3).

## Change (a base change for every flyer, as RN's drag noise)

- `estimator/ekf_sd_predict.m`: v' = g·tilt + R (I − S)(acc − b_a − e_a).
  - The accelerometer is the dynamics input. The drag model stays only in the accelerometer measurement, unchanged.
  - The velocity process noise is the accelerometer's own per-sample variance (datasheet, raised by E1G_PRE's vibration estimate) × dt².
  - The sample's correlation with the same sample in the drag measurement is not modelled, as PX4.
- Called by `wps_ekf_step_aug` (E2 family, E0 PX4-style) and `akf_ekf_step` (IAE / VB) when the member's `o.sd` is true. Off: as before.
- Cell field `sd` → `opt.env.sd` → every member of the run.
- Test: `tests/test_ekf_sd_predict.m`: the acceleration; the velocity rows of Φ against central differences over 29 states; Qv.

## Pilot (Octave, full simulation, diagnosis; set `b2p`)

| run | segment | half width | why |
|---|---|---|---|
| e2c sd | 92754 | 60 | the worst F2 case (claim 7–10 %) |
| e2c sd | 92757 | 60 | claim 4–8 % |
| e2c sd | 92757 | 20 | claim 37–68 %, drag 0.65× |
| e2k1 sd | 92757 | 20 | the set 1 % on the new base |

**Labels (fixed now; 4 flights, a diagnosis):**
- **B2-honest:** e2c sd's NEES60 ≤ 2.1 (ρ ≤ 1.5) on both width-60 flights.
- **B2-far:** e2c sd's L\*200 ≥ its old-base value on both width-60 flights (334 and 297 m).
- Both hold → B2 becomes the base of the next runs: CF and RN, written into their files as a revision before they fly.
- Otherwise: STOP, hypotheses, to the user.
