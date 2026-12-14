# TI-2E criteria: why does E0's ground velocity err along track?

Committed before the analysis was run. The user asked for this step on 2026-11-13 ("làm a đi", after TI-2D).

It is a diagnosis on the existing TI-2 flights:
- no new flight;
- no estimator or statistic is changed;
- TI-2's verdict stands.

The truth is used only to split the error.

## Why

TI-2D found that the false gust floor is entirely the ground side, e_g = v_g' − v_t'. This error lies along track (body x). In calm air it grows 4× from 3 to 8 m/s.

## Hypotheses

**H5. Drag fusion.** E0 fuses the accelerometer through its own, mismatched drag model. Its weight grows with airspeed. It distorts v̂ in proportion to the vehicle's own air-velocity fluctuation, with a gain that grows with speed.

**H6. Lag.** v̂ follows the true velocity late by τ. Then e_g ≈ −τ · a, with a = dv_t'/dt the vehicle's own along-track acceleration. This is in quadrature with v_t'.

**H7. Constant gain.** Added before the analysis, from the code: E0 propagates v̂ with the accelerometer, whose scale factor and cross-axis error (drawn per run, unknown to E0, CLAUDE.md) scale the integrated motion. Then e_g ≈ s · v_t', in phase with v_t', with a gain s that does not depend on speed.

## Test (`ti2e_summary`; the TI-2 window, flights and abstention; body x)

Per flight, fit by least squares

  e_g,x = b1 · v_t,x' + b2 · a_x + residual,   with a_x = gradient of v_t,x' over time.

Readings per flight:
- in-phase share: sh_in = var(b1 v_t') / var e_g;
- quadrature share: sh_q = var(b2 a) / var e_g;
- R² = 1 − var(residual) / var e_g;
- implied lag τ = −b2.

**Decision cells:** calm at 3, 5 and 8 m/s, pooled (24 flights). Only there does the truth ground velocity equal v_t exactly. In steady wind, the yaw wobble of the mean wind is also in e_g and is in neither regressor, so the steady cells are reported only.

## Decision (fixed now; pooled medians over the calm cells)

| condition (checked in order) | verdict |
|---|---|
| R² < 0.25 | **NEITHER**: the error is not tied to the vehicle's own motion (noise-like) |
| sh_q ≥ 0.5 and median b2 < 0 | **LAG (H6)** |
| sh_in ≥ 0.5 | **GAIN-TYPE**, then split by R_b = median \|b1\| at 8 m/s ÷ median \|b1\| at 3 m/s (calm): <br>• R_b ≥ 2: **DRAG-FUSION (H5)** <br>• 0.5 ≤ R_b < 2: **CONSTANT GAIN (H7)** <br>• otherwise: **GAIN, UNDETERMINED** |
| otherwise | **MIXED** |

Also reported per cell, for all nine no-turbulence cells:
- the medians of b1, τ, sh_in, sh_q and R²;
- the residual standard deviation.

## Limits

- 8 seeds per cell.
- The log is sampled every 0.02 s. GNSS arrives at 5 Hz, so its correction steps are in the residual.
- H5 and H7 are told apart only by the speed trend of b1.
- Octave run: the flights exist only on this machine.

No fix is made here. The result and the next step go to the user.
