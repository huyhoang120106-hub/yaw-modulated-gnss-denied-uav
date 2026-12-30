# DR criteria: realistic drag (truth law per seed, E1g calibrates its own drag)

Committed with the code before any DR flight. The user asked for this step on 2026-11-14 ("làm đi"). It covers consistency checks 1–3 of `PLAN_v4.md` Section 4c, approved on 2026-11-14 (`decisions.md`). It comes before G3, so that the comparison runs on a realistic drag law.

## What changes

**Truth drag law per seed** (model `tdb2a`, `wpn_simulate` opt.truth_drag_draw):
- The CB magnitude is split into a linear part and a quadratic part, as in B1g / sh08.
- The **linear share at 10 m/s is drawn per seed and per axis, uniform in [0.68, 0.98]**: B2a D5, the interquartile range for the x axis at 10 m/s. B2a gives no y range, so x is used for both axes.
- The draw comes after all other draws, so the other quantities of a flight are unchanged.

**E1g calibrates its drag** (`e1g_dragfit`, cond field `e1cal`). This is the same method as for real logs (`PLAN_v4.md` 4c):
- **Data:** the GNSS-phase figure-eight and its heading cycles, from t = 5 s to the start of the gust window (t0 = 65 s, about 300 fixes). At each fix: the GNSS velocity (NED), E1g's heading, and the accelerometer block mean.
- **Fit:** batch least squares, A_i = −c_i h_i(v) + b_i, with v = R(ψ)ᵀ(u − w), a constant mean wind w and a bias b.
  - Two forms are tried: h = v (L, linear) and h = |v| v (Q, quadratic).
  - **Form choice:** fit on alternating 5 s chunks and test on the others (holdout RMSE, both ways); the lower one is kept. This gives one identifiable effective form, as B2a found.
  - **Uncertainty:** half the difference of the two half-fits, relative, with a floor of 0.02.
- **Use:**
  - E1g's drag model becomes the calibrated form, with c × its mass;
  - the drag-scale consider states restart at 1 with that uncertainty;
  - the gust statistic uses the calibrated form's Jacobian (`e1g_gust`, g.D1 / g.D2), still drag-scale free through the mean of f;
  - the controller's drag feed-forward uses E1g's model when E1g flies.
- **Unit tests** (`tests/test_e1g_dragfit.m`):
  - mixed law, linear-dominated: form L, drag at cruise within 3 %, wind within 0.1 m/s;
  - pure quadratic law: form Q, coefficient within 1 %;
  - too few fixes: not calibrated.

Everything else as G1c: E1g flies (main `e1g`), lag-1 statistic, noise-aware R, GNSS velocity logged.

## Flights (`dr_cells`, `dr_jobs`)

- **Core (63 cells):** 7 turbulent winds × path speed 3, 5, 8 m/s × vibration 0.15 / 0.85 / 2.2 m/s², all with the per-seed truth law (`tdb2a+vpXXX`).
- **Seeds:** the last dev seeds never flown, 92184–92190 and 92199, 8 per cell: **504 flights**, on the user's MATLAB.

## Decision (`dr_summary`; fixed now)

**Part 1, calibration (consistency check 1).** Per flown flight, e_cal = the calibrated drag at the truth mean air velocity of the gust window, along the air flow, relative to the truth drag, minus 1 (evaluation only).

| result | decision |
|---|---|
| p90 \|e_cal\| ≤ 0.15 | **CONSISTENT** with the ±15 % used so far |
| otherwise | **LARGER**: the measured e_cal distribution replaces ±15 % in G3, the 3D stages and the safety map |

Also reported:
- the share of flights not calibrated;
- the share with form L;
- the 2σ coverage of the calibration's own uncertainty;
- |e_cal| per vibration level.

**Part 2, gust measurement with the calibrated form (G1's rule, unchanged).**
- Per-cell rule: ratio band [0.77, 1.30]; |err| ≤ 0.1 m/s below s_true 0.3 m/s; NOT MEASURABLE at ≥ 50 % abstentions.
- **PASS** if no core cell FAILs and ≤ 20 % of the flown core cells are NOT MEASURABLE.
- The cell dry02 / 3 m/s / 2.2 m/s² (G1c's corner, accepted as a limit of use by the user on 2026-11-14) is printed but **left out of the decision**. This is stated now, before any DR flight.

A FAIL is reported with hypotheses only.

## Pilot (disclosed; pilot seeds 92101–92102, vp220, 5 m/s; not DR seeds; `DR_pilot.txt`)

| | values |
|---|---|
| calibration | ok in 8 of 8; form L in 7 of 8; e_cal −0.30 … +0.12 (four of eight within ±0.11); own σ 0.02–0.13 |
| gust ratio | 0.81–1.29 (one moderate crosswind seed abstained) |

## Limits

- The calibration window is the figure-eight of the same flight, at low ground speed (≤ 2.8 m/s). Real practice calibrates on a dedicated flight, which can include cruise speeds. Extrapolating to cruise air speed is part of what e_cal measures.
- The calibration's own σ may be optimistic; its coverage is reported.
- In the L form, E1g's drag-scale consider states do not act, because they scale D2 only. The calibration uncertainty then does not enter E1g's covariance. That matters for G4 and is noted for it.
- 8 seeds per cell.
