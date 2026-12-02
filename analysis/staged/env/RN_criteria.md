# RN criteria: every flyer re-flown on the fixed base

Written 2026-12-02, before any RN flight in MATLAB. The user chose "Sửa nền cho tất cả" (`decisions.md`, 2026-12-02).

## Why

The code audit (`AUDIT_2026-12-02.md`) and the root-cause work (`KS_debug.md`) found two things:
- The shared base filter fused every 200 Hz accelerometer sample with an unsourced white model error of 0.05 m/s².
- Under measured wind, the drag-measurement error is slow and about 1 m/s². In the reduced model this made the bias up to about 600× over-confident, and PX4's own drag noise (sd 1.58 m/s²) restored consistency.

Every judged result before RN (S3 … KS / BR) used the old base and the pre-audit code. RN re-flies every flyer on the fixed base and the fixed code, once, on the dev set.

## Change

`params_default` `e.acc_model_sigma` = sqrt(2.5) m/s², PX4 `EKF2_DRAG_NOISE` default, SOURCE. Nothing else changes. The value is not taken as settled: the sweep below flies a series of values first, and S7 chooses on calibration seeds.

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

## Sweep (revision 1, 2026-12-02, before any RN flight)

The user: "đừng fix 1 con số cố định, chạy theo chuỗi tham số rồi mới quyết định". RN's main run uses one value; the sweep flies the curve around it, on the same 150 dev segments and seeds. Nothing is chosen on dev seeds: the sweep shows whether the result depends on the value, and gives the range S7 chooses from on calibration seeds (94001–94600).

**(a) Drag-measurement noise** (the base filter's white model error per 200 Hz sample, for every member of the run):
- values 0.05 (the old base), 0.25, 0.5, 1.0, 2.5 m/s² (`rns_values.m`), plus RN's main 1.58 (PX4);
- flyers e2k1 (ours, claim 1 %, YC) and vbt (VB(s), NM). 5 × 2 × 150 = 1500 flights;
- mechanism: cell field `ram_sd` → `opt.env.ram_sd` → each member's `ob.Ram(1:2,1:2)` = datasheet + ram_sd², set before the member starts (pre-loss and post-loss; E1g's vibration estimate is added on top as before; VB's adaptive R starts from it);
- files `rn005_* … rn250_*`; export `env_matlab_run('summaryrns')` → `lh_features_rn005.csv … rn250.csv`.

**(b) Claimed drag uncertainty** on the main base: e2cf (2 %) and e2k4 (4 %) added to RN's e2k1 (1 %), e2k8 (8 %) and e2c (own). 2 × 150 = 300 flights, prefix `rn_`.

Jobs `rns_jobs.m`, `env_matlab_run('rns')`: 1800 flights, about 27 h, after RN's main run.

Evaluator `python experiments/ml/rn_sweep_eval.py results/env/lh_features_rn.csv results/env` (planted test in `test_evaluators.py`). Logged per value: e2k1 / vbt fair ratio (all, strong) with CI, median L\*, fair and own-bound danger, ρ(60) per class, at W 20–200. Per claim: ρ(60), paired HL against e2k1 in strong wind.

| label | condition (fixed now) |
|---|---|
| **ROBUST** | e2k1 / vbt fair ratio CI lower > 1 at W 100 and 200 at every value of (a) (6 values) |
| **BAND** | the values of (a) where e2k1 is HONEST (as above) and its fair danger ≤ 8 % at every W |
| **ADMIT** | the claims of (b) that are HONEST |

S7 chooses the drag noise within BAND and the claim within ADMIT, on calibration seeds. If ROBUST is false, the paper states the range where the edge holds; nothing is re-tuned on dev seeds. If BAND is empty: STOP, to the user.
