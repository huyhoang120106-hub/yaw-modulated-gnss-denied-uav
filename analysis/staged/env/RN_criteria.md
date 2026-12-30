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
| e2k1, e2k8 | YC | set claim 1 % / 8 %: reference points only, never ours |
| e2bc | YC | E2 YC + BR (own claim, bias re-initialised from the calibration) |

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
| **CLAIM** | strong wind, W 100 and 200: e2k1 / e2k8 CI lower > 1 (logged) |
| **OWN-SHORT** | strong wind, W 100 and 200: e2k1 / e2c CI lower > 1 — a set 1 % beats the filter's own claim, so the own claim is wrong; the fix goes into how it is estimated, never a set value |
| **BR** | e2bc / e2c ≥ 1.10 with CI lower > 1 at W 100 and 200, all and strong; a non-entry counts as a failure |

The candidates c are e2c and e2bc: only flyers with no value set by us (revision 2).

**Decision:**
- **OURS** = among the candidates that are SAFE and ALL, the one with the largest smallest fair ratio at W 200. It is frozen for S7 (calibration seeds 94001–94600, the range of the claimed uncertainty and of the drag noise, then S8 test).
- If no candidate is SAFE and ALL: STOP, to the user.

**Logged:**
- the ablation chain E2 v2 → E2 YC → + BR, per W and in strong wind, with the set claims 1 % / 8 % as reference points;
- every flyer's ρ(60) and own-bound danger.

## Pilot

Octave, e2k1 on the four strong segments where the old base failed worst (92754, 92755, 92757, 92758):
- the bias error at the entry and its claimed sd, against KC (old base, same code family);
- L\*200;
- NEES at 60 s.

**Pilot result (Octave, 2026-12-02; e2k1, the same code, old base = KC's `kcs1`, new base = `rnpilot`; diagnosis, not judged).**
Bias at the entry: error (estimate − truth), the sd the filter claims, its NEES (2 dof, median 1.39); L\* from the entry; NEES 60 s after.

| seed | base | bias error x / y [m/s²] | claimed sd x / y | bias NEES | L\*100 / L\*200 [m] | NEES60 | accelerometer R at the loss [(m/s²)²] |
|---|---|---|---|---|---|---|---|
| 92754 | old | −1.10 / 0.70 | 0.025 / 0.021 | 3056 | 149 / 235 | 413 | 0.006 / 0.003 |
| 92754 | new | −0.08 / 0.17 | 0.061 / 0.048 | 12.9 | 348 / 708 | 1.77 | 2.5 / 2.5 |
| 92755 | old | 0.42 / 0.08 | 0.053 / 0.046 | 66.6 | 307 / 450 | 0.76 | 1.91 / 0.60 |
| 92755 | new | 0.17 / −0.25 | 0.064 / 0.050 | 30.4 | 268 / 406 | 0.97 | 4.41 / 3.10 |
| 92757 | old | −0.05 / −0.99 | 0.042 / 0.038 | 680 | 97 / 195 | 11.9 | 0.003 / 0.003 |
| 92757 | new | −0.02 / −0.10 | 0.061 / 0.049 | 4.0 | 589 / 991 | 0.50 | 2.5 / 2.5 |
| 92758 | old | −0.41 / −1.46 | 0.043 / 0.032 | 2109 | 336 / 631 | 1.27 | 0.21 / 0.59 |
| 92758 | new | −0.22 / −0.12 | 0.055 / 0.043 | 24.2 | 456 / 835 | 0.22 | 2.71 / 3.08 |

- The R column confirms the change reached the member (2.5 = PX4's variance; above it, E1g's vibration estimate added).
- The bias error falls on every segment (largest component 1.10 → 0.17, 0.42 → 0.25, 0.99 → 0.10, 1.46 → 0.22 m/s²); bias NEES falls from 67–3056 to 4–30. Still above 2 dof's typical value: some over-confidence remains (open).
- L\*200: 3 of 4 segments much longer (235 → 708, 195 → 991, 631 → 835 m), one shorter (450 → 406 m).
- Limits: 4 segments, chosen because the old base failed worst there (part of the gain may be selection); ours only — the competitors also fly the new base in RN, so nothing here says the ratio grows.

## Sweep (revision 1, 2026-12-02, before any RN flight)

The user: "đừng fix 1 con số cố định, chạy theo chuỗi tham số rồi mới quyết định". RN's main run uses one value; the sweep flies the curve around it, on the same 150 dev segments and seeds. Nothing is chosen on dev seeds: the sweep shows whether the result depends on the value, and gives the range S7 chooses from on calibration seeds (94001–94600).

**(a) Drag-measurement noise** (the base filter's white model error per 200 Hz sample, for every member of the run):
- values 0.05 (the old base), 0.25, 0.5, 1.0, 2.5 m/s² (`rns_values.m`), plus RN's main 1.58 (PX4);
- flyers e2c (ours, its own claim, YC) and vbt (VB(s), NM). 5 × 2 × 150 = 1500 flights;
- mechanism: cell field `ram_sd` → `opt.env.ram_sd` → each member's `ob.Ram(1:2,1:2)` = datasheet + ram_sd², set before the member starts (pre-loss and post-loss; E1g's vibration estimate is added on top as before; VB's adaptive R starts from it);
- files `rn005_* … rn250_*`; export `env_matlab_run('summaryrns')` → `lh_features_rn005.csv … rn250.csv`.

**(b) Claimed drag uncertainty** on the main base: e2cf (2 %) and e2k4 (4 %) added to RN's e2k1 (1 %), e2k8 (8 %) and e2c (own). A sensitivity curve: where the filter's own claim lies on it. 2 × 150 = 300 flights, prefix `rn_`.

Jobs `rns_jobs.m`, `env_matlab_run('rns')`: 1800 flights, about 27 h, after RN's main run.

Evaluator `python experiments/ml/rn_sweep_eval.py results/env/lh_features_rn.csv results/env` (planted test in `test_evaluators.py`). Logged per value: e2c / vbt fair ratio (all, strong) with CI, median L\*, fair and own-bound danger, ρ(60) per class, at W 20–200. Per claim: ρ(60), paired HL against e2c in strong wind.

| label | condition (fixed now) |
|---|---|
| **ROBUST** | e2c / vbt fair ratio CI lower > 1 at W 100 and 200 at every value of (a) (6 values) |
| **BAND** | the values of (a) where e2c is HONEST (as above) and its fair danger ≤ 8 % at every W |
| **ADMIT** | the claims of (b) that are HONEST |

No value is chosen (revision 2): the method uses PX4's sourced drag noise and its own claim; BAND and ADMIT check that both lie where the filter is honest. If PX4's value is outside BAND or the own claim outside ADMIT: STOP, to the user (the next step would be to estimate the drag noise in flight, with its own criteria). If ROBUST is false, the paper states the range where the edge holds; nothing is re-tuned.

## Revision 2 (2026-12-02, before any RN flight)

The user: "đặt 1 mức cố định để thuật toán của mình thắng thì chưa thuyết phục; tất cả đều ước lượng và bay thắng thì ổn hơn". So ours carries no value set by us:
- candidates e2c (its own claimed drag uncertainty, from the calibration's standard error) and the new e2bc (e2c + BR); e2b1 is dropped from RN (1500 flights as before);
- e2k1 / e2k8 stay as reference points; OWN-SHORT says whether the own claim must be fixed;
- the drag-measurement noise is PX4's sourced value for every flyer; the sweep is a reported sensitivity range, ours = e2c.
- Known against it (KS, old base): the own claim lost to every-competitor parity (fair ratio 0.78 / 0.99 at W 100 / 200, ρ(60) strong 2.72) while a set 1 % won (1.53 / 1.82). The RN pilot suggests the old base's over-confidence drove part of that; RN tests it.

## Revision 3 (2026-12-03, before any RN flight in MATLAB)

Why: PV (`PV_criteria.md`) labelled the honest flyer **PV-lead** (W 200 farther than e0p / iaer / vbt on 8/8 dev
segments, median ×1.78; NEES60 ≤ 2.1 on 6/8). The user: "làm đi". That flyer was flown with a diagnosis switch
(`e1over`), so RN gets it as a proper flyer, and the share of the mission vs the filter is measured ON OUR SIDE
(`decisions.md` 2026-12-01: the competitors stay as published; nothing of ours is given to them).

**New flyers** (each 150 dev segments, YC mission; `wpn_simulate` member setup, `s3_cells('rn')`):

| flyer | claimed drag uncertainty | carried as | figure-eight half width |
|---|---|---|---|
| e2c (as before) | own (calibration's standard error) | Schmidt consider state | 20 m |
| **e2c60** | own | Schmidt | 60 m |
| **e2cm20** | own | accelerometer noise (KM, `kd_meas` 'inflate') | 20 m |
| **e2cm** | own | KM | 60 m |

- 60 m is a CHECK value: the widest figure-eight flown feasible (CF F1), the safety cap of CF method 2, and PV's
  setting. Not tuned on test data; per `decisions.md` 2026-12-03 a set mission value is allowed when realistic.
  The self-sized loop (CF method 2 / Fisher) stays open and, if it comes, is a later ablation row.
- RN main: 1500 + 450 = **1950 flights**, about 30 h at 66 per hour.
- Sweep (a) flies **e2cm** instead of e2c (ours is expected to be e2cm after PV); sweep (b) adds the row 'own KM'
  (e2cm, from the main run). The sweep's STOP rule reads ours' claim ('own KM'). If RN picks another flyer as OURS,
  its sweep is flown after, with its own note.

**Rules added (fixed now):**
- Candidates: e2c, e2bc, **e2cm** (no value set by us besides the CHECK mission width). OURS as before (SAFE and ALL,
  largest smallest fair ratio at W 200).
- **KM**: e2cm / e2c60 paired HL CI lower > 1 at W 200, all classes — the honest claim form wins at the same 60 m
  mission, so the gain is the filter's and not only the mission's (logged; it is the separating row the paper needs).
- Logged: the 2 × 2 (e2c, e2c60, e2cm20, e2cm), paired HL per W and class: e2c60 / e2c (width under Schmidt),
  e2cm20 / e2c (form at 20 m), e2cm / e2c60 (form at 60 m), e2cm / e2cm20 (width under KM), e2cm / e2c.
- Evaluators: `rn_eval.py` (KM label, candidates, chain), `rn_sweep_eval.py` (OURS = e2cm); planted tests in
  `test_evaluators.py` pass (e2cm best → OURS; e2cm at e2c60's level → KM false).

**Pilot before MATLAB (Octave, mechanics, set `rn3p`, segment 92754):**
- e2cm must reproduce PV's honest flight on 92754 (`pv_..._cle2c_92754`, flown as e2c + `e1over` inflate + 60 m):
  L\*100 / L\*200 / NEES60 = 258.8 / 362.6 / 1.42, equal within 0.5 m / 0.01. Else STOP: the proper flyer is not
  the one PV measured.
- e2c60 and e2cm20 complete without error (numbers logged, not judged).

**Revision 3 pilot result (Octave, 2026-12-03, segment 92754, set `rn3p`): PASS.**

| flyer | L\*100 / L\*200 [m] | NEES60 | claim x / y |
|---|---|---|---|
| e2cm | 258.8 / 362.6 | 1.42 | 0.099 / 0.091 |
| e2c60 | 210.6 / 337.3 | 9.17 | 0.073 / 0.096 |
| e2cm20 | 402.4 / 754.4 | 1.35 | 0.074 / 0.109 |

- e2cm equals PV's honest flight on 92754 (258.8 / 362.6 / 1.42): the proper flyer is the one PV measured.
- e2c60 and e2cm20 complete without error.
- Seen, not judged (one segment): at 60 m the KM form is honest where Schmidt is not (1.42 vs 9.17), and e2cm20 flies
  twice as far as e2cm here. So the 60 m loop is not clearly better under KM.
- **Added before any RN flight:** e2cm20 is a candidate too (its only set value is YC's 20 m, a CHECK as before).
  Candidates: e2c, e2bc, e2cm, e2cm20. Prompted by this one segment; the choice among candidates is on dev, the
  judged number stays S8's.

**Revision 3 preview (Octave, diagnosis, not judged; written before its flights, 2026-12-03).** While MATLAB runs
are pending: e2cm20 and e2c60 on PV's 7 other segments (92757, 92790, 92769, 92758, 92761, 92768, 92777), set
`rn3p`; 14 flights. With PV's e2cm (= `pv` / DX2 honest files) and the 92754 pilot this gives the 2 × 2's last three
cells on 8 segments. Logged: L\*100 / L\*200, NEES60, per flyer and segment; e2cm20 / e2cm and e2cm / e2c60 per
segment. Nothing is chosen from it; RN on 150 segments decides.

**Revision 3 preview result (2026-12-03; Octave, 14 flights + PV's e2cm files; `experiments/p2/rn3p_eval.m`;
diagnosis, nothing chosen).** L\*100 / L\*200 [m] and NEES60 per segment; best competitor = max of e0p, iaer, vbt.

| seg | L100 e2cm / e2cm20 / e2c60 / best | L200 e2cm / e2cm20 / e2c60 / best | NEES60 e2cm / e2cm20 / e2c60 |
|---|---|---|---|
| 92754 | 258.8 / 402.4 / 210.6 / 164.2 | 362.6 / 754.4 / 337.3 / 283.2 | 1.42 / 1.35 / 9.17 |
| 92757 | 367.0 / 299.7 / 128.6 / 98.4 | 600.7 / 602.3 / 298.1 / 234.8 | 1.05 / 0.85 / 4.11 |
| 92790 | 1509.0 / 1536.3 / 340.7 / 200.4 | 1509.0 / 1536.3 / 503.2 / 345.8 | 0.06 / 0.03 / 1.44 |
| 92769 | 254.1 / 178.3 / 191.5 / 223.8 | 384.4 / 266.7 / 304.9 / 366.3 | 6.47 / 2.29 / 14.03 |
| 92758 | 385.6 / 447.6 / 475.2 / 135.9 | 586.0 / 681.7 / 1155.0 / 282.1 | 0.36 / 0.18 / 0.28 |
| 92761 | 448.5 / 489.5 / 231.8 / 110.9 | 754.7 / 807.4 / 579.3 / 191.4 | 1.35 / 1.49 / 1.71 |
| 92768 | 755.5 / 760.2 / 751.7 / 229.3 | 915.2 / 918.6 / 901.0 / 615.4 | 0.19 / 0.16 / 0.21 |
| 92777 | 301.1 / 287.1 / 177.6 / 337.3 | 482.3 / 504.1 / 219.4 / 454.2 | 2.62 / 2.92 / 3.14 |

- KM vs Schmidt (both 60 m), e2cm / e2c60: median 1.51 (W100), 1.28 (W200), > 1 on 7/8 at both; NEES60 <= 2.1 on
  6/8 vs 4/8. KM is the better claim form here.
- Loop width under KM, e2cm20 / e2cm: median 1.01 (W100), 1.03 (W200); > 1 on 5/8 and 7/8. No clear difference.
- Each against the best competitor: e2cm 7/8 (median 3.07) at W100, 8/8 (1.78) at W200; e2cm20 6/8 (3.17), 7/8
  (2.49); e2c60 6/8 (1.50), 6/8 (1.36). e2cm20's W200 loss is 92769 (266.7 vs 366.3), the segment where e2cm is
  over-confident (NEES60 6.47).
- Eight segments, one seed each: RN on 150 segments decides; e2cm and e2cm20 both stay candidates.

## Revision 4 (2026-12-04, before the MATLAB run): a fair comparison (the user: "phải xử lý chỗ chưa chuẩn mới cho vào test")

**The gap.** Ours (e2cm) flies our mission (60 m figure-eight with heading changes, the smoothing calibration, the KM
claim); the competitors fly NM as published (10 m figure-eight, heading held, the batch calibration). A win of e2cm
over them mixes E2's law with the mission. Standard practice wants the mechanism isolated under equal conditions.
The competitors stay as published (decision 2026-12-01); the isolation is done on our side.

**Added (fixed now):**
- **Flyer `e0cm`** = e2cm without its mechanism: the same mission, calibration, KM claim and accelerometer-noise
  awareness; E2's law is still identified (the smoothing calibration uses it, as e2cm's) but the filter's wind slots
  stay nominal, as E0's (`e1g_params` `e2_apply` false; `tests/test_e2_apply.m`). RN: 14 flyers, 2100 flights; 300 flown
  by §49, so 1800 left.
- **LAW** = e2cm / e0cm paired HL, CI lower > 1 at W 200, all classes. **OURS needs LAW**: a candidate that wins
  without LAW is not reported as ours (STOP, to the user).
- **METHOD** (logged, reported in the paper whatever it gives) = e2o against EVERY competitor on THE SAME mission
  (NM; `test_rn3_cells` checks the missions), LH's ALL rule at W 100 and 200.
- Ablation chain: + e2cm / e0cm and e2o / e0p.
- Evaluator: `rn_eval.py` (LAW, METHOD; planted-table cases in `test_evaluators.py`).

**Noted, not changed:**
- E2 as coded keeps the per-sample accelerometer white-noise estimate (E1G_PRE); PLAN_v5's table says E2 replaces "the
  separate noise estimate". e0cm keeps it too, so LAW isolates the law alone; METHOD's e2o / competitors includes it
  (the competitors are as published, without it).
- Tuning effort is unequal (ours developed on these dev segments; the competitors at their sources' settings, both
  readings): the dev numbers are optimistic for ours by construction; S8's held-out test segments are the check.
- The truth drag has the filter's model form (coefficients off ±15 %): a limitation to state; real aerodynamics only
  with flight data.
- 2D is development only (PLAN_v5 item 4); the official numbers are 3D S8.

**Pilot before the MATLAB run:** e0cm on 92754 (Octave): completes and enters; its law is logged; its calibration
equals e2cm's within the run-to-run difference of the GNSS phase; L\* and NEES60 logged.

## Revision 5 (2026-12-04, before the MATLAB run): the competitors also fly the 60 m figure-eight (the user: "cho cách thuật toán kia chạy rộng ra")

**Why.** Revision 4's competitors fly only the 10 m figure-eight, ours the 60 m one. The wide loop gives a wider
airspeed band to every drag calibration (CF: the 60 m loop alone takes e2cm's drag error from 0.214 to 0.062), so a
competitor could gain from it too. The user now asks to give it to them. This narrows the 2026-12-01 decision: the
loop width is mission geometry, not ours; the heading changes in the loop, the all-loop smoothing calibration, E2's
law and the KM claim stay ours.

**Added (fixed now):**
- **Set `rnw`** (`s3_cells('rnw')`, files `rnw_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat`): e0p, iaer, iaert, vb, vbt and
  e2o on the NM mission with the figure-eight half width 60 m (as e2cm / e0cm), nothing else changed (heading held,
  own last-loop calibration). `test_rn3_cells` checks that each rnw flight differs from its NM flight only in the
  half width. 6 x 150 = 900 flights more: 3000 in all, 2700 left, about 40 h with 8 workers.
- **Every competitor = ten flights.** OURS's ALL and smallest fair ratio run against the five competitors on NM AND
  the same five at 60 m (`rn_eval.py` COMP_ALL): each competitor keeps its better mission, per W.
- **METHOD60** (logged, reported whatever it gives) = e2o at 60 m against every competitor at 60 m, LH's ALL rule
  at W 100 and 200. METHOD (NM) stays.
- **WIDE(f)** (logged) = f at 60 m / f on NM, paired HL at W 100 and 200, for each competitor and e2o.
- `summaryrn` also writes `lh_features_rnw.csv`; `rn_eval.py` reads it from the same folder.
- LAW, KM, CLAIM, BR, OWN-SHORT, HONEST: unchanged.

**Pilot before the MATLAB run:** vbt and e2o at 60 m on 92754 (Octave): complete, feasible (no infeasible flag),
enter; their calibration window spans the 60 m loop (ground speed logged); L\* and NEES60 logged. A flight that is
infeasible or does not enter: STOP, to the user (hypotheses only).

### Revision 5b (same day, before any rnw flight finished): the heading changes too (the user: "sao ko cho nó quay đầu")

- `rnw` flies OUR path exactly: the 60 m figure-eight WITH its heading changes (`f8_yaw`), as e2cm / e0cm. Only the
  calibration (each its own, last loop), the filter and the claim differ. `test_rn3_cells` checks it.
- The Octave pilots started without the heading changes were stopped before they finished; they are discarded.
- WIDE(f) now reads "our path against NM"; METHOD60 is e2o against every competitor on our path. Flight count and
  the other rules: as revision 5. Pilot: as revision 5 (vbt and e2o on 92754, now with the heading changes).

## Revision 6 (2026-12-04, before the MATLAB run): statistics by wind day (the user: "cách so sánh bây giờ chuẩn chưa")

**The gap.** The 150 segments come from 88 wind days (`data/s3_segments.csv`, source + day; 55 days give one
segment, one day gives 11). Segments of one day share its weather, so they are not independent: a bootstrap over
segments makes every CI too narrow, and the fair stop's 5-fold calibration could train and test on the same day.

**Fixed now (evaluator only, no flight changes):**
- Every CI in `rn_eval.py` and `rn_sweep_eval.py` (paired HL of L\*, the fair-ratio bootstrap) draws whole wind days
  (`ap_predict.cluster_draw`).
- The fair stop's folds are `StratifiedGroupKFold` by wind day: no day is in both training and test.
- Earlier stages' evaluators keep the i.i.d. default (their reported numbers stay as reported).
- `test_evaluators.py`: 10 days x 10 copies give a day CI more than twice the i.i.d. one; a drawn day comes whole;
  150 segments, 88 days.
- Ablation chain (logged): + e2c60 / e2o60 (our calibration and claim, E2, on our path) and e0cm / e0p60 (the same
  for E0).

**Where the comparison stands (for the paper):** same segments and seeds (paired); same path for every flyer plus
the competitors' own; the competitor keeps its better path; the same stop rule, cross-validated by day; the same
base noise; criteria fixed before the run; each of our parts ablated (path: WIDE; calibration + claim: e2c60 / e2o60,
e0cm / e0p60; claim form: KM; E2's law: LAW). Still open, stated as limits: tuning effort unequal (S8's held-out
days are the check); OURS picked among 4 candidates on these dev segments (S8 re-tests the frozen choice once); the
truth drag shares the filters' model form; 2D only.

### Pilot result, e0cm on 92754 (Octave, 2026-12-04; revision 4's pilot)

| flyer | entered | infeasible | drag cal/true 5 m/s x / y | claim x / y | L\*100 / L\*200 [m] | NEES60 | law sig / T / q |
|---|---|---|---|---|---|---|---|
| e2cm (rn3p) | 1 | 0 | 1.05 / 1.06 | 0.099 / 0.091 | 256 / 360 | 1.42 | 0.998 / 2.34 / 0.132 |
| e0cm | 1 | 0 | 1.09 / 1.05 | 0.097 / 0.12 | 249 / 545 | 2.42 | 1.05 / 2.42 / 0.112 |

Mechanics PASS: it completes, enters, is feasible, and logs its law. Its calibration is close to e2cm's (4 % on x);
it is not identical because the filter's process noise differs during the GNSS phase, so the flown path and the
calibration data differ. Logged, not judged: on this one segment e0cm goes farther at W 200 (545 vs 360 m) and is
less consistent (NEES60 2.42 vs 1.42). One segment decides nothing; LAW is judged on the 150.

## Revision 7 (2026-12-04, before the MATLAB run): OURS frozen, competitors tuned (the user: "Cả 4")

**OURS frozen.** OURS = **e2cm**, fixed now, before any RN result: OURS = e2cm if SAFE, ALL (against every
competitor flight) and LAW; otherwise STOP, to the user. e2c, e2bc, e2cm20 are ablation only (logged, never picked).
This removes the pick of the best of four candidates on the same dev segments.

**Competitors tuned as ours was.** The noise-adaptive competitors (iaer, iaert, vb, vbt) have one memory setting
each (IAE window, VB forgetting). They also fly our path with that memory x 0.5 and x 2 (`akf_memory.m`: the IAE
window in epochs and seconds, the VB effective memory 1/(1 - rho)); sets `rnt05`, `rnt2`, files `rnt05_*` / `rnt2_*`,
`tests/test_akf_memory.m`, `test_rn3_cells` (each differs from its rnw flight only in the memory). e0p (PX4 as
published) has no such setting and stays as published. Every competitor keeps its best of all its flights (path and
memory), chosen on these same dev segments: generous to the competitors. 4 x 2 x 150 = 1200 flights more: 4200 in
all, 3900 left, about 58 h with 8 workers.

`summaryrn` writes `lh_features_rnt05.csv` and `lh_features_rnt2.csv`; `rn_eval.py` reads them next to RN's table.

**The other two limits (the user chose to fix them in 3D):** the model-form case (truth drag = CB's linear fit,
`params_default` `p.drag.linear_fit`, while the filters assume their own forms) is a required sensitivity case of
S7, every flyer; the 3D port (S5) starts now, in parallel with RN on the user's machine.

### Pilot result, our path (revisions 5 / 5b), 92754 (Octave, 2026-12-04)

| flyer | path | entered | infeasible | calib. ground speed med / p95 [m/s] | drag cal/true x / y | claim x / y | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|---|---|
| vbt (pv) | NM (10 m) | 1 | 0 | 1.8 / 5.2 | 0.57 / 0.61 | 0.020 / 0.057 | 131 / 207 | 65.5 |
| vbt | ours (60 m, heading changes) | 1 | 0 | 6.1 / 17.6 | 0.58 / 0.71 | 0.029 / 0.020 | 147 / 268 | 43.0 |
| e2o | ours | 1 | 0 | 5.6 / 16.6 | 0.53 / 0.64 | 0.020 / 0.020 | 411 / 794 | 1.39 |
| e2cm (rn3p) | ours | 1 | 0 | 6.3 / 14.2 | 1.05 / 1.06 | 0.099 / 0.091 | 256 / 360 | 1.42 |

Mechanics PASS: both complete, enter, are feasible, and their calibration spans the 60 m loop (ground speed p95
17.6 / 16.6 vs 5.2 on NM). Logged, not judged (one segment): the batch last-loop calibration stays about 30-45 % low
on our path too; vbt goes a little farther than on NM; e2o on our path goes farther than e2cm here (794 vs 360 m at
W 200) with a drag 35-45 % low. If this holds on the 150 segments, e2cm's own calibration and claim do not carry the
gain (the e2c60 / e2o60 ablation will show it); OURS stays frozen to e2cm, and the result is reported as it comes.

### Pilot result, vbt memory x 2 on our path, 92754 (Octave, revision 7)

vbt (published memory) / vbt (memory x 2), our path: entered 1 / 1, infeasible 0 / 0, drag 0.58 / 0.71 and
0.59 / 0.72, L\*100 / L\*200 147 / 268 and 152 / 257 m, NEES60 43.0 / 57.7. Mechanics PASS.

## Revision 8 (2026-12-04, before the MATLAB run): 4 loops for every flyer (the user asked; my recommendation)

**The gap (found in the our-path pilot, 92754).** The NM settling rule (2-4 loops, stop when the flyer's own wind
estimate changes by < 0.3 m/s between loop ends) gave e2o two more loops than e2cm: it entered 90 s later
(515 vs 425 s after the loss), so on the "same" segment the two flew different wind. Worse than noise: a flyer with a
noisier wind estimate waits for calmer wind, so the rule rewards a worse estimate.

**Fixed now:** every RN flyer (sets rn, rnw, rnt05, rnt2, rns, rnc) flies exactly 4 loops (`relearn.loops = [4 4]`, the
rule's largest). On one segment all flyers then enter at about the same time and meet the same wind (common random
numbers). Competitors calibrate on the last loop as before; ours on all loops, as before. New file prefixes
`r4*` (r4, r4w, r4t05, r4t2, r4<100 x value>); the 818 `rn_*` files (settling rule) are not used. CSV names stay.
`test_rn3_cells` checks [4 4] for every set. RN: 4200 flights, all to fly, about 63 h with 8 workers.

**Pilot before the MATLAB run:** e2cm and vbt (NM) on 92754 with 4 loops: both complete and enter; their entry times
differ by at most the return's own spread (logged; it depends on when GNSS comes back).

### Pilot result, 4 loops (revision 8), 92754 (Octave)

| flyer | entry after the loss [s] | entered | infeasible | drag cal/true x / y | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|
| e2cm | 514.8 | 1 | 0 | 1.08 / 1.08 | 421 / 786 | 1.16 |
| vbt (NM) | 534.7 | 1 | 0 | 0.55 / 0.62 | 140 / 212 | 61.3 |

Mechanics PASS. The entry times now differ by 20 s (the return until GNSS comes back depends on each flyer's own
error), down from 90 s (two loops) under the settling rule; logged per flight (t_entry) for the analysis. The same
e2cm on the same segment went 360 m (W 200) entering at 425 s and 786 m entering at 515 s: the wind section met
matters as much as the method, which is why the common entry time matters.

## Revision 9 (2026-12-04, before the MATLAB run): LAW tests what E2 claims (the user: "Kiểm cả hai")

E2 changes the filter's wind process noise (sigma, T, q). Its first effect is the filter's own uncertainty (does the
drone know its error), its second the accuracy (the wind / velocity split before the loss). Revision 4's LAW tested
L\* only (accuracy). Now (`rn_eval.py`):
- **LAW-SAFE**: the own-bound stop (each flyer stops where its own 95 % bound reaches W/2, as shipped; a stop past
  the true exit counts 0): e2cm / e0cm mean safe distance, day bootstrap, CI lower > 1 at W 200, all classes, AND
  e2cm's own-bound danger <= 10 %.
- **LAW-ACC**: L\* e2cm / e0cm paired HL at W 200, all, CI upper > 1 (not significantly worse).
- **LAW = LAW-SAFE and LAW-ACC**; OURS still needs LAW. Planted test: e0cm as accurate as e2cm but over-confident
  gives LAW true; e0cm equal in both gives LAW false (`test_evaluators.py`).

## Revision 10 (2026-12-04, before the MATLAB run): E0's wind random walk at PX4's default too (the user: "Bay cả hai giá trị")

**Why.** Every flyer's base mean-wind random walk is `params_default` e.q_wbar = 0.01 m/s/√s, tagged ASSUMPTION (no
source; CLAUDE.md: no unsourced single value). PX4's EKF2_WIND_NSD default is 0.05 (m/s²)/√Hz, "when unaided, the wind
estimate uncertainty (1-sigma) increases by this amount every second" (refs PX4d; `EK_audit.md`), five times larger.
With 0.01 the E0 flyers (e0p, e0cm) may be over-confident by construction, which would make LAW and the wins over e0p
easier than they are. Found on re-reading the risk, before any RN result.

**Change (fixed now).**
- Sets `rnq` (e0p on NM, e0cm on our mission) and `rnqw` (e0p on our path, as rnw), q = 0.05 (SOURCE as above), files
  r4q_* / r4qw_*; everything else as their rn / rnw flights (`test_rn3_cells.m`). +450 flights (4650 in all).
- Flyers in `rn_eval.py`: e0pq5, e0p60q5 (competitor flights: in COMP_ALL, METHOD's and METHOD60's sets; each
  competitor keeps its better q), e0cmq5 (ablation).
- **LAW (both parts, revision 9) must hold against e0cm AND e0cmq5.** OURS still needs LAW.
- Ablation chain (logged): + e2cm / e0cmq5, e0cmq5 / e0cm, e0pq5 / e0p, e0p60q5 / e0p60.
- The base q of the other flyers is unchanged (E2 replaces it with its law; the AKF competitors adapt their noise).
  The 0.01 default stays in `params_default` as a reported value of the range {0.01, 0.05}; the paper reports both.

**Pilot before the MATLAB run (Octave, 92754, mechanics only):** e0cm and e0cmq5 with 4 loops: both complete and
enter; the q used is in r.cond; logged: L*100 / L*200, NEES60. One segment decides nothing.

### Pilot result, revision 10 (Octave, 92754, 4 loops)

| flyer | q [m/s/√s] | entry after loss | entered / infeasible | drag cal / true 5 m/s (x / y) | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|
| e0cm | 0.01 | 514.7 s | 1 / 0 | 1.09 / 1.05 | 249 / 545 | 2.42 |
| e0cmq5 | 0.05 | 514.7 s | 1 / 0 | 1.09 / 1.05 | 242 / 677 | 2.71 |

The first e0cmq5 pilot was identical to e0cm: the override wrote a field the estimator does not read (fixed in
08af0d3, lesson in `LESSONS.jsonl`). Re-flown: the flights now differ, so q reaches the filter; both complete and
enter at the same time. Logged, not judged: on this segment q 0.05 goes farther at W 200 (677 vs 545 m); LAW must hold
against both on the 150 segments. MECHANICS PASS; next: the user's MATLAB run (§48, 4650 flights).

## Revision 11 (2026-12-04, before the MATLAB run): every competitor at both q; four old flyers dropped (the user: "Thêm q 0.05, bỏ 4 cũ")

**Why.** Re-checking the comparison before the long run: the 4 noise-adaptive competitors (iaer, iaert, vb, vbt)
adapt the measurement noise R only (`akf_ekf_step.m`: IAE "R only", VB per measurement group); their process noise,
q included, stays the unsourced 0.01. After the loss no measurement arrives, so q sets how fast their claimed error
grows. Revision 10 gave PX4's q to e0p and e0cm only.

**Change (fixed now).**
- `rnq` = the 5 competitors (NM) + e0cm (our mission); `rnqw` = the 5 competitors on our path; q = 0.05 (PX4
  EKF2_WIND_NSD). Flyers <f>q5, <f>60q5 in COMP_ALL / METHOD / METHOD60; each competitor keeps its better q.
- Dropped from `rn` (decide nothing since OURS was frozen): e2k1, e2k8 (set claims, rejected as "set values"),
  e2bc (bias re-initialisation, a side question), e2cm20 (20 m loop). CLAIM, OWN-SHORT and BR are not evaluated;
  CANDS = e2c, e2cm (logged). KM (e2cm / e2c60), LAW (vs e0cm and e0cmq5), METHOD, METHOD60, OURS unchanged.
- Flights: rn 10 × 150, rnw 6 × 150, rnt05 / rnt2 4 × 150 each, rnq 6 × 150, rnqw 5 × 150 = **5250** (about 80 h).
- Not covered (stated as a limit): the memory-tuned competitors (rnt05 / rnt2) fly q 0.01 only.

**Pilot before the MATLAB run (Octave, 92754, mechanics only):** vbt on our path with q 0.01 (rnw) and 0.05 (rnqw):
both complete and enter, and the two flights differ (q reaches the adaptive filter; revision 10's lesson).

### Pilot result, revision 11 (Octave, 92754, vbt on our path, 4 loops)

| flyer | q [m/s/√s] | entry after loss | entered / infeasible | drag cal / true 5 m/s (x / y) | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|
| vbt60 | 0.01 | 534.7 s | 1 / 0 | 0.576 / 0.709 | 147 / 268 | 43.0 |
| vbt60q5 | 0.05 | 534.3 s | 1 / 0 | 0.575 / 0.692 | 213 / 337 | 8.61 |

The flights differ: q reaches the adaptive filter. MECHANICS PASS. Logged, not judged: on this segment PX4's q makes
vbt both farther and far less over-confident (NEES60 43 → 8.6), so the q 0.01 competitors were weaker than PX4's
default; revisions 10–11 remove that advantage of ours. Python evaluator tests pass. Next: the user's MATLAB run (§48).

## Interim part (2026-12-04, the user: a report from about 500 finished flights for a meeting)

- The full run flies flyer by flyer (each over all 150 segments), so its first ~500 flights hold no e2cm. Instead
  `env_matlab_run('rnpre')` flies every RN flight (all 35 flyer / set rows) on 15 segments first (`rn_pre_seeds.m`:
  5 per class, 15 different wind days, rule fixed now; 525 flights, about 8 h); `env_matlab_run('rn')` later skips them.
- `env_matlab_run('summaryrnpre')`: `rn_interim.m` (mechanics: done, entered, infeasible, entry time and its spread
  per segment, wall time; descriptive medians of L*200 and NEES60) and the six tables in `results/env/pre/`.
- `rn_eval.py` may be run on `results/env/pre/` and its numbers shown, labelled INTERIM (15 segments, about 15 days):
  **no RN label is decided from it, nothing (flyer, setting, rule, threshold) is changed from it**, and the full run
  goes on unchanged. The RN decision comes only from the 150 segments.

## Revision 12 (2026-12-13, before the full run): gates at the small tolerance (the user: "giữ đề làm hướng 1")

**Why.** The user dropped the W 100 / 200 corridors as unusable (2026-12-09) and chose the limit-plus-safe-decision
paper (PLAN_v5 revision 2026-12-13). Every gate above was written at W 100 / 200.

**Change (fixed now, before any full-run result).**
- The flights, sets, flyers, OURS (e2cm, frozen in revision 7) and the competitors' rules are unchanged.
- **Every judged gate is read at W 20 (±10 m) instead of W 200 / W 100.** W 50 is logged with the same rules;
  W 100 / 200 are no longer reported as gates.
- **Segments:** the 15 interim segments (`RN_interim.md`), whose W 20 medians were seen on 2026-12-09, are left out of
  every gate (135 segments, days as in revision 6); their numbers are reported apart.
- **LAW = LAW-SAFE and LAW-ACC at W 20** (against e0cm and e0cmq5, as revisions 9–10).
- **C1 at equal danger (new, judged):** each competitor's own bound is scaled by its best c from the export's grid
  (0.5–4), chosen on half of the wind days and scored on the other half (day folds, both ways, averaged) so that its
  danger is ≤ 5 %; e2cm keeps its own bound unscaled (danger must be ≤ 10 %). WIN if e2cm's mean safe distance over
  each competitor's is above 1 with day-bootstrap CI lower > 1; PAR if the CI holds 1; LOSE otherwise.
- The evaluator for revision 12 is written and committed (with a planted test) before the run is started.
