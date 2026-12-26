# DX criteria: where the honest flyer's error comes from on the segments it loses

Written 2026-12-03, before any DX evaluation. The user: "làm đi" (read the logs first, fix the right place after).

## Why (`RQ_criteria.md`, RQ2)

- The honest flyer (e2c + KM) ties the set 1 % (e2k1) on 6 of 8 strong segments, both straight and back.
- It loses badly on 92757 and 92777, already on the straight leg: Lc at W 200 592 vs 914 m and 476 vs 1029 m.
- Question: on those segments, is the error a **wind error the flyer already carries at the loss** (the hand-over
  from the calibration), or a **drift that builds up after the loss** (drag, tilt)?

## Method (no new flight; `experiments/p2/dx_rq.m`)

- Input: the 16 RQ flights (`results/env/rqQ{1..16}_*.mat`), both flyers on all 8 segments.
- The straight leg after the loss (env log, 1 Hz). Window: from the loss to the time T the flyer's error first
  reaches 100 m (W 200).
- Fit per axis on the window: e(t) = e0 + s·t + a·t²/2.
  - The linear share s·T / |e(T)|: a velocity error that is there from the start (a wind error at the loss).
  - The quadratic share a·T²/2 / |e(T)|: a drift that grows after the loss.
- Also: the flyer's wind error at the loss (env.ewl), compared with s; NEES at 60 s.

## Labels (fixed now; on the two losing segments 92757 and 92777, honest flyer)

| label | condition (both losing segments) | reading → next |
|---|---|---|
| **X-hand** | linear share ≥ 0.7, and \|ewl\| ≥ 2 × the set 1 %'s \|ewl\| on the same segment | the error is a wind error at the loss → fix the hand-over (carry the calibration's drag–wind correlation, H-corr) |
| **X-drift** | quadratic share ≥ 0.5 | the error grows after the loss → a diagnosis re-flight with the state log (`dbg_log`) to split drag / tilt / wind |
| unclear | neither | → the same diagnosis re-flight |

The tie segments (92761, 92768) are reported beside them as controls. Logging and fit only; no threshold changed after.

**Revision 1 (2026-12-03, a script bug, before any label was read):** the first run fitted from the first loss, but
the env log covers the whole relearn mission (out, back into GNSS for the calibration, out again). The window now
starts at the final entry into the denied zone (`mr.t_entry`); "at the loss" below means at that entry. The first
run's numbers are void. No threshold changed.
- `env.ewl` is logged at the first loss, not at the final entry, so it does not measure the hand-over. The X-hand
  wind condition uses the fitted error rate s at the entry instead (|s| honest ≥ 2 × |s| set 1 %), the same quantity
  (a constant velocity error from the start).

## DX result (logs of the RQ flights, revision 1 window): **unclear** → the diagnosis re-flight (DX2)

| segment | flyer | T to 100 m [s] | linear share | quadratic share | s N / E [m/s] | NEES60 |
|---|---|---|---|---|---|---|
| 92757 (loses) | set 1 % | 202 | 1.46 | 1.57 | −0.29 / 0.69 | 0.3 |
| 92757 (loses) | honest | 122 | 0.48 | 0.36 | −0.06 / 0.40 | 0.8 |
| 92777 (loses) | set 1 % | 186 | 2.63 | 3.34 | 1.39 / −0.30 | 0.1 |
| 92777 (loses) | honest | 76 | 1.29 | 1.58 | −0.35 / −1.69 | 2.6 |
| 92761 (ties) | set 1 % / honest | 165 / 168 | 0.89 / 0.85 | 0.64 / 0.65 | 0.54 / −0.13, 0.50 / −0.17 | 1.4 / 1.3 |
| 92768 (ties) | set 1 % / honest | 162 / 164 | 0.63 / 0.70 | 1.33 / 1.41 | 0.26 / 0.29, 0.31 / 0.30 | 0.2 / 0.2 |

- X-hand: 92757 linear share 0.48 < 0.7 → not met. X-drift: 92757 quadratic share 0.36 < 0.5 → not met. → **unclear**.
- Shares above 1 mean the two parts cancel: the error is not a clean polynomial (gusts), so this split is weak.
- Seen (not a label): on both losing segments the honest flyer's error grows mostly east, the wind's direction
  there (both across-wind segments), and it reaches 100 m 1.7–2.4× sooner than the set 1 %. On the tie segments the
  two flyers' errors are nearly identical.

## DX2: the diagnosis re-flight with the state log (written 2026-12-03, before any DX2 flight)

- 8 flights, set `dx`: both flyers (e2k1; e2c + KM) on 92757, 92777 (losing) and 92761, 92768 (ties); the RQ settings
  (half width 60) with the state log on (`e1over.dbg_log`, diagnosis only), straight leg only (no return trials).
- Script `experiments/p2/dx2_rq.m`: from the final entry, the flyer's ground-velocity error split into the wind error
  (estimated mean + gust − true wind) and the air-velocity error (the rest: drag, tilt, bias), each integrated from
  the entry. At t\* = the honest flyer's time to 100 m on that segment, both flyers' integrals are projected on the
  honest flyer's error direction. Also logged: the accelerometer bias error and the drag scale at the entry.

| label | condition (both losing segments) | reading → next |
|---|---|---|
| **W-wind** | honest \|Iw(t\*)\| ≥ 2 × set 1 %'s, and Iw ≥ 0.6 of the honest error at t\* | the wind estimate is the culprit → H-corr fix (carry the calibration's drag–wind correlation) |
| **W-air** | honest \|Ia(t\*)\| ≥ 2 × set 1 %'s, and Ia ≥ 0.6 of the honest error at t\* | the air velocity (drag / tilt / bias) is the culprit → split it further (bias, drag scale) |
| mixed | otherwise | reported, STOP |

### DX2 revision 1 (2026-12-03, after the 8 flights, before any label was applied)

- Validity check, run before labelling: the velocity-error integral from the 1 Hz log samples does not close on the
  position error. Δep vs ∫(v̂ − v) to the time at 100 m (N / E, m): 92757 set 1 % 94.6 / 29.4 vs 101.2 / 85.2;
  92768 set 1 % −85.5 / −58.7 vs −109.0 / −114.1. Cause seen in the trace: the true velocity swings by up to 3 m/s
  within a second (gust response), so 1 Hz samples alias. The DX2 integrals (same 1 Hz sampling) are therefore not
  used and no label is read from them.
- Fix (diagnosis only, `dbg_log`): `wpn_simulate` integrates the flying member's air-velocity and wind errors every
  step from t_loss (as ENV-H does for E0) and appends them as the last 4 rows of `env.dbg`; `dx2_rq` uses these.
- Added validity bar, fixed before the re-flight: closure |Iw + Ia − Δep|/|Δep| ≤ 0.10 for every flight at its own
  time to 100 m; otherwise the split is invalid → reported, STOP. Labels and thresholds unchanged.
- Re-flight: the same 8 flights (same seeds and settings), set `dx` again.

### DX2 rev. 1 result (re-flight, per-step integrals): **split invalid** (closure bar failed) → STOP

| segment | closure honest / set 1 % (bar ≤ 0.10) | honest Iw / Ia / error at t\* [m] | set 1 % Iw / Ia / error at t\* [m] |
|---|---|---|---|
| 92757 (loses) | 0.26 / 0.58 | 195.4 / −72.0 / 101.0 | 241.5 / −136.7 / 62.6 |
| 92777 (loses) | 0.23 / 0.34 | 101.5 / −3.8 / 101.5 | 2.8 / −15.1 / −34.8 |
| 92761 (ties) | 0.23 / 0.30 | 69.9 / 52.4 / 103.0 | 92.7 / 46.6 / 118.3 |
| 92768 (ties) | 0.56 / 0.57 | 268.3 / −114.2 / 101.9 | 163.8 / −2.0 / 107.8 |

- No flight meets the closure bar → the split is invalid, no label is read (as fixed before the re-flight).
- Revision 1's cause was wrong: the per-step integrals are within a few metres of the 1 Hz ones (92757 honest Iw
  195.4 vs 196.5), so aliasing is not why the parts miss the position error.
- Hypotheses only (not tested): (a) the measurement updates move the position estimate directly through the
  position–velocity covariance (K_p × innovation), a term that ∫(v̂ − v) does not contain; the split needs a third
  part, the summed position corrections of the updates; (b) the logged truth velocity is not the derivative of the
  logged truth position (integration scheme).
- Seen, not a label (split invalid): on 92777 the honest flyer's wind-error integral alone matches its error
  (101.5 of 101.5 m), the set 1 %'s is near zero; on 92757 both flyers' wind integrals are similar.

### DX2 revision 2 (2026-12-03, before the re-flight)

- Why: the filter's position also moves at each measurement update (K_p × innovation, through the position–velocity
  covariance), which no velocity integral contains (hypothesis (a) above). The truth integrates p with the same
  sub-step velocity (`wpn_truth_step`, semi-implicit Euler), so (b) can only be a small term.
- Change (diagnosis only, `dbg_log`): `wps_ekf_step_aug` returns the position after the prediction, after the
  accelerometer / magnetometer update and after the GNSS update (4th output rows 13:18; test `tests/test_dg_pos.m`);
  `wpn_simulate` sums the two update moves every step (last 4 rows of `env.dbg`); `dx2_rq` adds U = the position moved
  by all updates since the entry (Ug = the GNSS part, expected 0 after the entry).
- Closure bar (unchanged level): |Iw + Ia + U − Δep|/|Δep| ≤ 0.10 for every flight at its own time to 100 m;
  otherwise invalid → reported, STOP.
- Labels: W-wind and W-air as written; one label added for the new part, same form:

| label | condition (both losing segments) | reading → next |
|---|---|---|
| **W-upd** | honest \|U(t\*)\| ≥ 2 × set 1 %'s, and U ≥ 0.6 of the honest error at t\* | the accelerometer update drags the position through the p–v covariance → fix the update's cross-covariance (H-corr form) |

- More than one label met → the one with the largest share of the honest error. None → mixed, STOP.
- Re-flight: the same 8 flights (same seeds and settings), set `dx`.

### DX2 rev. 2 result (re-flight, three parts): closure **met** (≤ 1.4e-4 on all 8); labels: **mixed** → STOP

Parts at t\* (honest flyer's time to 100 m), projected on the honest flyer's error direction [m]:

| segment | t\* [s] | honest: error / Iw / Ia / U | set 1 %: error / Iw / Ia / U |
|---|---|---|---|
| 92757 (loses) | 122 | 101.0 / 195.4 / −72.0 / −24.9 | 62.6 / 241.5 / −136.7 / −44.7 |
| 92777 (loses) | 76 | 101.5 / 101.5 / −3.8 / 5.1 | −34.8 / 2.8 / −15.1 / −23.2 |
| 92761 (ties) | 168 | 103.0 / 69.9 / 52.4 / −22.8 | 118.3 / 92.7 / 46.6 / −24.5 |
| 92768 (ties) | 164 | 101.9 / 268.3 / −114.2 / −50.4 | 107.8 / 163.8 / −2.0 / −52.3 |

(Ug, the GNSS part, is |Ug| ≤ 0.2 m everywhere, as expected after the entry; U is the accelerometer update's part.)

- W-wind: 92777 met (101.5 ≥ 2 × 2.8; 101.5 ≥ 0.6 × 101.5); 92757 not (195.4 < 2 × 241.5). W-air: 92757 not
  (72.0 < 2 × 136.7). W-upd: 92757 not (24.9 < 2 × 44.7). → **mixed**.
- Seen (not a label):
  - 92777: the honest flyer's error is its wind error alone; the set 1 %'s wind error stays near zero.
  - 92757: both flyers carry a large wind error (the set 1 %'s is larger); the set 1 % loses less because its
    air-velocity and update parts cancel more of it (net −181.4 vs −96.9 m).
  - In 6 of 8 flights (all but 92761) the wind part and the air-velocity part have opposite signs; a per-part comparison is unstable
    when the parts are large and cancel (92768 ties with very different parts).
- Hypotheses only (not tested):
  - **H-corr (both losing segments):** what decides the distance is how well the wind error and the air-velocity error
    cancel, i.e. the wind–drag correlation the filter carries. The set 1 % (Schmidt consider) keeps that channel; the
    honest flyer (KM inflate) closes it, so its wind estimate is left on its own (92777) or cancels less (92757).
  - **H-chance:** 2 losing segments of 8; the 6 ties may be the typical case.

### Checks of H-corr on the DX2 rev. 2 logs (2026-12-03, existing logs, no flight; not a stage)

- The filter's own drag–wind correlation at the entry is small for both flyers: |ρ(kd, wind)| ≤ 0.23 for the set 1 %
  and ≤ 0.10 for the honest flyer (t = −1…60 s, all 4 segments); |ρ(kd, v)| ≤ 0.33 (honest). A missing correlation of
  this size cannot explain a 2× distance gap → **H-corr is not supported**; not pursued.
- The in-flight wind law at the final pass is nearly the same for both flyers (92757: σ 1.40 / 1.41 m/s, T 3.79 /
  3.67 s; 92761, 92768 likewise); on 92777 T 6.76 / 5.23 s.
- 92777, first 120 s after the entry: the true wind changes by about +1.6…1.9 N and +1.8…2.3 E m/s (unobservable
  without GNSS); the set 1 %'s wind estimate moves +0.90 N, the honest flyer's −1.62 N (both from the accelerometer
  update on the gust state, `env.dbg_inc`).
- Reading (hypothesis): no single defect separates the flyers on the losing segments; the gap is how the
  accelerometer update splits an unobservable wind change between wind and velocity, segment by segment. In RQ2 the
  honest flyer also wins on 92754, 92790 and 92761 (W200 return 264 / 198, 448 / 399, 418 / 392 m). H-chance stays open.
