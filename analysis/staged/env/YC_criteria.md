# YC criteria: the drag fixed by a better calibration flight (development gate, two phases)

Written 2026-12-01 before any YC flight beyond the Octave pilot.

## Why

- **The calibrated drag is wrong** (`DC.md`): about 0.5× the truth at 5 m/s. The cause is structural: the calibration figure-eight holds the heading, so the accelerometer bias and the wind are confounded, and the fit has to borrow the filter's own wind (circular).
- **The user chose heading changes during the calibration figure-eight** (decisions.md 2026-12-01).
- **Planted test** (`DM_criteria.md`, stopping rule 8 of 10):
  - heading changes alone: 5–6 of 10;
  - the declared last variant: a figure-eight of half width 20 m (instead of 10) with heading changes and the whole-series fit (`e1g_dragfit_sm`) gives **9 of 10** at 5 and 8 m/s (median error 5–9 %).

## The YC mission and E2 YC (no truth)

**Mission, after the return only, with GNSS available:**
- the calibration figure-eight has half width 20 m;
- the heading changes by ±90°, 2 cycles per loop (the designed manoeuvre, params_default q.traj);
- the drag is calibrated on all loops (2–4, the existing settling rule).
- Normal flight is unchanged.

**E2 YC (`e2c`):** E2 v2 whose drag calibration is the whole-series fit:
- the wind is a per-2 s unknown held by E2's own law;
- the data are weighed by the filter's own accelerometer noise estimate;
- forms L, Q, mixed, by holdout.

## Phase 1: does it work for ours? (`yc_jobs`; `env_matlab_run('yc')`; 150 flights, about 2.5–3 h)

Reading: `env_matlab_run('summaryyc')`, then `python experiments/ml/dm_eval.py results/env/lh_features.csv results/env/dc_drag_e2c.csv e2c`.

**Rules, fixed now (as DM's):**

| rule | condition |
|---|---|
| **G-drag** | median calibrated / true drag at 5 and 8 m/s (x, y) in [0.85, 1.15] |
| **G-gain** | E2 YC / E2 v2 ≥ 1.15 with the CI lower bound > 1, in strong wind at W 100 and 200 |
| **G-noloss-long** | ≥ 0.97 in ≥ 10 of 12 (class, W) points |
| **G-tail** | 5 % quantile ≥ VB(s)'s, in strong wind and over all, at W 20 / 50 |
| **G-honest** | ρ(60) in [0.67, 1.5] in ≥ 2 of 3 classes |

**Phase 1 PASS = all five.**

Note: in phase 1 the competitors are read from S3's files (old mission). Phase 1 answers only "does the fix work for ours", not the claim.

## Phase 2: fairness (only if phase 1 passes; criteria written then)

Every compared flyer on the YC mission (the same flight data):
- E2 v2 with its old calibration, to separate the mission from the fit;
- VB(s) and IAE-R(s) with their own calibration;
- VB(s) and IAE-R(s) with the whole-series fit too.

The claim is E2 YC against the best of these.

## Pilot (Octave; mechanics and drag shape)

4 seeds. Checks:
- the heading changes in the figure-eight and stays fixed elsewhere;
- the calibration uses all loops;
- the whole-series fit is taken (not the fallback);
- calibrated / true drag at 5 and 8 m/s (not judged);
- the summaries read the files.

## Pilot result (Octave, 2026-12-01; mechanics and drag shape, not judged)

- The first run failed at the calibration: the filter's noise estimate is per axis (2×1) and the fit took a scalar. It was fixed with per-axis weighting; the Jacobian was rechecked and the planted test reproduced (9 of 10 at 5 and 8 m/s).
- **Rerun: all 4 flights ran (2036–2156 s each in Octave, about 1.6× E2 v2's) and entered the final pass.**
- **Mechanics:**
  - in the calibration window the heading spans 180° (it changes);
  - the window covers all loops (525–975 fixes, 105–195 s);
  - the whole-series fit was taken (three holdout RMSEs; forms L or mixed; the quadratic form no longer chosen).
- **Calibrated / true drag (dc_export):**

  | airspeed | range |
  |---|---|
  | 5 m/s | 0.996–1.22 |
  | 8 m/s | 0.990–1.19 |

  E2 v2 on the same seeds: 0.27–0.64 at 5 m/s.
- `v3_summary(od, 'e2c')` reads the files.
