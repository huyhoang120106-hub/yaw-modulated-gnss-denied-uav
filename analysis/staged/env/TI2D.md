# TI-2D result: where TI-2's false gust floor comes from

Criteria: `TI2D_criteria.md`, committed before the analysis (3ba10cb). Output: `TI2D_summary_output.txt`.

The analysis reads the existing TI-2 flights (Octave), with no new flight. Its identity check is **VALID**: the largest residual is 9.3e-14 relative, against a limit of 1e-9.

## Attribution (5 FAIL cells, 38 flights pooled)

| term | median share of 2 ŝ² | verdict |
|---|---|---|
| G, ground side (E0's ground velocity against the truth) | **1.00** | **DOMINANT** |
| A_m, drag-matrix mismatch (H2) | 0.00 | RULED OUT |
| A_c, coloured noise in the accelerometer path (H3) | 0.00 | RULED OUT |
| X, cross term | −0.01 | RULED OUT |

**The accelerometer side is clean.** The air-velocity fluctuation v_a' = −J⁻¹M⁻¹f', computed without the drag scale, matches the truth air-velocity fluctuation. Its error, beyond the white noise that TI-2 already removes, is under 1 % of the floor in every cell. The whole false floor comes from **E0's GNSS-aided ground velocity v_g**: its fluctuation does not match the vehicle's true ground-velocity fluctuation.

## Ground side: H1 against H4, **MIXED / UNDETERMINED** by the fixed rule

| reading | value | H1 (noise) predicts | H4 (heading) predicts |
|---|---|---|---|
| R_y = across / along (FAIL cells) | **0.26** | about 1 | ≥ 3 |
| R_v = calm G at 8 vs 3 m/s | **4.15** | about 1 | ≥ 2 |

Neither hypothesis fits:
- **H1 does not fit.** The ground-side error is not isotropic and not speed-independent, so it is not plain GNSS velocity noise.
- **H4 does not fit.** The error is **along track** (body x), not across. It is strongest in calm air at 8 m/s, where R_y = 0.10 and there is no wind for a yaw wobble to rotate.

What the data shows:
- The error lies along track.
- It grows with path speed. In calm air, G is 0.0056, 0.0071 and 0.0233 m²/s² at 3, 5 and 8 m/s.
- It grows with mean wind. Steady 5 adds 0.022–0.029 m²/s² over calm at every speed.
- In steady wind it becomes closer to isotropic (R_y 0.58–0.75). This is consistent with a yaw-wobble part on top, but that part is not the main one.

Per cell (median):

| cell | ŝ [m/s] | G [m²/s²] | R_y |
|---|---|---|---|
| calm 3 / 5 / 8 | 0.046 / 0.054 / 0.111 | 0.0056 / 0.0071 / 0.0233 | 1.05 / 0.52 / 0.10 |
| steady 2, 3 / 5 / 8 | 0.061 / 0.083 / 0.131 | 0.0078 / 0.0134 / 0.0352 | 0.83 / 0.42 / 0.14 |
| steady 5, 3 / 5 / 8 | 0.121 / 0.132 / 0.152 | 0.0309 / 0.0358 / 0.0455 | 0.75 / 0.66 / 0.58 |

## New cause hypotheses for the ground side (from this result; not tested; nothing fixed)

- **H5. E0's drag fusion.** E0 fuses the accelerometer as a measurement of air velocity, through its own drag model with a mismatched D2 and drag scale. That fusion acts mostly along body x, and its weight grows with airspeed, because the drag sensitivity 2k|V| grows. So it can pull v̂ along track by an amount that grows with speed and with headwind.
- **H6. Lag of the GNSS-aided velocity.** The vehicle's own along-track speed changes as the controller holds the path; the controller works harder at higher speed and in headwind. A lag of v̂ behind the true velocity, from the GNSS update rate and filter smoothing, shows as an along-track error proportional to that acceleration. The accelerometer-derived v_a' has no lag.

H5 and H6 can be told apart without new flights in principle, for example by the coherence or time lag between e_g,x and the along-track acceleration. That is a new step and goes to the user.

## What it means for the method

- The drag-scale-free part (the accelerometer through M and J) works.
- The weak link is the ground-velocity reference used to remove the vehicle's own motion.
- Any fix (another reference for the vehicle's motion, or E0's velocity without drag fusion) is a change to the method. It needs new criteria and new seeds. It is not made here.

## Limits

- 8 seeds per cell.
- No heading in the log.
- The split is only valid where the truth gust is 0.
- R_y pools head, tail and crosswind seeds.
