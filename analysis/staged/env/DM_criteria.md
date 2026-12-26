# DM criteria: E2 v2 with the mixed-form drag calibration (development gate)

Written 2026-12-01 before any DM flight beyond the Octave pilot.

## Why

- **DC** (`DC.md`): the truth drag is 84–91 % linear at 5–10 m/s. The calibration chose the quadratic form in 125 of 150 flights, so the calibrated drag is about 0.5× the truth at 5 m/s and 0.8× at 8 m/s, in almost every flight.
- **OS** (`OS.md`): the truth drag alone lifts E2 v2's L\* by 1.44–1.58× in strong wind at W 100–200.

## E2 DM (`wpn_simulate` member `e2m`; no truth)

- E2 v2, whose drag calibration (`e1g_dragfit`) may also choose PX4's **mixed** form: linear + quadratic (EKF2_MCOEF + EKF2_BCOEF), the form 'M' already in the code.
- The choice uses the same holdout rule.
- Nothing else changes. Nothing is tuned.

## Flights (`s3_cells('e2m')`, `dm_jobs`; `env_matlab_run('dm')`)

S3's 150 segments and seeds, E2 DM only: **150 flights**, about 2.5 h.

## Reading (`env_matlab_run('summarydm')`, then `experiments/ml/dm_eval.py` on the exported CSVs)

## Rules (fixed now)

| rule | condition |
|---|---|
| **G-drag** | median calibrated / true drag at 5 and 8 m/s (x and y) in [0.85, 1.15] |
| **G-gain** | E2 DM / E2 v2 (paired HL on L\*) ≥ 1.15 with the CI lower bound > 1, in strong wind at W 100 **and** 200 |
| **G-noloss-long** | E2 DM / E2 v2 ≥ 0.97 in ≥ 10 of the 12 (class, W 20–200) points |
| **G-tail** | as V3: 5 % quantile ≥ VB(s)'s in strong wind and over all 150, at W 20 and 50 |
| **G-honest** | as V3: ρ(60) in [0.67, 1.5] in ≥ 2 of 3 classes |

**DM PASS = all five** → E2 DM replaces E2 v2 as ours.

**Then a fairness run:** the two strongest competitors (VB(s), IAE-R(s)) with the same mixed-form calibration, 300 flights. Our edge is reported against them with and without it.

**FAIL** → hypotheses only.

## Pilot (Octave; mechanics and the drag shape)

- 4 seeds (92796, 92781, 92751, 92701).
- **Checks:**
  - the flights run;
  - the mixed form is offered and chosen where it fits;
  - calibrated / true drag at 5 and 8 m/s (not judged);
  - the summaries read the files.

## Pilot result (Octave, 2026-12-01): mechanics OK, the mechanism does NOT work; DM is not sent to the user

- All 4 flights ran (1223–1577 s each).
- **The mixed form was evaluated but rejected in all 4** (its fit gave a negative coefficient: holdout RMSE Inf). The quadratic form was kept; the calibrated drag is 0.49–0.67× the truth at 5 m/s, unchanged.

## Offline refit of the stored calibration data (`experiments/p2/dc_offline_fit.m`; 19 Octave pilot flights; mechanism only)

Calibrated / true drag:

| method | median at 5 m/s | median at 8 m/s | axes within [0.8, 1.25] at 5 / 8 m/s |
|---|---|---|---|
| (a) filter's wind, L or Q (as now) | 0.53 | 0.79 | 0.00 / 0.34 |
| (b) filter's wind, mixed ≥ 0 | 0.57 | 0.80 | 0.11 / 0.45 |
| (c) free constant wind, L or Q | **1.06** | **1.05** | 0.50 / 0.61 |
| (d) free constant wind, mixed ≥ 0 | 0.85 | 0.84 | 0.47 / 0.55 |

## Reading

- **The bias comes from fitting with the filter's own wind**, not from the form alone. That wind was estimated with the nominal (quadratic) drag model, a circular fit.
- With a free wind, the median is right (1.06), but about half the flights are still off: the quadratic form with an unphysical wind (as `NM_pilot.txt` warned), or a wide linear fit.
- **Next:** a calibration that breaks the circularity robustly, designed and tested offline on these stored data before any flight.

## Offline test 2: filter's wind per fix + a fitted constant offset (`experiments/p2/dc_offset_fit.m`), 2026-12-01

**Result: fails.**

| airspeed | median calibrated / true | axes within [0.8, 1.25] |
|---|---|---|
| 5 m/s | 0.43 | 0.08 |
| 8 m/s | 0.64 | 0.18 |

The fitted offsets reach 4–11 m/s.

**Reading:** the filter's wind error from the wrong drag model is not a constant. It changes with the air-velocity vector around the figure-eight, so a constant correction cannot remove it.

**Next (user, 2026-12-01: "sao ko đo bằng cả chuỗi số online"):** estimate the drag and the wind together over the whole series. The wind is a time-varying unknown, held together by its own law (the smoothness E2 learned), not a constant and not the filter's circular estimate.

## In-simulation version of the whole-series fit (`estimator/e1g_dragfit_sm.m`, 2026-12-01): work in progress, not used by any member

- **Implementation:** analytic Jacobian (checked against a numerical one: max difference 2e-4 of entries up to 395). A fit takes 1–3 s.
- **Hook:** `e1g_post` calls it only when `cal_method = 'sm'`. The default stays `'batch'`, so no existing flyer changes.

**Planted test** (`tests/test_e1g_dragfit_sm.m`; linear truth 0.35 / 0.29 1/s; wind 6 m/s + gust σ 0.6 m/s, T 4 s; noise 0.1 m/s²): **not passed yet.**

| data | result |
|---|---|
| one 60 s loop | quadratic form with a mean wind of 13.3 m/s (truth 6); the holdout RMSEs of L / Q / M are equal (0.234–0.244), so the forms cannot be told apart |
| three loops (180 s) | the same answer from three starts (consistent), mixed form, but the linear drag 1.3–1.5× the truth and the wind 3.5 m/s (truth 6): drag and mean wind trade off |

**Reading:** in gusty wind, the calibration data identify the drag shape and the mean wind only weakly. The earlier offline median of 1.17 (8 Octave flights) does not hold on a clean planted case.

**Candidates:**
- use all figure-eight loops already flown (2–4) instead of the last one;
- add a weak prior on the mean wind from the filter's own uncertainty.

**Stopping rule (fixed now):** if the planted test cannot recover the drag within 15 % at 5 and 8 m/s on at least 8 of 10 planted seeds, the drag fix is dropped and reported as an identifiability limit.

## Planted test with heading changes in the figure-eight (2026-12-01; `experiments/p2/yc_planted_test.m`)

10 planted seeds, 3 loops; seeds within 15 % on both axes (median worst-axis error):

| | heading held | heading changes (90°, 2 cycles per loop) |
|---|---|---|
| free constant wind, 5 m/s | 1 / 10 (0.34) | 5 / 10 (0.14) |
| free constant wind, 8 m/s | 2 / 10 (0.29) | 6 / 10 (0.08) |
| whole series, 5 m/s | 0 / 10 (0.54) | 5 / 10 (0.17) |
| whole series, 8 m/s | 1 / 10 (0.45) | 6 / 10 (0.12) |

**Heading changes halve the error or better, but 5–6 of 10 is below the stopping rule's 8 of 10.**

**One last variant, declared before it is run:** a wider figure-eight (half width 20 m instead of 10, same 45 s loop: about twice the ground speed, so a wider airspeed band) with the same heading changes.
- If that also gives fewer than 8 of 10 at 5 and 8 m/s, the drag fix is dropped by the rule and reported as an identifiability limit of the calibration flight.
- No further variant is tried.
