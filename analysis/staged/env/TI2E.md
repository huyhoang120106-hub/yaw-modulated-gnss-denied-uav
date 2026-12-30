# TI-2E result: why E0's ground velocity errs along track

Criteria: `TI2E_criteria.md`, committed before the analysis (b983454). Output: `TI2E_summary_output.txt`.

It reads the existing TI-2 flights (Octave). There is no new flight.

## Decision: **MIXED** (by the rule fixed before the analysis)

Pooled over the calm cells (24 flights):

| reading | value | threshold |
|---|---|---|
| R² | 0.32 | ≥ 0.25 (otherwise NEITHER) |
| quadrature share sh_q (lag) | 0.08 | ≥ 0.5 for LAG |
| in-phase share sh_in (gain) | 0.24 | ≥ 0.5 for GAIN-TYPE |
| R_b = \|b1\| at 8 vs 3 m/s | 3.77 | ≥ 2 for H5 (applied only to GAIN-TYPE) |

No single verdict holds. The pooled calm reading mixes two regimes:
- at 3 and 5 m/s, the error is small and mostly noise-like (R² 0.23–0.32);
- at 8 m/s, it is mostly a gain error.

## Per cell (medians)

| cell | b1 | τ [s] | sh_in | sh_q | R² | residual std [m/s] |
|---|---|---|---|---|---|---|
| calm 3 / 5 / 8 | −0.12 / −0.10 / **−0.45** | 0.07 / 0.14 / 0.19 | 0.23 / 0.10 / **0.58** | 0.06 / 0.13 / 0.07 | 0.32 / 0.23 / 0.66 | 0.038 / 0.051 / 0.085 |
| steady 2, 3 / 5 / 8 | −0.11 / −0.25 / **−0.50** | 0.14 / 0.20 / 0.17 | 0.11 / 0.36 / 0.44 | 0.08 / 0.16 / 0.04 | 0.29 / 0.53 / 0.52 | 0.054 / 0.061 / 0.122 |
| steady 5, 3 / 5 / 8 | **−0.38 / −0.42 / −0.52** | 0.13 / 0.14 / 0.17 | 0.51 / 0.53 / 0.56 | 0.04 / 0.04 / 0.04 | 0.55 / 0.55 / 0.61 | 0.089 / 0.100 / 0.106 |

The FAIL cells are calm 8, steady 2 at 8, and steady 5 at all speeds.

## What the numbers say (descriptive; not a verdict)

**H6 (lag) is small everywhere.** The lag share is 0.04–0.16. The implied lag is 0.07–0.20 s, which is about one GNSS interval at 5 Hz. It is not the cause of the floor.

**In the five FAIL cells, the identifiable part is a gain error.**
- b1 is −0.38 to −0.52. So E0's ground velocity follows only about half of the vehicle's own along-track velocity fluctuation.
- This explains 44–58 % of the error variance (R² 0.52–0.66).
- The gain grows with path speed (calm: −0.12 → −0.45) and with mean wind (at 3 m/s: calm −0.12, steady 5 −0.38). That is the pattern H5 predicts (drag fusion, whose weight grows with airspeed).
- **H7 does not fit.** A constant IMU scale or cross-axis error would give a speed-independent gain of a few percent, not −0.5.

**The rest is noise-like.** 34–48 % of the error variance in the FAIL cells is not tied to the vehicle's own motion. Its standard deviation is 0.085–0.12 m/s. Plausible sources are GNSS velocity noise and E0's correction steps (H1).

## Cause hypothesis (not tested; nothing fixed)

When E0 fuses drag, it treats the accelerometer's drag reading as a measurement of air velocity through its own model. It can then explain part of the vehicle's own speed fluctuation as a change in **wind** instead of in **velocity**. The wind state absorbs it, and the ground velocity v̂ is damped. The higher the airspeed, the stronger the drag fusion, and the larger the damping.

This was not checked: the wind estimate is not split here.

## What it means

- About half of the false floor comes from E0's own drag fusion damping its ground velocity.
- The rest is GNSS-level velocity noise.
- A reference for the vehicle's motion that does not go through drag fusion might remove the first part, but not the second. Whether the floor then drops below the 0.1 m/s rule is not known.
- Any change to the method needs new criteria and new seeds. The next step goes to the user.

## Limits

- 8 seeds per cell.
- Steady cells also carry the yaw wobble of the mean wind, which is in neither regressor.
- H5 is inferred from the speed trend only.
