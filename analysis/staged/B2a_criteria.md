# Stage B2a criteria: which drag law do real multirotor logs support? (identification only)

Committed before any log is downloaded for B2a. B2a identifies the horizontal drag law from
public PX4 flight logs. It does **not** test the linear filter, and B1g is not designed before
B2a reports (user, 2026-11-02). B2a may conclude that the mixed law is not supported, not
identifiable, or regime-dependent; each is a reported outcome.

## Physics and measurement

For a multirotor the thrust is along the body z axis, so the horizontal body components of the
accelerometer specific force are drag / m plus bias and noise (the principle of PX4 EKF2 drag
fusion, parameters EKF2_MCOEF and EKF2_BCOEF_X/Y, calibration script
`mc_wind_estimator_tuning.py`:
a_x = −M v_x − ½ ρ v_x |v_rel| / B_x). That script assumes no wind; B2a does not, see below.

Per sample (10 Hz, accelerometer averaged over 0.1 s), body axis i ∈ {x, y}:
f_i = drag model of v_rel,b + b_i, v_rel,b = Rᵀ (v_NED − [w_N, w_E, 0]), R from
`vehicle_attitude`, v_NED from `vehicle_local_position`, f from `sensor_combined`.

| model | f_i (drag part) | drag parameters |
|---|---|---|
| **L** | −k1_i v_i | 2 |
| **Q** | −k2_i ‖v_rel‖ v_i | 2 |
| **LQ** | −k1_i v_i − k2_i ‖v_rel‖ v_i | 4 |
| **LQT** | −k1_i (a_z / ā_z) v_i − k2_i ‖v_rel‖ v_i (momentum drag ∝ thrust; a_z = vertical specific force, ā_z its mean over the log's windows) | 4 |

All k ≥ 0 (physical constraint). Nuisance parameters, identical for every model: wind
(w_N, w_E) per window, accelerometer bias (b_x, b_y) per log. Fit: least squares on the
specific-force residual, alternating (per-window wind by Gauss–Newton | drag and bias by
non-negative linear least squares) to convergence. The absolute coefficients are vehicle
specific (mass unknown, "per mass" units); only the **form** transfers to the SK8 platform.

## Wind–drag separation (why the windows)

Wind is treated as constant within a 60 s window. Drag and wind separate only if the window
contains different airspeed directions and magnitudes, so a window is **eligible** only if all
hold over it:
- in air (`vehicle_land_detected.landed == 0`), GNSS fix_type ≥ 3, eph ≤ 3 m;
- |v_down| ≤ 1 m/s, tilt ≤ 35°;
- max horizontal ground speed ≥ 4 m/s and ground-speed spread (95th − 5th percentile) ≥ 3 m/s;
- the ground-velocity direction (samples with speed ≥ 2 m/s) spans ≥ 90° (smallest arc
  containing all directions).
Windows are consecutive, non-overlapping. A log is eligible with ≥ 4 eligible windows.

## Logs (dev only)

Candidates from the Flight Review index (as P1 R5): `mav_type == "Quadrotor"`, no simulator
or HIL airframe, **≥ 240 s in AUTO_MISSION** (`flight_mode_durations`, nav_state 3; amendment 1
below); the 200 P1 survey logs excluded. Vehicles (`vehicle_uuid`) with ≥ 2 candidate logs, in the order of
`random.Random(92101)`; per vehicle up to 3 logs, earliest first. Download (≤ 300 MB, 6 s
between requests), screen, keep the window table, delete the log. Stop at **20 vehicles with
≥ 2 eligible logs** or **400 downloads**, whichever first. The screened list and the
eligibility table are committed **before any fit**. B2a vehicles are dev data: they are
excluded from any later test list (P5c).

## Evaluation

**Primary (cross-flight, same vehicle).** For each vehicle with ≥ 2 eligible logs: fit on
log A (earliest), predict log B (next) with the drag parameters fixed and the nuisance (window
wind, log bias) re-fitted on B. Score: RMSE of the horizontal specific-force residual on B
(both axes). One pair per vehicle.

Rules (n = vehicles with a pair; Wilcoxon signed-rank on log RMSE ratios, two-sided):
- **D1 model form.** gain = 1 − RMSE_LQ / min(RMSE_L, RMSE_Q). **Mixed supported** if median
  gain ≥ 5 %, p < 0.05 and ≥ 60 % of vehicles have gain > 0. Otherwise, between L and Q:
  "linear dominates" / "quadratic dominates" if the median log(RMSE_L/RMSE_Q) is < 0 / > 0
  with p < 0.05; else "undecided".
- **D2 thrust scaling.** Same rule for LQT vs LQ → "momentum drag scales with thrust".
- **D3 identifiability (fit logs, LQ).** Per axis: k1 and k2 identified if both relative
  standard errors < 0.5 and |corr(k1, k2)| < 0.95 (Gauss–Newton covariance). If fewer than
  50 % of fit logs are identified on both axes, D1 is reported as **"not identifiable from
  these logs"** whatever its numbers. Also reported: median |corr| between window winds and
  drag parameters.
- **D4 regime stability (fit logs, LQ).** Refit on the windows below / above the log's
  median airspeed; compare the predicted drag at the log's median airspeed. Stable if the two
  agree within ±25 %. If fewer than 50 % of logs are stable: **"coefficients depend on the
  flight regime"** is reported.
- **D5 transfer (reported, feeds B1g).** Share of the linear term in the drag,
  k1 / (k1 + k2 V), at V = 5 and 10 m/s, per vehicle and axis (LQ fit on log A).
- **Minimum data.** Fewer than 10 vehicles with a pair: B2a reports "insufficient data" and
  gives exact instructions for a user-flown box pattern.

**Pipeline check before real logs (T-B2a, must pass).** On synthetic logs from the same
pipeline (known L, Q, LQ truth, window winds 0–8 m/s, accelerometer noise at the ICM-20689
density, an out-and-back / circle path): the LQ fit recovers k1, k2 within 10 % (noise-free
within 1 %), and D1 picks the generating form in ≥ 9 of 10 synthetic vehicles per form.

## What B2a decides for B1g (fixed now)

| B2a outcome | B1g model |
|---|---|
| mixed supported, identifiable | drag = D1 v + D2 ‖v‖ v, both STATE with priors from D5 |
| linear / quadratic dominates | that law as the nominal, the other term as a STATE with a broad prior |
| undecided / not identifiable | both terms STATE with broad priors (range = D5 spread or the B1 cases) |
| regime-dependent (D4) | reported as a model limitation; B1g adds a drag-error process noise sized from D4 |
| D2 supported | momentum term scaled by thrust in B1g |

Report: `analysis/staged/B2a.md`, then STOP.

## Amendment 1 (2026-11-02, before any B2a log was downloaded)

A pipeline probe on 6 logs **outside the B2a pool** (vehicles with a single candidate log,
deleted after parsing, not used further) found almost every window rejected for speed
(hover / slow flight): 4 of 6 logs with 0 eligible windows, the best with 2 of 111. With the
original candidate rule (`duration_s ≥ 300`, any GNSS mode) the 400-download cap would very
likely end in "insufficient data". The candidate rule is changed to **≥ 240 s in AUTO_MISSION**
(4 windows of mission flight: legs and turns, the excitation the window rule needs); 648
vehicles have ≥ 2 such logs. Nothing else changes (window rule, thresholds, models, rules,
stopping rule, seed). The probe also confirmed a crashed / inverted log is rejected by the
tilt rule.
