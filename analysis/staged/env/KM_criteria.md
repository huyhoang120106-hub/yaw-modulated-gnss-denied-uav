# KM criteria: the drag scale's uncertainty as accelerometer noise (the Schmidt channel closed)

Written 2026-12-02, before any KM flight. The user: "thế thì làm đi".

## Why (`DG_criteria.md`)

- With the truth drag, an 8 % claim more than halves L\*200 and makes the filter over-confident, in measured and synthetic strong wind alike (N-core). In light wind it does not.
- The step trace shows the cause:
  - through the drag scale's cross-covariance (the Schmidt "consider" channel), each 200 Hz accelerometer update moves the wind estimate. That is up to 0.11–0.13 m/s per second after the entry, several times the net update;
  - the accelerometer NIS is about 0.12, not 2: the residuals are not the white noise the filter assumes;
  - since the drag scale is never updated, the channel never closes.
- PX4 folds the drag-model error into one measurement noise (EKF2_DRAG_NOISE), with no consider state (`drag_fusion.cpp`, `LIT_competitors.md` §3).
- In the literature, measurement-noise adjustment is a known alternative to the Schmidt filter. Neither wins in general. The sources are not yet read in full; citations follow a full read.

## Change

`o.e1.kd_meas = 'inflate'` (`wps_ekf_step_aug`; off by default):
- the accelerometer noise becomes R + H_kd P_kd H_kd';
- H's drag-scale columns are zeroed, so the measurement no longer creates the channel;
- the dynamics path (Φ(3:4, 22:23)) and the consider block stay.

Test: `tests/test_kd_meas.m`.

## Pilot (Octave, full simulation; set `km`)

| id | segment | half width | drag | claim | compare with |
|---|---|---|---|---|---|
| K1 | 92754 strong | 60 | truth (oracle) | 8 % | A3 (1 %, Schmidt): 752 m; A4 (8 %, Schmidt): 403 m, NEES60 5.57 |
| K2 | 92754 strong | 60 | e2c's own calibration | own | e2c Schmidt: 334 m, NEES60 9.17; set 1 % (A1): 732 m |
| K3 | 92757 strong | 60 | e2c's own | own | e2c Schmidt: 297 m, NEES60 4.11; e2k1 at 60: 916 m |
| K4 | 92651 light | 20 | e2c's own | own | e2c Schmidt (cftest): 812 m, NEES60 0.68 |

## Labels (fixed now)

| label | condition |
|---|---|
| **K-fix** | K1's L\*200 ≥ 0.85 × 752 m AND NEES60 ≤ 2.1 |
| **K-far** | K2's L\*200 ≥ 0.85 × 732 m AND K3's ≥ 0.85 × 916 m (the own claim flies about as far as the set 1 %) |
| **K-honest** | NEES60 ≤ 2.1 on K2, K3 and K4 |
| **K-light** | K4's L\*200 ≥ 0.9 × 812 m (no loss in light wind) |

- All four hold → `kd_meas = 'inflate'` becomes part of ours (E2 YC). It is written into RN as a revision before RN flies, with an ablation row (Schmidt vs inflate) on the same seeds.
- Otherwise: STOP, the numbers and hypotheses to the user.

## Result (Octave, full simulation, 2026-12-02): K-honest PASS, K-light PASS, **K-fix FAIL, K-far FAIL → STOP**

| id | before (Schmidt): L\*200 / NEES60 | KM (inflate): L\*100 / L\*200 [m] | NEES60 | reference |
|---|---|---|---|---|
| K1 truth drag, 8 %, 92754 | 403 / 5.57 | 254 / 363 | 1.55 | set 1 %: 752 |
| K2 e2c own, 92754 | 334 / 9.17 | 256 / 360 | 1.42 | set 1 % (A1): 732 |
| K3 e2c own, 92757 | 297 / 4.11 | 366 / 599 | 1.05 | e2k1 at 60 m: 916 |
| K4 e2c own, 92651 light | 812 / 0.68 | 565 / 922 | 1.12 | — |

- K-fix: 363 < 0.85 × 752 (NEES 1.55 met). K-far: 360 < 622 and 599 < 779. K-honest: 1.42, 1.05, 1.12 ≤ 2.1. K-light: 922 ≥ 731.
- **The filter is now honest, but in strong wind the honest claim still flies about half as far as the set 1 %.**
- Hypotheses (not tested; no change made):
  - **H-trade:** the set 1 % flies far because its wind absorbs the drag error, which holds on a straight leg at constant speed. An honest filter does not trust that, so it loses distance on the straight leg; the gain would show only where the absorption fails (a turn back).
  - **H-dyn:** with the measurement path closed, the drag scale's uncertainty still enters the velocity dynamics (Φ(3:4, 22:23)), so the propagated velocity is trusted less. K3 = the earlier `nomeas` diagnosis (599 vs 600 m).
  - **H-corr:** the right cure keeps the honesty and the absorption: carry the calibration's joint drag–wind covariance (its least-squares covariance) into the filter, instead of building the correlation from 200 Hz residuals.
- To the user: (a) the turn-back test of the set 1 % against the honest claim first, or (b) H-corr.
