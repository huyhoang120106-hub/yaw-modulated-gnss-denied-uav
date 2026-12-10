# TI-2 criteria: drag-scale-free gust intensity, two-axis, every case in one run

Committed before any TI-2 flight. Smoke flights (set `ti2smoke`, seed 92101, which is a TI-1 seed and not a TI-2 seed) checked only that the new case types run: vib1, path speeds 3 and 8 m/s, and strong wind (that flight was infeasible for the mission and returned at once). They were not read as results.

The user agreed to this step (2026-11-13: "làm đi"). The user also asked for **every real-world case to be set in one run, not run again and again**. So a failing case is reported as a limit of the method's scope; it is not fixed and re-run.

## Why (from TI-1, `TI1.md`)

TI-1's one-axis statistic measured the airspeed fluctuation to 0.91–0.99 in five cells, but failed in two:
- **moderate (WFIP2):** 0.62, consistent with crosswind geometry (lateral fluctuation as large as longitudinal);
- **calm:** the vehicle's own ground-speed fluctuation was counted as turbulence.

TI-2 changes the statistic for both, and runs on new dev seeds 92109–92116 because the change was designed after seeing TI-1.

## The statistic (`ti2_summary`)

Estimator quantities only, over the straight cruise window (end of the speed-up + 10 s to t_loss), body frame (heading held):
- f = acc − b̂_a (E0); V = mean of E0's air-velocity estimate.
- Drag f = −M |v| v with M = diag(m_x, m_y) unknown:
  - **m_x = −mean f_x / (|V| V_x)**, from the mean, so the drag scale is not needed;
  - m_y = m_x · D2_yy / D2_xx (CB anisotropy).
- Air-velocity fluctuation v' = −J⁻¹ M⁻¹ f', with J = |V| I + V Vᵀ / |V| (two-axis linearised quadratic drag). This replaces TI-1's one axis.
- **Gust fluctuation g' = v_g' − v'.** v_g is E0's GNSS-aided ground velocity, and air = ground − wind. This removes the vehicle's own motion.
- White noise per axis n² = var(diff f) / 2, from the data. It covers sensor noise and vibration (TI-1 used the datasheet).
- s_hat = sqrt(max((var g'_x + var g'_y − tr C_n) / 2, 0)), where C_n is the noise propagated through J⁻¹ M⁻¹.
- **Abstain** (no estimate) when |V_x| < 2 m/s (`p.wind.V_min`): too little air flow along body x to scale the drag, for example a tailwind equal to the path speed.
- Truth (evaluation only): s_true = sqrt((var w_N + var w_E) / 2) of the truth wind, logged as new rows 18:19 of the GNSS-phase log.
- Prime means the least-squares line removed over the window.

## Cases: all at once (`ti2_cells`; E0 flying, closed loop, as ENV-G; 8 seeds each)

| set | winds | path speed | model | cells |
|---|---|---|---|---|
| core | calm, steady 2, steady 5, Dryden 0.2 / 0.5 / 1.0, von Kármán 0.5, light (MoTUS), moderate (WFIP2), **strong (WFIP2, rebuilt from the b0 files of all calibration/dev days)** | 3, 5, 8 m/s | base | 30 |
| robust | Dryden 0.5 / 1.0, von Kármán 0.5, light, moderate, strong | 5 m/s | **sh08** (truth drag with a linear share, not the filter's quadratic law) and **vib1** (motor vibration, `n.vib` level 1, the raw-level upper bound) | 12 |

- 336 flights in total.
- The wind direction is uniform per seed: head, tail and crosswind all occur.
- Flights that the ENV mission marks infeasible (for example strong wind against slow flight) are counted and left out, as in ENV.

## Rule per cell (fixed now)

Over the flights that did not abstain:
- if the median s_true ≥ 0.3 m/s: **PASS** if the median s_hat / s_true is in [0.77, 1.30] (±30 %, as TI-1);
- if the median s_true < 0.3 m/s (calm, steady, weak turbulence): **PASS** if the median |s_hat − s_true| ≤ 0.1 m/s.

A cell is **NOT MEASURABLE** if ≥ 50 % of its flown flights abstained. Abstaining is the correct behaviour there: the method says it cannot measure, instead of giving a wrong value.

A cell whose flights are all infeasible for the mission (strong wind against slow flight; seen in the strong smoke flight) is **NOT FLOWN**. It has no reading, is not a FAIL, and is left out of the counts.

## Decision (fixed now)

| result | verdict |
|---|---|
| no core cell FAILs, and ≤ 20 % of the flown core cells are NOT MEASURABLE | **FEASIBLE** |
| the same, and no robust cell FAILs | **FEASIBLE and ROBUST** |
| otherwise | **NOT FEASIBLE** |

In every case, the FAIL and NOT MEASURABLE lists are reported as the **scope of the method**: where it can and cannot be used. Nothing is fixed and re-run after this result. The next step (build the estimator on the measured gust intensity, or stop) goes to the user.

Also reported per cell: the IQR, the abstention count, and TI-1's one-axis ratio on the same flights.

## Limits

- 8 seeds per cell: a pilot, with no CI.
- vib1 is the raw vibration level before the autopilot low-pass, an upper bound (`wpn_params`), not a measured spectrum.
- The airframe anisotropy D2_yy / D2_xx is taken from CB. The truth's per-axis mismatch (±15 %) enters m_y.
- Synthetic turbulence and measured wind go through the ENV wind pipeline. Real flight logs come later (PLAN_v3, P5).

## Revision 1 (before any TI-2 result; the flights had just started)

A bug in `ti2_summary`, found by running it on an empty folder: a cell with no files was labelled NOT FLOWN, so an empty run read as FEASIBLE.

Fixed (code only; no threshold, rule or case changed):
- NOT FLOWN needs every file present and every flight infeasible for the mission;
- a cell with a missing file is MISSING, and one with files but no usable flight is NO READING; both count as FAIL;
- FEASIBLE needs at least one flown core cell.

## Revision 2 (after the 336 flights, before any TI-2 number was printed)

The first run of `ti2_summary` on the finished flights stopped with an error before printing anything ("operator \: nonconformant arguments", line 95). The cause: three two-row signals were built as `[row, row].'`, a 2N × 1 column, instead of `[row; row]`, a 2 × N matrix:
- the truth wind (`wt`);
- the detrended force (`Fp`);
- the ground velocity (`vg`).

With the bug, `wt(1, :)` would have been one sample. Revision 1 had been tested only on an empty folder, so the bug was not reached.

Fixed (code only: three lines; no threshold, rule, case or flight changed). No TI-2 number had been seen when this was committed.
