# E1a criteria: gust reading of the new estimator E1g (gate G1b)

Committed with the code before any E1a flight.
- The user chose option (b) after G1 ("làm b đi") and then the realistic design: drag scale from calibration ("lm đi", 2026-11-13; `decisions.md`).
- The gate is G1b of `E1_gates.md` (revision 2). The rule and the thresholds are G1's, unchanged.
- All flights run on the user's MATLAB R2022b.
- The draft with a learned drag scale (`E1a_draft.md`) is superseded. Its pilot is in `E1a_pilot.md`.

## Estimator E1g (bank member `e1g`; E0-std unchanged)

E0-std's 33-state filter, run from take-off on E0's sensor stream as a passive member (E0 flies, as in G1), with two changes:

| part | what E1g does | code |
|---|---|---|
| drag scale | **from calibration, held** as a consider state with its prior uncertainty (σ 0.087 for the ±15 % draw), as E0-std and PX4 (EKF2_BCOEF) | `env_member` 'e1g' |
| requirement 5: knows its own noise | per horizontal axis, an exponential average (τ 5 s) of the per-sample white variance (acc_k − acc_k−1)²/2. Its excess over the datasheet's nominal white variance is added to the accelerometer measurement noise at every step. Sensor data only. | `e1g_pre` |
| block ②, with requirement 3: gust model from the measurement | from the start of the G1 window, at each GNSS fix: the GNSS velocity is rotated with **E1g's own heading**. The accelerometer is averaged over the half-intervals around the fix, at the filter rate. **E1g's own air velocity** and bias estimate are averaged over the window; the bias enters as its window mean, so its jitter cannot reach f′ (G1 hypothesis F2). Every 10 s from t0 + 30 s, the G1 statistic (`e1g_gust`, the same arithmetic as `g1_stat`) runs on all fixes so far. Without an abstention, the gust-state process noise is set to the measured intensity (floor 0.05 m/s); with one, the last value is kept (nominal at start). Frozen from the loss on. | `e1g_post`, `e1g_gust` |

- Settings: `e1g_params`. The NUMERIC values (T_min 30 s, T_upd 10 s, τ_n 5 s, floor 0.05 m/s) are numerical choices, fixed now.
- Unit tests (`tests/test_e1g.m`):
  - `e1g_gust` equals `g1_stat` to 1e-12;
  - the white-noise estimate converges and only its excess enters R;
  - the blocks, the window, the stop at the loss and the gust update are exact.

## Flights (`e1a_cells`, `e1a_jobs`; E0 flying, closed loop, GNSS velocity logged, E1g in the bank)

- **core** (63 cells, as G1): 7 turbulent winds × path speed 3, 5, 8 m/s × `base`, `vp015`, `vp085`.
- **robust** (28 cells, 5 m/s, the 7 winds):
  - `vp280` and `sh08`, as G1;
  - **`dp15` and `dm15`**, the drag calibration off by +15 % and −15 %. These are the ends of the per-seed draw; the replacement of G2.
- **New dev seeds 92125–92132**, 8 per cell: 728 flights.

## Rule and decision (`e1a_summary`; G1's, unchanged)

- Reading: E1g's own gust intensity at the loss. That is its last update, at most 10 s before the loss, using all fixes since the window start. An abstention flag at the loss counts as an abstention.
- Per cell, over the flights that did not abstain:
  - median s_true ≥ 0.3 m/s: PASS if the median ratio is in **[0.77, 1.30]**;
  - otherwise: PASS if the median |err| ≤ **0.1 m/s**;
  - NOT MEASURABLE at ≥ 50 % abstentions;
  - NOT FLOWN if every flight is infeasible;
  - MISSING or NO READING count as FAIL.

| result | decision |
|---|---|
| no core cell FAILs, and ≤ 20 % of the flown core cells are NOT MEASURABLE | **PASS (G1b)** |
| the same, and no robust cell FAILs | **PASS and ROBUST** |
| otherwise | **FAIL** |

**References, not part of the decision:**
- the G1 statistic with E0's air velocity, on the same flights;
- the median error of the mean air velocity along body x, for E1g and for E0.

A FAIL is reported with hypotheses only. Nothing is fixed and re-run.

## Pilot (disclosed; development, not results)

Seed 92101, four flights (`E1a_pilot.md`, second section):
- dry05 base: 1.05;
- dry05 vp085: 1.03 (E0's V: 1.21);
- light vp085: 0.98;
- moderate vp085: abstained (crosswind, truth V_x 1.63 m/s).

## Limits

- E1g is passive here; the closed loop with E1g flying is G3.
- The gust correlation time stays nominal; only the intensity is measured.
- 8 seeds per cell.
- The vibration is white.
- The drag calibration error is the ±15 % draw of the earlier user decision (2026-10-13); a real calibration's error is not measured here.
