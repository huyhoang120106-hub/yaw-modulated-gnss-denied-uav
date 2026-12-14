# TI-2VD criteria: where does motor vibration enter TI-2's gust intensity?

Committed before the analysis was run. The user asked for this step on 2026-11-13 ("làm a đi", after TI-2V). It is a one-off diagnosis: its result becomes a design requirement for the new estimator, and no further diagnosis of vibration follows.

It reads the existing flights only:
- no new flight;
- no estimator or statistic is changed;
- TI-2V's verdict (NOT ROBUST) stands.

The truth is used only to split the error.

## Why

TI-2V failed every core cell at 0.85 m/s² post-filter vibration (`TI2V.md`). The reading is 1.4–2.5× the truth, always high.

## Hypotheses (from `TI2V.md`)

- **V1. Ground side.** Vibration enters E0's ground velocity v_g between GNSS fixes. The white-noise subtraction does not cover v_g.
- **V2. Coloured accelerometer path.** Vibration leaks through b̂_a (f = acc − b̂_a) or through other slow states into f, as coloured noise that the white-noise subtraction leaves.
- **Drag-matrix scaling.** Vibration moves the mean air velocity V or the drag scale m_x, so M and J mis-scale the air side.
- **V3. Closed loop.** It is read only from the trend over winds, not decided.

## Split (`ti2vd_summary`; TI-2's window, flights and abstention)

Each TI-2V flight (5 m/s) is paired with TI-2's `base` flight of the same wind and seed. The draws are identical apart from the vibration term (`TI2V_criteria.md`). Only pairs where both flights give a reading are used.

Per flight, the TI-2D terms:
- e_g = v_g' − v_t';
- e_a = v_a' − v_t';
- 2 ŝ² = G + A_m + A_c + X (definitions in `TI2D_criteria.md`).

With turbulence, G also holds the gust, which is about the same in both flights of a pair. So each term is read as an **excess over the paired base flight**:
- D_term = term(vibration) − term(base);
- share = D_term / D_tot.

The identity residual must be ≤ 1e-9 relative over all flights, or the analysis is **INVALID**.

## Decision (fixed now; median shares pooled over the five vp085 cells)

Per term, as in TI-2D:
- share ≥ 0.5: **DOMINANT**;
- ≥ 0.25: **CONTRIBUTES**;
- < 0.1: **RULED OUT**;
- otherwise: **MINOR**.

Verdict, checked in order:

| condition | verdict |
|---|---|
| identity residual > 1e-9 | **INVALID** |
| D G share ≥ 0.5 | **GROUND SIDE (V1)** |
| D A_c share ≥ 0.5 | **COLOURED ACCELEROMETER PATH (V2)** |
| D A_m share ≥ 0.5 | **DRAG-MATRIX SCALING** |
| D X share ≥ 0.5 | **CROSS TERM** |
| otherwise | **MIXED** (terms that CONTRIBUTE are named) |

Also reported, per cell for vp015, vp085 and vp280:
- the median excess of each term, and the D G_y / D G_x ratio;
- two readings per flight, as context for the design and not for the verdict:
  - the std of the detrended b̂_a (does the bias estimate follow the vibration?);
  - the jitter of v_g, sqrt(var(diff v_g) / 2) per axis (does the ground velocity follow it?).

## Limits

- 8 seeds per cell; pairs are lost where either flight abstained.
- The pair shares the wind draws, but the vehicle's path differs slightly, so the gust part of G does not cancel exactly. That noise is visible in the vp015 cells, where the excess is small.
- Octave run: the flights exist only on this machine.

No fix is made here. The result and the next step go to the user.
