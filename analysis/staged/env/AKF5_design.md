# AKF5: the IAE and VB competitors on E2 v5's strapdown base (user 2026-12-22, "Làm IAE VB nền mới")

Status: code and unit tests only (Octave green 2026-12-22). **No flight, no evaluator or criteria change yet.**

## Why

E2 v5 (`e2cm5`) predicts the velocity from the accelerometer (`E2v5_design.md`); the IAE and VB flyers in `S7_calib_v5.json` still predict it from
the drag model (v2 base). So the S7 ratios of e2cm5 over them (in-sample 1.36 at W 20, 1.58 at W 50, `S7_v5.md`) mix the wind law with the base.
On S7 the base matters: e0cm5 (E2 v5 without its law) is itself 1.21 / 1.20 above iaer1002. The project's rule since 2026-12-14 (E2 v2) is that E2 and
every IAE / VB competitor share one base; v5 broke it. S8 is flown once, so this is fixed before S8.

## What

`estimator/akf5_step.m` = `akf3_step_v2.m` with exactly two changes, both taken from `e5x_step.m`:

| | v2 competitors (`akf3_step_v2`) | new (`akf5_step`) |
|---|---|---|
| prediction | `e3x_dyn`: drag model of (v - wind) | `e5x_dyn`: v_dot = R (f_meas - b_a) + g |
| accelerometer noise in Q(v, v) | body z axis only | all three axes |

Unchanged: the published adaptive block on R (three groups), its windows (20 and 100 epochs, epochs and seconds readings), the VB settings, the GNSS
velocity with fixed noise, the batch drag calibration on the NM window, kd as a consider state, the mission path.

| new flyer | = v2 flyer + `fc.strap` |
|---|---|
| `iaer5`, `iaert5` | `iaer2`, `iaert2` |
| `iaer1005`, `iaert1005` | `iaer1002`, `iaert1002` (N = 100) |
| `vb5`, `vbt5` | `vb2`, `vbt2` |

**Still different from E2, on purpose** (competitors as published, decision 2026-12-01; no drag-calibrated IAE / VB variants, user 2026-12-14): E2's wind law, its
noise awareness, its wide figure-eight and whole-series drag fit. The paper must say so; the clean measure of the wind law alone stays e2cm5 / e0cm5.

The accelerometer x, y sample is used twice (prediction and drag measurement), as in e2cm5 and PX4's drag fusion (`E2v5_design.md`, known limitation). For
IAE and VB this correlation also enters the residuals that adapt R; it is not corrected, and no claim is made that it is harmless.

## Tests

`tests/test_akf5.m`: equality with `e5x_step` before adaptation, the adapted R applied, 6 planted faults, configuration = v2 + strap, refusals, truth scan,
outage steps, short scripted missions through `s5_check`. `tests/test_e5x.m` O: the 19 older flyers stay bit-identical.

## Needed before these flyers can be judged (proposal, for the user)

1. S7c: 6 flyers x 600 S7 seeds = 3600 flights, tag s7; all existing flights are reused (same code, bit-identical).
2. `S78_criteria.md` amendment and evaluator version, committed BEFORE the flights: family IAE = the 8 IAE flyers (both bases), family VB = the 4 VB flyers, the
   member with the larger calibrated mean S on S7 is the opponent at S8, as today. Keeping both bases means the opponent is the stronger one, whichever base helps it.
3. A new freeze file. E2's own scale does not change (its flights and rule are the same).
