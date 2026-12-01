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
