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

## Pilot result (Octave, full simulation, 2026-12-02): **B2-honest FAIL**, B2-far met only by a hair → STOP

| segment | flyer | half width | base | calibrated / true drag (5 m/s) | claim | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|---|
| 92754 | e2c | 60 | old | 1.07 / 1.10 | 0.07 / 0.10 | 207 / 334 | 9.17 |
| 92754 | e2c | 60 | **B2** | 1.08 / 1.10 | 0.06 / 0.09 | 217 / 346 | 7.37 |
| 92757 | e2c | 60 | old | 0.99 / 0.88 | 0.04 / 0.08 | 128 / 297 | 4.11 |
| 92757 | e2c | 60 | **B2** | 0.99 / 0.88 | 0.04 / 0.07 | 144 / 299 | 3.40 |
| 92757 | e2c | 20 | old | 0.68 / 0.61 | 0.37 / 0.68 | 73 / 91 | 5.25 |
| 92757 | e2c | 20 | **B2** | 0.67 / 0.59 | 0.37 / 0.69 | 72 / 85 | 3.70 |
| 92757 | e2k1 | 20 | old | 0.68 / 0.61 | 0.01 | 589 / 991 | 0.50 |
| 92757 | e2k1 | 20 | **B2** | 0.67 / 0.59 | 0.01 | 594 / 949 | 0.45 |

- B2-honest: NEES60 7.37 and 3.40 > 2.1 → **FAIL**. B2-far: 346 ≥ 334 and 299 ≥ 297 (met, by 12 and 2 m).
- **H-form is rejected:** using the drag once (strapdown) changes almost nothing. The damage is in the drag scale's measurement path itself, which B2 keeps (F2: cutting it gave 600 m, NEES60 1.06).
- B2 stays in the code, off by default; it is not the base of the next runs.

**Hypotheses (not tested; no fix made):**
- **H-cons:** a Schmidt consider scale on the drag measurement makes the GNSS-phase wind estimate stop absorbing the calibration's error (the error is attributed to the scale, which cannot move), and the post-loss velocity, built from that wind and the nominal drag, carries the unabsorbed part. A linear consider filter would still report it; the reported spread falls short because the drag error is not one scale per axis (form M: it differs between 5 and 8 m/s, and between the axes) and the 200 Hz cross-covariance stays built for a pure scale.
- **H-law:** E2's wind law, refitted from wind samples re-made with the calibrated drag, takes part of the drag error as wind variability and widens or narrows the gust model differently with the claim.
