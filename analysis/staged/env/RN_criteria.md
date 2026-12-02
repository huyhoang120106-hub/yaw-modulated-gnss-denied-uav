# RN criteria: every flyer re-flown on the fixed base

Written 2026-12-02, before any RN flight in MATLAB. The user chose "Sửa nền cho tất cả" (`decisions.md`, 2026-12-02).

## Why

The code audit (`AUDIT_2026-12-02.md`) and the root-cause work (`KS_debug.md`) found two things:
- The shared base filter fused every 200 Hz accelerometer sample with an unsourced white model error of 0.05 m/s².
- Under measured wind, the drag-measurement error is slow and about 1 m/s². In the reduced model this made the bias up to about 600× over-confident, and PX4's own drag noise (sd 1.58 m/s²) restored consistency.

Every judged result before RN (S3 … KS / BR) used the old base and the pre-audit code. RN re-flies every flyer on the fixed base and the fixed code, once, on the dev set.

## Change

`params_default` `e.acc_model_sigma` = sqrt(2.5) m/s², PX4 `EKF2_DRAG_NOISE` default, SOURCE. The sensitivity range [0.5, 1.58] is flown later on calibration seeds. Nothing else changes.

## Flights

`s3_cells('rn')`, `rn_jobs`; `env_matlab_run('rn')`. S3's 150 dev segments × 10 flyers = **1500 flights**, about 23 h at 66 flights per hour.

| flyer | mission | role |
|---|---|---|
| e0p, iaer, iaert, vb, vbt | NM (as published) | competitors |
| e2o | NM | E2 v2, ablation base |
| e2c | YC | E2 YC, its own claimed drag uncertainty |
| e2k1, e2k8 | YC | claim 1 % / 8 % (does the claim still matter) |
| e2b1 | YC | claim 1 % + BR |

- File prefix `rn_` (the old `s3_` files stay).
- Export: `env_matlab_run('summaryrn')` writes `lh_features_rn.csv`, with distances from the final entry (`dref` 'entry').
- Evaluator: `python experiments/ml/rn_eval.py results/env/lh_features_rn.csv`. Tested on planted tables in `test_evaluators.py`.

## Rules (fixed now)

| label | condition |
|---|---|
| **SAFE(c)** | fair-stop danger ≤ 8 % at every W (LH) |
| **ALL(c)** | beats every competitor at W 100 and 200 (LH's rule: the smallest point ratio's CI lower bound > 1) |
| **DECISIVE(c)** | LH's decisive label at W 200 (≥ 2 with CI lower > 1.5) |
| **HONEST(f)** | ρ(60) in [0.67, 1.5] in ≥ 2 of 3 classes; reported for every flyer (the base fix's own check) |
| **CLAIM** | strong wind, W 100 and 200: e2k1 / e2k8 CI lower > 1 |
| **BR** | e2b1 / e2k1 ≥ 1.10 with CI lower > 1 at W 100 and 200, all and strong; a non-entry counts as a failure |

The candidates c are e2c, e2k1 and e2b1.

**Decision:**
- **OURS** = among the candidates that are SAFE and ALL, the one with the largest smallest fair ratio at W 200. It is frozen for S7 (calibration seeds 94001–94600, the range of the claimed uncertainty and of the drag noise, then S8 test).
- If no candidate is SAFE and ALL: STOP, to the user.

**Logged:**
- the ablation chain E2 v2 → E2 YC → claim 1 % → + BR, per W and in strong wind;
- every flyer's ρ(60) and own-bound danger.

## Pilot

Octave, e2k1 on the four strong segments where the old base failed worst (92754, 92755, 92757, 92758):
- the bias error at the entry and its claimed sd, against KC (old base, same code family);
- L\*200;
- NEES at 60 s.
