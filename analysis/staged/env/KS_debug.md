# KS anomaly: root-cause investigation (2026-12-01 to 02)

Anomaly (`KS.md`): a larger claimed drag-scale uncertainty makes E2 MORE over-confident (strong wind ρ(60) 0.78 at 1 %, 5.55 at 8 %), the opposite of what a correct consider (Schmidt) filter does.

Method:
- controlled Octave flights on one median strong-wind segment (seed 92781, YC mission);
- diagnosis-only logs and switches, all off by default:
  - `dbg_log`: states, covariance and truth after the first loss;
  - `dbg_bias_truth`: oracle, the bias set to the truth at the calibration;
  - `dbg_kdpath`: cut the drag-scale path in the dynamics or the measurement;
  - the per-update wind increment trace;
- `e1over`: diagnosis-only settings override;
- reduced 1-D / 2-D Schmidt models in Python, with the truth following the filter's model.

Octave reproduces the mechanics, not MATLAB's exact numbers.
Scripts: `scratchpad/dbg/*.m`, `reduced*.py` (session scratchpad).

## Eliminated

| hypothesis | test | result |
|---|---|---|
| the drag scale kd is updated and wanders | kd log after the loss | kd = 1 throughout (min = max): a consider state, as designed |
| the noise adaptation uses P | `e1g_pre` | uses raw sample differences only |
| P(kd) overwritten somewhere | every P assignment | only at the calibration (and the oracles) |
| wrong Kalman update | `update` in `wps_ekf_step_aug` | Joseph form, valid for the masked gain |
| wrong Jacobians | H w.r.t. v, mean wind, gust, heading, kd; Phi w.r.t. v, wind, kd | all checked by hand: correct |
| the drag error or the bias error drives it | truth drag + truth bias (oracle), claim 8 % | still drifts: v / wind errors 15.6 m/s at 30 s, NEES 162 |
| inherent to a Schmidt filter | reduced 1-D and 2-D models (heading swings ±90°, quadratic drag, per-axis kd, an unmodelled 3 % scale error) | consistent at 1 % and 8 % (NEES ≈ dimension); the claim has almost no effect, because kd in the dynamics and in the accelerometer cancel |

## Localised

1. **The drag-scale path in the accelerometer MEASUREMENT is the culprit.**
   - With truth drag + truth bias at 8 %, cutting it (kd only in the dynamics) removes the drift. Position error is 36 / 89 / 141 m at 30 / 60 / 200 s, NEES 4.3 / 5.2 / 0.7.
   - Cutting the dynamics path instead keeps the drift.
2. **Mechanism (traced per update):**
   - With the 8 % claim, while GNSS is still there (t 290–425 s after the first loss), the accelerometer update keeps feeding the **gust** state: +19 to +35 m/s per 30–40 s window on the east axis, against +7 to +12 at 1 %.
   - The prediction decays the gust by the same amount.
   - The **mean** wind gets nothing or slightly negative from the accelerometer (−0.7 to −2.9 per window), against +0.6 to +1.7 at 1 %.
   - So the slowly changing wind is carried by the gust state (up to 7.8 m/s, a 9σ value of its own law σ = 0.88). The mean wind slides away (east 10.5 → 1.8 m/s against a true ~14). The sum stays right while GNSS is there.
   - At the loss the gust decays (T ≈ 5 s), the wind estimate loses ~8 m/s, and the vehicle drifts ~15 m/s.
3. **Reading (hypothesis on why):**
   - With a large drag-scale consider variance in the measurement, the filter attributes a constant offset of the drag-implied wind to the (never-updated) drag scale.
   - Its mean-wind error becomes locked to kd: the gain from the accelerometer to the mean wind collapses, and every wind change is routed into the gust.
   - The reduced models do not show it. Differences still untested: GNSS position (not velocity) with its error states, the real wind's slow drift, the other consider states (accelerometer scale / cross-axis) also proportional to the drag.

## A second, separate defect (real, not the anomaly's cause)

**Stale accelerometer bias after the drag calibration.**
- Before the calibration the filter flies the nominal drag (±15 % on purpose) and treats it as near exact. In strong wind the drag misfit (~0.5–1 m/s²) is absorbed into the bias state:
  - filter bias −1.14 / −0.53 at the first loss;
  - truth −0.26 / −0.32;
  - claimed sd 0.07, so 13σ off.
- The calibration replaces the drag model but leaves the bias state and its tiny covariance. The fit's own bias estimate (`cal.b` = −0.54 / −0.20, much closer) is discarded.
- Effect: an air-velocity error of ~2.5 m/s after the loss (air NEES 40–200).
- Setting the bias to the truth does not remove the drift above (so it is not the anomaly's cause), but it is a defect of the calibration step.

## Consequence for the KS / YD reading

**Update 2026-12-02 (KC.md):** on 8 more strong segments, the gust routing appears in only 2 of 8 at 8 %. The statement below holds for seed 92781, not in general. The stale-bias defect is general (7 of 8).


- The "smaller claim flies farther" effect is mostly the claim limiting this structural flaw, not "honest uncertainty costs".
- The mechanism must not be written as such in the paper.
- On this one segment, the measurement-path-free variant at 8 % (truth drag and bias) flew better than every claim. Unverified beyond one seed.

## Next (to the user)

1. Confirm on more segments (Octave batch or MATLAB):
   - standard vs measurement-path-free;
   - claims 1 % / 8 %;
   - calibrated drag, no oracles.
2. Then a fix chosen by pre-registered criteria. Candidates:
   - F1: drag uncertainty in the dynamics only;
   - F2: drag uncertainty as white accelerometer noise (PX4's EKF2_DRAG_NOISE style), not a constant consider state;
   - plus the calibration fix: bias re-initialised from `cal.b` with an honest covariance.

## Reduced model built up toward the full filter (2026-12-02; `ks_reduced_model.py`)

The truth follows the filter's own model. Eight seeds per row. Mean NEES (2-dof, expected ~2):

| structure | claim | mean wind | bias | velocity 30 s after the loss |
|---|---|---|---|---|
| GNSS velocity | 1 % / 8 % | 2.07 / 1.98 | – | 1.34 / 1.35 |
| GNSS position (with its Gauss-Markov error) | 1 / 8 | 2.12 / 2.16 | – | 1.60 / 1.60 |
| + tilt states | 1 / 8 | 2.09 / 2.24 | – | 2.02 / 2.02 |
| + accelerometer bias | 1 / 8 | 2.98 / 2.80 | 2.95 / 2.87 | 2.04 / 1.96 |
| + accelerometer scale consider (∝ drag) | 1 / 8 | 2.48 / 2.45 | **5.22 / 5.34** | 1.37 / 1.20 |

**Reading:**
- No structural part of the filter, alone, reproduces the full filter's failure: NEES of hundreds, the gust routing, and the claim effect.
- The scale consider states make the bias 2.6× over-confident. That is moderate and the same at both claims.
- The structure and the Schmidt update are consistent when the truth matches the model.
- **So the full filter's gross over-confidence needs a mismatch between the truth and the model** (hypotheses, untested):
  - the real wind, which is not a random walk plus Gauss-Markov;
  - the coloured vibration fused at every sample (finding 4 of the estimator review, the known V2 limitation);
  - the drag form after the calibration (L / M against a quadratic truth);
  - the closed loop on the estimate.
- Next test: add these mismatches one at a time to the reduced model (the real wind from `data/s3_wind.mat` first).

## Mismatch 1: the measured wind (2026-12-02; reduced model, 8 strong S3 segments)

Structure: position GNSS + tilt + bias. The filter is given the law (σ, T, q) fitted to the segment's own GNSS-phase wind, the best a learned law can do. Mean NEES (2-dof):

| wind | claim | total wind at the loss | bias | velocity 30 s after |
|---|---|---|---|---|
| the model's (RW + GM) | 1 % / 8 % | 1.04 / 0.96 | 2.95 / 2.87 | 2.04 / 1.96 |
| **measured** | 1 % | 4.89 (median 1.50) | **27.6** | 3.51 |
| **measured** | 8 % | 5.05 (median 2.32) | **12.1** | 3.53 |

**Reading:**
- The measured wind alone makes the bias 5–10× over-confident, and the velocity about 1.8×.
- It is a large part of the gap, but not the hundreds seen in the full filter.
- The next mismatch tested is the real vibration replayed at 200 Hz.

## Mismatch 2: the update rate and the real vibration (2026-12-02; reduced model, 6 strong segments, 200 Hz as the full filter)

Measured wind, claim 1 %, position GNSS + tilt + bias. Mean NEES:

| vibration | total wind at the loss | bias | velocity 30 s after |
|---|---|---|---|
| none (white sd 0.1) | 18.2 | **594** (median 305) | 1.97 |
| real, replayed (6 mid vehicles; R from the white estimate, as E1G_PRE) | 2.14 | 6.75 | 1.89 |

**Reading (hypothesis, strongly supported):**
- At the IMU rate with a small white R, the measured wind makes the bias hundreds of times over-confident. At 50 Hz it was 28×.
- The real vibration *reduces* it, because it raises R.
- The dominant drag-measurement error is not white. It is slow and correlated: the real wind beyond the RW + GM model and the drag-form mismatch. The filter fuses 200 such samples a second as independent information.

**This matches the project's own record:**
- stage 1c left "the 20 Hz turbulence (not modelled, F1 dropped) and a residual of about ×2 that was not identified" behind E0-std's tilt over-confidence;
- the filter's accelerometer R per 200 Hz sample is the datasheet white noise plus `acc_model_sigma` = 0.05 m/s². That value is tagged ASSUMPTION, without a source, and modelled as white;
- PX4 EKF2 uses `EKF2_DRAG_NOISE` = 2.5 (m/s²)² by default (sd 1.58 m/s²).

## The drag-measurement noise loosened (reduced model, measured wind, 200 Hz, 6 strong segments, claim 1 %)

| accelerometer R per sample (sd) | NEES total wind | NEES bias | NEES velocity 30 s | position error 30 s after (median) | position NEES |
|---|---|---|---|---|---|
| 0.10 m/s² (about the current base) | 18.2 | 594 | 1.97 | 23.9 m | 1.79 |
| 0.50 | 9.10 | 3.72 | 1.29 | **17.5 m** | 1.14 |
| 1.58 (PX4 `EKF2_DRAG_NOISE` default) | 5.77 | **2.04** | 1.27 | 23.8 m | 1.03 |

**Reading (reduced model, hypothesis for the full filter):**
- Loosening the drag-measurement noise restores the bias's consistency.
- At 0.5 m/s² it also flies more accurately.
- The wind split stays over-confident, which is the remaining model mismatch.
- **Proposed fix (a method and base-filter change; the user decides):** replace the unsourced `acc_model_sigma` = 0.05 (white) with a sourced value: PX4's drag-noise default, as a RANGE with 0.5 and 1.58 m/s². Apply it to the shared base, so every flyer uses it and E0-PX4 becomes truly PX4-like. Pre-register it, then re-fly everything in one MATLAB batch.
