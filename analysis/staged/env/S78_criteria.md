# S7 / S8 main comparison at EQUAL SAFETY: pre-registration (FINAL, 2026-12-20)

Binding when committed, BEFORE any S7 flight, together with `experiments/ml/s78_eval.py` and `experiments/ml/test_s78_eval.py` (planted tests, run by the
`tests` workflow). Supersedes `S78_criteria_draft.md` (kept as history). Governing: `CLAUDE.md`; `PLAN_v5.md` (C1, Section 8); `decisions.md` 2026-12-14
(last entry: main claim = E2 v3 with ONE calibrated scale; regime scale and own bound secondary); `DG2_criteria.md` / `DG2_dev.md` (regime rule);
`S7_data_criteria.md` (segments, blinding). No S7 or S8 flight exists. No test wind (93xxx, S8 segments) was read for this file.

## 1. Claim and the exact main rule

**C1 (main).** At equal safety, E2 (`e2cm3`, one frozen scale c) flies a longer safe distance than the STRONGER member of each published competitor
family, at corridor W 20 (+-10 m), on 600 unseen test segments (S8).

**Safe distance** S(c) = ds20(c) x (1 - dg20(c)) per segment (lost flight, non-entry, failed flight: S = 0; non-entry is LOST at every c, for every flyer;
a segment missing for one flyer is not dropped for the others). SOURCE: `s78_eval.FlyerData`, `p3n_export_eval.m` stop rule.

**Calibration (S7, 600 segments 94001-94600, once, then frozen).** For each of the 10 flyers and for W in {20, 50}: ONE scale c on the grid
CF = 0.1:0.1:4 (`config/p3n_export_params.m:5`): the smallest grid c whose S7 lost count is <= a. a = 20 of 600 (3.33 %) at DEFF 1 (Section 3).
**Family member choice (S7, frozen):** the family member (PX4 {e0p, e0p_def}; IAE {iaer2, iaert2, iaer1002, iaert1002}; VB {vb2, vbt2}) with the largest
mean S at its own calibrated c20; ties within 0.1 m go to the first in the list order just written; INFEASIBLE members lose to feasible ones.

**MAIN PASS (label C1-EQ WIN) = P1 and P2, both on S8, evaluated once with the frozen file:**
- **P2 (careful enough):** e2cm3 lost count on the 600 S8 segments <= x_max = 95th percentile of BetaBinomial(m_eff; n_eff - k + 1, k) at the frozen
  k, in units of m_eff = 600 / DEFF. DEFF 1: **x_max = 32 of 600 (5.33 %)**. Lost = true horizontal error exceeded W/2 at or before the stop, or the log ended
  first, or the flight did not enter (computed `s78_eval.margin`, `x_max`).
- **P1 (farther), for ALL THREE families:** R_F = sum_i S_i(e2cm3 at c20) / sum_i S_i(v_F at its frozen c20), v_F the member chosen on S7, paired over
  the same 600 segments; **lower end of the day-cluster bootstrap 90 % interval > 1.00** (resample the (source, day) groups, 2000 replicates, seed 20261214,
  percentile 5; = the one-sided 95 % bound, as DG2). WIN > 1; LOSE = upper end (95th percentile) < 1; else PAR. The 95 % interval is printed next to it.

Verdicts (`s78_eval.verdict`): P2 fails = **CAL-FAIL** (numbers shown, "equal safety" claim not made, NO re-calibration on S8, hypotheses only, to the user);
P2 and any LOSE = C1-EQ LOSE; P2 and all WIN = **C1-EQ WIN**; P2 and some WIN, no LOSE = C1-EQ PARTIAL (win only against the WIN families); P2, no WIN, no LOSE =
C1-EQ PAR (no "farther" claim; C2 and C4 carry the paper, PLAN_v5 Section 8). "Meaningful" (label, not a gate): lower end >= 1.10. A row is flagged
"unequal safety" if the lost rates of the member and e2cm3 differ by > 2 points. No metric, threshold, family or stratum changes after any S7 / S8 number.

**What the margin means (computed 2026-12-15, `scipy.stats.betabinom`, n = m = 600, k = 580, DEFF 1):** a flyer calibrated by this rule has P(S8 lost <= 30,
i.e. <= 5 %) = 92.4 %, P(<= 32) = 95.45 %, E[lost rate] = 3.49 %. So a correct calibration fails P2 about 4.6 % of the time (not a bug). Assumes S7 and S8 segments
exchangeable; they are different days (R4 split), see Section 6.

## 2. Flyers, seeds, sizing

| role | flyers (`config/p3n_flyers.m`) |
|---|---|
| ours | `e2cm3` (v2 base + E2 v3, law applied) |
| ablation | `e0cm3` (identifies the law, never applies it) |
| IAE family | `iaer2 iaert2 iaer1002 iaert1002` (v2 base, windows N 20 / 100) |
| VB family | `vb2 vbt2` |
| PX4 family | `e0p e0p_def` (EKF2_ABL_LIM 0.8; drag fusion on / off) |

| use | seeds | days |
|---|---|---|
| dev (code, planted tests) | synthetic ids only; DG2's 64 (dev) already spent | dev |
| **S7 calibration** | 94001-94600 (`data/s7/s7_segments.csv`: 200 light / 200 moderate / 200 strong, 103 (source, day) groups, all `fly_ok = qc_ok = 1`) | calibration/dev days |
| **S8 test, once** | 93201-93800 | test days only |

**Sizing.** S7: 600 x 10 = **6000 flights**; S8 the same set on the test segments: 6000 (C0 oracle flights are separate). Time (GIẢ THUYẾT):
S6 rate 0.91 h per 1000 flights on 40 jobs (`DG_dev_criteria.md` Section 2, `S6.md`) gives 5.5 h; the measured DG2 run (49325454665: 704 flights, 40 jobs, whole run
64 min, fly-job median 40 min, max 62.7 min) gives 1.52 h per 1000 on a small run (setup-dominated), i.e. up to ~9 h. Per flight about 2.0 min of job time (DG2 median job 40 min
less ~4 min setup, over 17.6 flights). **Recommended `nparts` = 120** (50 flights per job: ~1.7 h median, ~2.8 h if the tail is 1.6x, under the 300 min attempt timeout; 3 waves of 40 jobs;
wall ~5-8.5 h, inside the 12 h run budget of the 2026-12-14 S6 / C0 entry). `nparts` 40 would be 150 flights per job = ~5 h per job, over the attempt timeout: not recommended.
Artifacts: DG2 gave 297.6 MB for 704 flights (0.42 MB per flight), so S7 ~2.5 GB over 120 artifacts, downloaded by the summary job: disk `chưa kiểm`.

## 3. S7 rule details (margin, DEFF, floor, stop)

Split-conformal with a day-clustering margin. The k-th smallest required scale c*_i (smallest grid c with no loss; +inf if lost at every c or a non-entry) gives for a new
exchangeable segment P(c*_new <= c) >= k/(n+1); the S8 lost count is BetaBinomial(m; n - k + 1, k). k = the smallest rank with P(X <= floor(0.05 m)) >= 1 - delta, **delta 0.10**.

| DEFF | n_eff | k_eff | lost allowed on S7 (of 600) | x_max (S8, of m_eff) |
|---|---|---|---|---|
| 1 | 600 | 580 | 20 (3.33 %) | 32 of 600 |
| 1.5 | 400 | 388 | 18 | 22 of 400 |
| 2 | 300 | 292 | 16 | 17 of 300 |
| 3 | 200 | 196 | 12 | 11 of 200 |
| 4 | 150 | 148 | 8 | 8 of 150 |

(computed by `s78_eval.margin` / `x_max`, asserted by the planted tests.) **DEFF** = one common value: max over the 10 flyers of 1 + (m_bar - 1) rho (one-way ANOVA rho of the lost
indicator over (source, day), floored 0, at the flyer's smallest c with S7 lost <= 5 %), clipped to [1, 4] (the 4 is a GIẢ THUYẾT). The user's "20 of 600" is the DEFF = 1 row; if S7 shows
clustering the allowed count is lower (table). Monotonicity of `dg` in c is checked on every row; a violation STOPS (`MonotoneError`). Grid floor: c = 0.1 is logged "floor" (not a stop).
**STOP before S8:** e2cm3 INFEASIBLE at W 20 (no c <= 4 meets the target): `judge` refuses to run (`CalibStop`), to the user. An INFEASIBLE competitor is labelled, never dropped.
W 50 is calibrated the same way with its own c, logged only.

## 4. Frozen files, what S8 reads

`s78_eval.py calibrate` writes `S7_calib.json` (format `s78-calib-v1`; committed at `analysis/staged/env/S7_calib.json` with `S7_freeze.md` and tag `s7-freeze`; sha256 printed).
Keys: `format, cf, alpha, delta, m, n, seed_min, seed_max, deff, deff_by_flyer, margin{n,n_eff,m_eff,k_eff,a,deff}, x_max, flyers{<flyer>{W20,W50}{idx,c,floor,infeasible,lost_n,lost_rate,mean_S}},
chosen{IAE,VB,PX4}, regime{e2cm3,e0cm3}{k,mu,sd,cent,cidx,c,inf,n,rank,n_noentry,s7_in_sample} (or `skipped`), regime_consts (DG2 constants), stop[]`.
`judge` reads ONLY this file plus the S8 tables; it refuses a different format, an S8 seed inside the S7 block, a changed DG2 constant, a flyer set other than the 10, seeds other than exactly
93201-93800 (production), and an INFEASIBLE e2cm3. Command line: `python3 -I experiments/ml/s78_eval.py calibrate --features s7_features.csv --segments data/s7/s7_segments.csv --out S7_calib.json`
(exit 3 = STOP line); `... judge --features s8_features.csv --segments <s8 segments> --calib S7_calib.json --out S8.txt`.

## 5. Change rule for E2 and every flyer before S7

Allowed only for a DEFECT (bug, port error, logging fault) decided on dev data, with a unit test that fails before and passes after; "E2's bound is too large" is NOT a reason (the
calibration c is the remedy). Procedure: change + tests + dev numbers in `decisions.md` -> commit -> tag `e2-freeze-pre-s7` before the first S7 flight; the request records that commit.
A change after an S7 flight has started voids that flyer's S7 flights (re-fly 600, recalibrate); after `s7-freeze` it needs the user; after S8 starts: none. Prerequisites met: S6 re-run PASS,
L23-L26 closed, DG2 PASS (`DG2_dev.md`).

## 6. Secondary results (non-confirmatory, no multiplicity claim; all printed by `judge`)

- **S1** other family members, post hoc on S8 (the gate is the S7-chosen member).
- **S2 own bound (c = 1, as published):** mean S and lost for all 10 flyers, and R = e2cm3 / chosen member at c = 1 with the 90 % interval.
- **S3 W 50** with the frozen c50, R per family (version choice stays the W 20 one).
- **S4 ablation e2cm3 / e0cm3** at equal safety (each own c): R_law, **LAW-EQ** = lower end > 1; also at the own bound; both c reported. If LAW-EQ fails the paper does not attribute the lead to the law.
- **S5 by wind class** (bank label light / moderate / strong, reporting only): R and lost per class, descriptive (200 per class: not powered).
- **S6 regime scale (the DG2 rule, imported from `dg2_eval`, learned on all S7 segments and frozen):** k-means k = 3 on log law_sig, law_T, law_q, wh_h (flyer's own, no truth, no class label), one c
  per group chosen by `dg_eval.select_idx` (largest mean S with lost <= floor(0.05 n_g)); S8: nearest frozen centroid. Reported for e2cm3 and e0cm3: mean S, lost, groups, R vs the one-c e2cm3,
  R vs each chosen member. **It carries no finite-sample margin** (lesson 2026-12-14: a group scale chosen this way is judged lost about (a+1)/(n_g+1), 5-6 %, not 5 %), so its lost rate is NOT
  equal to the main rule's; the line says INSIDE / OUTSIDE the x_max band and "unequal safety". DG2 found the regime adds nothing measurable over one c (0.982 PAR); expect parity.
- **Not in `s78_eval.py` (separate scripts, written and committed before S8, ticket nv-thong-ke):** NEES per horizon and L*20 / L*50 tables (C2, C3), per source, S7-to-S8 shrinkage, shift diagnostic
  (class / source composition, `u_mean_20m`, `sigma_u`, S8 only after the run; explains, never changes).
- **Dropped from the draft:** per-flight feature map (draft Section 12; superseded by the regime scale, same idea as E2's own feature set; the export still holds every column for a later exploratory
  look), oracle-class c (draft 7.4), the S7 half-split descriptive check, five families (IAE-R and IAE-R(s) now one IAE family: the stronger of four), the 95 % lower bound (now the 90 % interval).
  Each is a change against the draft, made before S7.

## 7. Power and risks (GIẢ THUYẾT unless sourced)

- DG2 (dev, 64 segments, not a result): e2cm3 one-c / e0p_def R = 1.227, 90 % [1.068, 1.375]; by class vs e0p_def light 1.495, moderate 1.057, strong 1.010 (`DG2_dev.md`). sd(log R) from that interval
  = ln(1.375/1.068) / (2 x 1.645) = 0.077. Scaled to 103 days (from 43): 0.077 x sqrt(43/103) = 0.05. Then true R 1.2 clears the 5th-percentile bound with probability about Phi((0.182 - 0.082)/0.05) = 98 %;
  true R 1.1: about Phi((0.095 - 0.082)/0.05) = 60 %. With equal class weights the DG2 class ratios average 1.19, and strong wind is a tie: the PASS is not guaranteed. Not simulated.
- P1 and P2 are an intersection (no correction). P2 false-fail about 4.6 %. A 3-family intersection at power 60-98 % each can fail on one family: reported as PARTIAL, not rescued.
- Risks: S7 vs S8 days differ (R4); the class mix is partly confounded with source (MoTUS light only); E2 was developed on dev segments of the same wind sources (tuning effort unequal, stated in the paper;
  the paper states E2's lead over IAE / VB includes the figure-eight drag calibration, user 2026-12-14).

## 8. S8 storage and blinding

Decided: procedural blinding, checks B1-B7 (`S7_data_criteria.md` Section 4); S7 data stays in `data/s7` on the working branch; the S8 build runs after this commit and prints counts only; the evaluator
never runs on S8 before the S8 criteria commit and the release. **Open (user, not decided):** where S8 data lives (in-branch `data/s8` vs orphan `data-s8` branch vs encrypted files, `S7_data.md`), and
the release guard is NOT yet implemented: `p3n_seg_table` accepts calibration splits only; `sim.yml` has no `ci/s8_release.json` check (only the comment line 8 and `p3n_sets.m` release file `RELEASED`).
Both must exist before the S8 data is built.

## 9. Order of work

1. Commit this file + evaluator + tests; `tests` workflow green on that sha.
2. Tickets (below) done; tag `e2-freeze-pre-s7`; the user names the S7 run; request (director) with tag `s7`, set `s7`, 10 flyers, seeds 94001-94600, split `pair`, nparts 120, post `s5_check('s7')`.
3. S7 mechanics gate (M0-M8 of DG2, for 6000 rows) PASS, then `calibrate`, `S7_freeze.md`, tag `s7-freeze`.
4. NEES / L* scripts; S8 storage decision; release guard; S8 criteria commit; user go-ahead; S8 build blind; S8 flights; `judge`; `gh-sim-report`.

## 10. Tickets (not implemented here)

**T-S7a (estimator / Kỹ thuật, `checks/s5_check.m`):** tags `s7` and `s8` are missing (verified by reading the `switch tag`: only s5f s5g s6 dg dg2). Add `case 's7'`: seeds = the 600 seeds of `data/s7/s7_segments.csv`
(94001:94600; via `p3n_seg_set('s7')`), flyers in this order `e2cm3 e0cm3 iaer2 iaert2 iaer1002 iaert1002 vb2 vbt2 e0p e0p_def`; `case 's8'` the same flyers, seeds from `p3n_seg_set('s8')` (which refuses without the release).
`is2` must be true for dg2, s7, s8: flights table gets `v3_flag`, `v3_Tw`; the export gets `wh_n`, `wh_e` after `cal_ok` and `law_*` (the dg2 columns). Outputs `s7_flights.csv`, `s7_features.csv` (artifact `tables-s7`);
header doc and a unit test in the pattern of `tests/test_p3n_dgcheck.m` (600 x 10 rows, order, seeds). Also: reading 6000 files in the summary job, time `chưa đo` (DG2: 20 s for 704).
**T-S7b (sim.yml, Vận hành):** the request JSON CAN hold 600 seeds: tested offline with `jq` on a scratchpad copy (not `ci/sim_request.json`): seed list 3601 chars, `p3n_run` command 3733 chars, file 6.9 kB; whether
MATLAB `run-command` accepts that length `chưa kiểm` (DG2 had 64 seeds). `S7_data_criteria.md` Section 5 says a `"seeds": "s7"` expansion exists but `sim.yml` accepts only a list or `rn_pre` (lines 64-69): either
add the expansion (`s7` -> `94001:94600`, `s8` -> `93201:93800`, only with the matching `set`) with a shell test, or use the explicit list. Recommend the expansion (no typo risk; the `p3n_run` seed-range assert stays the guard).
**T-S7c (nv-lap-trinh):** an S7 mechanics evaluator (M0-M8 of `dg2_eval.mechanics` for 6000 rows and the 10 flyers); `dg2_eval` hard-codes the 64 DG2 seeds and 704 rows, so it must be parametrised or wrapped: `chưa kiểm` how much.
**T-S8 (Kỹ thuật + Vận hành):** `p3n_seg_table(file, kind)` and the `ci/s8_release.json` guard of `S7_data_criteria.md` Section 6, tests included, before the S8 build.

## 11. Addendum: S7 mechanism checks (written before S7 flew, 2026-12-20; mechanical scaling of `DG2_criteria.md` Section 8, no new tolerance)

Section 9 step 3 and ticket T-S7c name "M0-M8 of DG2 for 6000 rows" but do not map them. The mapping is below; the code is `dg2_eval.mechanics` itself, called by `s78_eval.mechanics` with the S7 set
(`dg2_eval.mechanics(..., flyers, seeds, tag, law_applied, v3, abl, px4)`; the DG2 defaults are unchanged, `test_dg2_eval.py` stays green). Every threshold (`S5.REL_TOL`, `S5.MOVE_TOL`, `S5.N_LOOPS`,
`S5.E_FIRST_MEDIAN_MAX`, `S5.ALT_ERR_MAX`, `S5.WALL_MAX`, `dg2_eval.FEAT_FL_TOL`, `LEAK_DISTINCT`, `LEAK_ETA2`) is the DG2 one.

| check | DG2 (11 flyers, 64 seeds, 704 rows) | S7 (10 flyers, 600 seeds, 6000 rows) |
|---|---|---|
| M0 | 704 rows, 64 per flyer, no duplicate (seed, flyer), seeds = the 64 DG2 seeds, tag `dg2` | 6000 rows, 600 per flyer, no duplicate, seed set = 94001..94600 (the segments file must be exactly that block), tag `s7`, the 10 flyers of Section 2 |
| M1, M2, M6 | as written (no flyer list inside) | same rule on the 6000 rows / the entered ones |
| M3 | C4a / C4b green on the run commit (`--tests-green`); mode `flyer`, `cfg.sim` empty | same; without `--tests-green` M3 is NOT_EVAL = INCOMPLETE, as in DG2 |
| M4a | law applied on every entered `e2cm3` and `e2cm2` (2 x 64 rows) | every entered `e2cm3` only (`e2cm2` is not an S7 flyer; 600 rows) |
| M4b | `e0cm3` identifies, never applies; the other 8 flyers carry no law | same for `e0cm3`; the other 8 flyers (10 - `e2cm3` - `e0cm3`) carry no law |
| M5 | GNSS velocity fused on the 9 v2-base flyers, 0 on both PX4 | on the 8 v2-base flyers (10 less `e0p`, `e0p_def`), 0 on both PX4 |
| M7 | `v3_flag` = 1, `v3_Tw` > 0 on `e2cm3` / `e0cm3`; 0 / empty on all others | same (the others are 8 flyers) |
| M8 | features finite, export = flights table, not a copy of the class label, on `e2cm3` / `e0cm3` | same, on the 600 S7 segments (class label from the segments file) |

Verdict mapping (as `dg2_eval.evaluate`): any FAIL = **FAIL**; a missing required column (M0c) or M3 not confirmed = **INCOMPLETE**; else PASS. **`s78_eval.py calibrate` now takes `--flights s7_flights.csv [--tests-green]`,
runs these checks first and refuses to write `S7_calib.json` unless the verdict is PASS** (exit 4; it prints the check lines and `S7 MECHANICS FAIL|INCOMPLETE ... NOT written`, and saves them to `<out>.mechanics.txt`);
on PASS the check lines head the calibration report. `s78_eval.py mechanics --features ... --flights ... --segments ... --out m.txt [--tests-green]` runs the checks alone (exit 0 PASS, 1 FAIL, 2 INCOMPLETE).
Section 4's calibrate command line is amended by `--flights` (required). Planted tests: `test_s78_eval.py` Section 8 (clean 6000-row table passes; each of M0-M8 fails on its planted fault, and the CLI refusal).

## 12. Amendment to M8 after the S7 mechanics FAIL (user 2026-12-20, "Sửa ktra m8") — written after the S7 flights, before any scale or ratio was computed

The S7 run (50616642830) failed M8 (`S7.md`, lesson L30). No `S7_calib.json` was written and no scale, distance or lost rate of any flyer was computed
or read; only the mechanism-check lines and the two M8 diagnostics in `S7.md` (distinct-value counts of `law_T`, its class eta^2, one row of e0cm3/94206)
were seen. The user approved this amendment; it is a change after seeing the mechanism result, recorded as such.

1. **Distinct-values arm.** On S7, a regime feature must take at least **32 distinct values** (DG2's absolute count: 0.5 x 64 flights), instead of
   0.5 x 600. Reason: the share rule does not scale with the sample; `law_T` takes about 120 distinct values on 600 flights (share 0.20) while its
   class eta^2 is 0.009. A constant or near-constant feature still fails. The class arm (eta^2 <= 0.99) is unchanged. (`s78_eval.M8_DISTINCT_N`.)
2. **Law on the sig = 0 bound.** For the ablation e0cm3 only (law identified, never applied), `law_sig = 0` is accepted (a boundary solution of the fit,
   seen on 94206); negative values still fail. For e2cm3 `law_sig > 0` stays required. In the regime secondary the feature enters as
   log(max(x, floor)) like every other value (`dg2_eval.feature_matrix`), so the flight keeps its place in the pairing.
3. Nothing else changes: same flights, same M0-M7, same calibration rule, margin and families. DG2's behaviour is unchanged (defaults).
   Planted tests: `test_s78_eval.py` Section 8 (S7 M8 lines). The calibration is then run once, on the flown S7 tables, with the committed evaluator.


## 13. Amendment: E2 v5 becomes the main flyer (user 2026-12-21 "bay s7 cho e2 bản 5 đi", after V5 PASS, `V5.md`). Written BEFORE the S7b flights.
- Main flyer OURS = `e2cm5` (E2 v5, strapdown base, `E2v5_design.md`); ablation ABL = `e0cm5`. The competitor families (IAE, VB, PX4) and their members are unchanged.
- S7b run: only `e2cm5` and `e0cm5` are flown on the same 600 S7 seeds (1200 flights, tag `s7`, files `s7_<flyer>_<seed>.mat`). The 4800 competitor flights of run 50616642830 are reused: their code is unchanged bit for bit since that run (tests/test_e5x.m O: 19 older flyers equal the pre-change step; no commit changed estimator or config of those flyers after 3c9f160 except the additive e5x branch).
- Calibration rule unchanged (Sections 3–5, a = 17 kept frozen from the S7 DEFF, x_max 21 of m_eff 369, grid CF), applied to the 10 flyers {e2cm5, e0cm5, 8 competitors}. Output: `analysis/staged/env/S7_calib_v5.json` (new freeze); `S7_calib.json` (e2cm3) stays as history and is not used by S8.
- Mechanics: M0–M8 as in Sections 11–12 with OURS/ABL replaced; in addition the V5 checks M8-strap (e2cm5 differs from e2cm3 on the stop-distance curves) and M10 (true tilt <= pi/2) apply to the two strapdown flyers. The evaluator change implementing this is committed BEFORE the S7b evaluation; no threshold of Sections 3–12 changes.
- Not decided here: amendment A1 (Holm co-primary W20 and W50, `S8_predebate.md`) stays a pending user decision.

## 14. Amendment: the sig = 0 bound for e2cm5 (user 2026-12-21, "Lm đi"; after the S7b mechanics FAIL)

Post-result change of a MECHANISM check only (no performance threshold, no calibration rule, no ratio was
read). S7b failed M4a and M8 on one flight, e2cm5/94206, whose identified law sits on the sig = 0 bound.
`S7_v5.md` (Diagnosis) shows the fit is an exact convex solve, sig = 0 is its optimum, and the true wind of
94206 has a resolvable gust of only about 0.1 m/s, below E2's own scatter (0.23 m/s). So for `--version v5`:

- M4a: e2cm5 needs `law_sig >= 0` (was > 0); everything else of M4a stays (law present, T > 0, q >= 0,
  >= 1 update applied, em = law within 1e-12, moved from build).
- M8: the sig = 0 allowance of Section 12 extends from e0cm5 to e2cm5; negative values still fail.
- The v3 path (e2cm3, S7_calib.json) is unchanged.

The SAME S7b tables (run 50828544988 merged with run 50616642830) are judged again; no new flight.
Code: `experiments/ml/dg2_eval.py` (new `sig0_applied`, default empty, DG2 unchanged),
`experiments/ml/s78_eval.py`; planted tests in `experiments/ml/test_s7b.py`.

## 15. Amendment: IAE and VB also on E2 v5's base (S7c; user 2026-12-22, "Làm IAE VB nền mới", "Bay S7 đối thủ nền mới"). Written BEFORE the S7c flights.

Reason: `AKF5_design.md`. e2cm5 was compared with IAE / VB flyers on the older v2 base, so part of its lead was the base. The S7 numbers of the 10 flyers of version v5 are
already known (`S7_v5.md`); this amendment can only make the opponents of E2 stronger or leave them as they are, never weaker (item 2).

1. **Flights.** Six flyers, `iaer5 iaert5 iaer1005 iaert1005 vb5 vbt5`, on the 600 S7 seeds 94001-94600: 3600 flights, tag `s7`. The 6000 flights of version v5 are reused
   (their code is bit-identical: `tests/test_e5x.m` O, and `akf5_step` is reached only by the six new names).
2. **Families** (version `v5b`, 16 flyers): IAE = the 4 new + the 4 old members, VB = 2 new + 2 old, PX4 unchanged. The opponent at S8 is, as in Section 4, the member with the largest mean S at its own
   calibrated c on S7, over BOTH bases. Ties within 0.1 m go to the same-base member.
3. **Margin.** The design effect stays the one frozen in `S7_calib_v5.json` (1.6278: a = 17 of 600, x_max 21 of 369), so E2's scale and the P2 band cannot move because flyers were added.
   The six new design effects are logged; if one exceeds 1.6278 it is reported, not used.
4. **Mechanics.** M0-M8, M8s, M10 as in Sections 11-14 on the 9600 rows; M10 (true tilt <= pi/2) also covers the six new flyers; new M8c per new flyer: its stop-distance curve differs from its v2-base
   twin's on every seed entered by both. No threshold changes. FAIL = no freeze file, hypotheses only, STOP.
5. **Judgement at S8.** P1, P2 and the verdict table are unchanged (W 20 main, all three families). New secondary S1b: e2cm5 against the strongest SAME-BASE member of IAE and VB (chosen on S7), W 20 and
   W 50. The paper reports both the opponent of item 2 and S1b.
6. **What the paper may say.** E2 still has, besides the wind law, its noise awareness and its fuller drag calibration, which the published competitors do not have; the effect of the wind law alone is
   e2cm5 / e0cm5 (S4), not e2cm5 / IAE.
7. **Freeze.** Output `S7_calib_v5b.json`; it replaces `S7_calib_v5.json` for S8 (kept as history). Because of item 3 the entries of the 10 old flyers must be identical in both files; checked after the run.
   If E2's lead over IAE / VB shrinks or vanishes, that is the result; nothing is re-tuned.

Code: `experiments/ml/s78_eval.py` (version v5b), `experiments/ml/s7c_merge.py`, planted tests `experiments/ml/test_s7c.py`. The S7c flights start only after `tests` is green on the flight code.

## 16. Supplement: simple stop rules as rivals (user 2026-12-22, "Làm đi"; written after S7 was read and before any S8 flight)
Why: a reviewer will ask whether the drone needs its own error bound at all. Two rules that need no filter covariance are therefore scored on the S8 flights. **Secondary results; P1, P2 and the main verdict of Sections 1-15 do not change.** No extra flight.

### 16.1 Rules (tool `experiments/ml/s8_rivals.py`, tests `test_s8_rivals.py`)
- `fixed`: stop at D = k, one distance for every flight.
- `wstd`: stop at D = k s^-p, s = standard deviation of the flyer's own wind estimate over the last 60 s before the entry (the simple rule that ranked real flights as well as E2 did, `RL.md`).
- Each rule on each estimator `e2cm5 e0cm5 iaer1005 vb5 e0p_def` (PX4 without drag fusion has no wind estimate: `fixed` only). k and p are fitted on the 600 S7 flights with the same allowance as every own bound (17 lost of 600)
  and FROZEN in `S7_rivals.json`. S8 uses them unchanged.

### 16.2 What S7 already shows (known when this was written; `S7_rivals.md`)
On E2's own estimator the `wstd` rule reaches the same distance as E2's own bound (cross-fitted 1.004 [0.979, 1.031] at W 20, 0.997 [0.970, 1.024] at W 50). Every rule on an estimator that does not apply the wind law is shorter (E2 / it >= 1.19 at W 20, >= 1.27 at W 50).

### 16.3 Reported at S8 (R = mean S of `e2cm5` with its frozen own-bound scale / mean S of the rule; day-block bootstrap, 90 % interval; label of Section 5)
- **V1** `e2cm5` against the rule that was strongest on S7 on any OTHER estimator (`best` in `S7_rivals.json`: `e0cm5:wstd` at both widths). WIN = lower bound > 1.
- **V2** `e2cm5` against `e2cm5:wstd` and `e2cm5:fixed`. Expected before S8: a tie with `wstd`, a win over `fixed`.
- **V3** lost flights per wind source (asit, motus, wfip2) for every rule and for the own bound. Descriptive.
- No multiplicity correction: secondary, all rows are printed, none is dropped.

### 16.4 What the paper may say
- V1 WIN: "a simple stop rule on a filter that does not learn the wind does not replace E2".
- V2 tie with `wstd`: the paper says so, and does NOT claim that E2's own bound stops better than a rule fitted on 600 flights. It may say that the own bound needs one scale and no fitted relation between wind and distance.
- V1 not WIN: the claim that learning the wind law pays is withdrawn from the abstract, whatever P1 gives against IAE, VB and PX4.

## 17. Supplement: two changed conditions (same date; no flight at this commit; flown only when the user names the runs `cimu` and `cmas`)
Why: S8 has one drone and one sensor set. These runs show whether the order of the flyers survives a change nobody was told about.
- **Conditions** (`config/p3n_condition.m`, truth side only; no flyer, no controller and no frozen scale is told):
  `imu` = gyro noise, accelerometer noise and gyro scale error at the ICM-20689 datasheet maxima; `mass` = +20 % true mass (a RANGE value, 1.6 kg).
- **Runs:** tag `cimu` (cond `imu`) and `cmas` (cond `mass`), each the 139 clean dev segments x `e2cm5 e0cm5 iaer1005 vb5 e0p_def` = 695 flights, set `s3`, split `pair`, nparts 37, post `s5_check`. S8 segments are not used, so nothing here can touch the main result.
- **Evaluator** `experiments/ml/cond_eval.py`: scales frozen on S7 (`S7_calib_v5b.json`), nothing refitted. Mechanics K0-K4 (all rows, complete files, exactly one override, complete export, tests green); a FAIL prints no ratio.
- **Reported** for W 20 and W 50: mean S and lost flights per flyer, `e2cm5` / each other flyer with the 90 % day bootstrap, the nominal values on the same segments beside them.
- **Reading, fixed now:** KEPT if the lower bound of `e2cm5` / `iaer1005`, / `vb5` and / `e0p_def` at W 20 stays above 1 and `e2cm5` loses at most 7 of 139 (5 %); otherwise the paper reports the condition as a limit of the method. No retuning follows.
- Dev segments: the paper may show these numbers only as a sensitivity table, labelled as such, never next to the S8 verdict.

## 18. Amendment: stronger rivals, a gated law hypothesis, the loss rate at equal distance (S7d; user 2026-12-22/23, "Lam du" to: add the secondary result and fly S7 for the 6 strong rivals). Written BEFORE the S7d flights.

Reason: `PRE_S8_REVIEW.md` item 1 (L32) and `FC.md`. The dev run `fc` showed that rivals with a constant wind law tuned beforehand are stronger than the untuned ones. This amendment only makes the opponents
of E2 stronger or leaves them. E2, its scale, the margin and P1 / P2 are not changed.

1. **Flights.** `e0cm5_pool iaer1005_pool iaer1005_q10 vb5_pool vb5_q05 e0p_def_cm` (`FC_criteria.md` Section 2) on the 600 S7 seeds 94001-94600: 3600 flights, tag `s7`. The 9600 flights of version v5b are reused
   (the flyers there are bit-identical: `tests/test_p3n_fc.m` 2-3, and check X of `fc`).
2. **Families** (version `v5c`, 22 flyers): IAE + `iaer1005_pool`, `iaer1005_q10`; VB + `vb5_pool`, `vb5_q05`; PX4 + `e0p_def_cm`. The opponent at S8 is, as before, the member with the largest mean S at W 20 at its own c on S7.
   New: the **law twin** = the stronger of {`e0cm5`, `e0cm5_pool`} (E2 without learning in the flight); and, for the W 50 lines only, the strongest member of every family at W 50.
   The `pool` law was computed from E2's laws on these same 600 segments: that favours the rival on S7.
3. **Margin** as in Section 15 item 3 (a = 17 of 600, x_max 21 of 369). The entries of the 16 old flyers and of the regime must be identical in `S7_calib_v5b.json` and `S7_calib_v5c.json`; checked after the run.
4. **Mechanics.** M0-M8, M8s, M8c, M10 on the 13200 rows; `e0cm5_pool` counts as a flyer that identifies the law and never applies it (M4b, M7, M8). New M4k: at the entry each of the six holds exactly its constant law
   (relative 1e-4); new M8k: its stop curve differs from its unchanged base flyer's on every seed. FAIL = no freeze file, hypotheses only, STOP.
5. **S8 flyers** (so that S8 stays one affordable run): `e2cm5 e0cm5 e0cm5_pool`; per family the W 20 choice, the W 50 choice and the published member of version v5b (`iaer1005`, `vb5`, `e0p_def`). At most 12 flyers, 7200 flights.
   Replaces "the same flyers as S7" of Sections 2 and 9. The calibration file still holds all 22.
6. **P3 (new, confirmatory, tested only if P1 and P2 pass, so no correction is needed):** R_law = mean S `e2cm5` / mean S of the law twin at W 20, each at its frozen c; PASS = lower end of the 90 % day-block interval > 1.
   PASS: "learning the wind law in the flight flies farther than the strongest constant law we tuned beforehand". Not PASS: the paper says that this was not shown, and the abstract does not claim it. P3 does not change the verdict of P1 / P2.
7. **S9 (new, secondary, always printed; W 20 and W 50): lost flights at EQUAL flown distance.** E2 at its frozen c gives the mean commanded distance D (mean of ds over all S8 segments, lost flights included). Every rival is read at the
   same mean commanded distance on the same segments: a mixture of the two neighbouring grid scales whose mean ds is exactly D (the commanded distance is known on board; the loss is not used for the matching). Reported per rival:
   share lost, difference in percentage points and ratio to E2, 90 % day-block interval with the matching repeated in every replicate. A rival that cannot reach D on the grid is reported at its largest distance and labelled.
   Known when written (exploratory, in-sample, untuned rivals, `FC.md`): S7 at 100 m: E2 4.7 %, `e0cm5` 16 %, `e0p_def` 21 %, `vb5` 30 %, `iaer1005` 32 %. It is the same trade-off curve as P1 read at equal distance; it can never replace P1.
   At E2's FROZEN scale (the operating point S8 will use; same S7 tables, computed 2026-12-23 before the S7d flights): D 87.6 m, E2 2.3 %, `e0cm5` 5.9 %, `e0p_def` 11.6 %, `vb5` 12.3 %, `iaer1005` 13.2 %;
   W 50: D 159.7 m, E2 2.8 %, 18.0 %, 44.9 %, 42.5 %, 44.1 %.
8. **What S7d itself may trigger.** Nothing is re-tuned. If E2's in-sample ratio at W 20 against the chosen member of a family or against the law twin is <= 1, S8 is not flown before the user has decided.

Code: `experiments/ml/s78_eval.py` (version v5c), `s7c_merge.py --to v5c`, planted tests `test_s7d.py`. The S8 judge (`mechanics_s8`, `s8_flyers`, `equal_distance`, P3; tests `test_s8_judge.py`) follows these rules; it accepts only `S7_calib_v5c.json`
and prints no ratio unless every one of the 600 x n flights passes the mechanics (L33).

## 19. Amendment: a PX4 rival with exactly E2's sensors (S7e; user 2026-12-23, "Lm đi" to: code, tests and criteria for the same-sensor PX4, no flight). Written BEFORE the S7e flights.

Reason: bug L35 (`STRONG_diag.md`). `e0p_def_cm` gets a perfect three-axis field, which also shows the tilt; `e0p_def` gets a disturbed one. No PX4 variant flown so far has E2's sensors. E2, its scale, the margin, P1, P2 and P3 are not changed.

1. **Flyer `e0p_def_hd`**: `e0p_def` with the heading sample that E2, IAE and VB get (yaw + 1 deg white noise, 200 Hz), fused by PX4's own yaw equation (`yaw_fusion.cpp`, v1.15.4: H = 1 on the earth-frame z attitude error, gate EKF2_HDG_GATE 2.6,
   the whole gain column) with E2's noise value (two raw samples averaged per 100 Hz step, floor 0.01^2 rad^2), yaw reset after 1 s without a fusion (`ev_yaw_control.cpp`). No magnetometer and no declination are fused. Everything else is `e0p_def`.
   Not PX4's `EKF2_MAG_TYPE 1`: in v1.15.4 that setting still fuses all three axes and zeroes only the two tilt gains (`mag_fusion.cpp`), so velocity and biases still learn from the field.
2. **Flights.** 600 S7 seeds 94001-94600, 600 flights, tag `s7`. The 13200 flights of version v5c are reused (the older PX4 flyers are bit-identical, checked in closed loop; the other flyers' files are not touched).
3. **Version `v5d`** (23 flyers): PX4 family + `e0p_def_hd`. The opponent rule does not change: the member with the largest mean S at W 20 at its own c on S7, **whatever its compass**. So P1 is still judged against the strongest PX4, also when that one has more information than E2.
   Margin as before (a = 17 of 600, x_max 21 of 369). The entries of the 22 old flyers, the regime and the twins must be identical in `S7_calib_v5c.json` and `S7_calib_v5d.json`.
4. **S8 flyers:** those of Section 18 item 5 plus `e0p_def_cm` and `e0p_def_hd` always. S8 is judged only with `S7_calib_v5d.json`.
5. **S10 (new, secondary, always printed):** E2 / `e0p_def_hd`, E2 / `e0p_def_cm`, E2 / `e0p_def` at W 20 and W 50, all and by wind class, each row with its compass. The paper names `e0p_def_hd` as the comparison with equal sensors and may not call `e0p_def_cm` equal.
6. **Mechanics.** M0-M8, M8s, M8c, M8k, M4k, M10 on the 13800 rows; new for `e0p_def_hd`: M8k (its stop curve differs from `e0p_def`'s on every seed), and no law (M4b). FAIL = no freeze file, hypotheses only, STOP.
7. **What S7e may trigger.** Nothing is re-tuned. If E2 / `e0p_def_hd` in-sample at W 20 is <= 1 overall, S8 is not flown before the user has decided. The strong-wind value is reported whatever it is.
   Known when written (HYPOTHESIS, `STRONG_diag.md`): median distance to 10 m error in strong wind about 113 m expected for this flyer, E2 120 m, `e0p_def_cm` 135 m.

Request: mode p3n, tag s7, set s7, seeds "s7", flyers [e0p_def_hd], split pair, nparts 40, post `s5_check('s7', ..., struct('flyers', {{'e0p_def_hd'}}))`. Flown only when the user names the run.
Code: `config/p3n_flyers.m` (`_hd`), `estimator/e3p_model.m`, `e3p_init.m`, `e3p_step.m`, `s78_eval.py` / `s7c_merge.py` version v5d; tests `tests/test_p3n_hd.m`, `test_s7e.py`, `test_s8_judge.py`.

## 19b. One repair of `e0p_def_hd` after the S7e FAIL (user 2026-12-23, "Sửa PX4 một lần": code, tests, criteria; no flight). Written BEFORE any flight of the repaired flyer.

`S7e.md`: the first version lost its attitude with GNSS on in about 2 % of the flights (L38); no scale was frozen and no distance was read. The files of run 51302058614 are not used again.

1. **Cause, reproduced on short synthetic stretches** (test seeds 92811-92819, GNSS on): with H = 1 on the vertical the tilt error of the first seconds is read as a yaw error and fed back (tilt error up to 47 deg, 17 resets, 216 m off).
   Our heading sample is a 3-2-1 Euler yaw; PX4 v1.15.4's H = 1 fits a heading projected with the filter's own tilt.
2. **Repair (estimator):** the Jacobian of the 3-2-1 yaw, as in PX4 v1.14.3 (`compute_yaw_321_innov_var_and_h`, derivation.py:256-271), the same row E2, IAE and VB use. Gate, gain, noise and reset rule unchanged. On the 8 stretches: no reset, tilt error at most 6.9 deg.
3. **Repair (mission, L39):** no phase goes past the last wind sample (1600 s); such a flight ends as a non-entry (lost, as Section 8), `reenter_cut` logs the missing time. Flights that fit in the 1600 s are bit-identical, so the 13200 flights of v5c stay valid.
4. **Dev gate first (new rule after L38): `e0p_def_hd` on the 139 dev segments** (tag fc, set s3, 139 flights), judged by `experiments/ml/hd_gate.py` on mechanics only, no distance computed:
   H1 139 files; H2 all enter (every flyer of `fc` did); H3 position error with GNSS on, from 20 s after the regain to the entry, at most 10 m in every flight; H4 true tilt before the entry at most 60 deg; H5 a heading reset with GNSS on in at most 7 flights (5 %); and `s5_check('fc')` with this flyer without a failed row.
5. **Gate PASS:** S7e is flown again exactly as Section 19 (600 flights, version v5d), when the user names it. **Gate FAIL, or S7e FAIL on mechanics again:** the flyer is dropped, no second repair; S8 is judged with `S7_calib_v5c.json`,
   the code returns to version v5c for the S8 judge, and the paper states that its strongest PX4 variant has a three-axis compass, i.e. more information than E2.

Request (dev gate): mode p3n, tag fc, set s3, seeds of `v5_seeds`, flyers [e0p_def_hd], split pair, nparts 35, post `s5_check('fc', fullfile('results', 'env'), '', '', struct('flyers', {{'e0p_def_hd'}}))`. Flown only when the user names the run.

**Amendment to 19b (2026-12-23, AFTER the 139 dev flights were seen; user "Sửa H2 rồi bay S7").** `hd_gate.py` counted a flight with `out` = 1 as not entered; item 4 never said so. `out` is the normal end of the final pass
(error beyond `e_stop` = 1000 m), after the entry (`HDG.md`, L40). The script now applies H2 as written: `entered`. No threshold moves; the same 139 files are judged once more. On PASS, S7e is flown again exactly as Section 19 (item 5).

## 20. S8 preparation (user 2026-12-23, "Chuẩn bị S8": code, criteria, blinded wind on a new branch `data-s8`; no flight). Written BEFORE any test-day wind was fetched.

E2, the frozen scales, the margin, P1, P2, P3 and the rule for the opponents do not change. This section closes what Sections 6, 8, 9, 16 and `PRE_S8_REVIEW.md` left open.

1. **Frozen file:** `S7_calib_v5d.json`, sha256 `2aaf08f0668c7ebd88deac367ad706aaf4770ca4f6725999d6e81f24a349dbab`. **Flights:** 600 seeds 93201-93800 x the 10 flyers of `s8_flyers`
   (`e2cm5 e0cm5 e0cm5_pool iaer1005 iaer1005_q10 vb5 vb5_q05 e0p_def_cm e0p_def e0p_def_hd`) = 6000, tag `s8`, set `s8`, split `pair`, flown once, when the user names S8.
   Opponents of P1, fixed on S7: `iaer1005`, `vb5`, `e0p_def_cm`; law twin of P3: `e0cm5_pool`.
2. **Section 16 is adopted as written** (V1-V3, wording 16.4). `S7_rivals.json` stays frozen (sha256 `0d9f26ab…`); E2's scale is the same in v5b and v5d (index 11 at W 20, 12 at W 50), so `s8_rivals.py judge` reads v5d.
3. **Test wind.** Same chain, rules and constants as S7 (`S7_data_criteria.md`), `--s8` day guard, checks D-1 to D-6. Days: `s7_dayplan.py s8` (public day lists only): WFIP2 56, ASIT 46, MoTUS 6. A class below 200 after the order of 3.3 = STOP, the user decides.
   - Fetch and cut logs go to files that nobody opens before S8; only the strict print gate's lines (integers and words) are read.
   - **Storage: orphan branch `data-s8`, pushed now.** This amends check B2 ("no `data-s8` ref before the release"): the build container is temporary and the user approved the branch on 2026-12-23. B2 is run before the push. The working branch gets only the sha256 of
     every file (`ci/s8_manifest.sha256`), so a later change of the test wind is visible. Blinding stays procedural (D4): no one opens, summarises or plots the files before the S8 run. The paper says "blinded by procedure", not more.
4. **Release guard.** `sim.yml` refuses set `s8` unless `ci/s8_release.json` is on the commit and `ci/s8_guard.sh` passes: `released_by` = "user" with the user's words; `criteria_commit` and `flight_commit` are ancestors of the run commit;
   no `.m` file and no evaluator (`experiments/ml/*.py`) changed since `flight_commit`; the calibration file has the sha256 of item 1; tag, set, seeds and flyers are exactly those of item 1. Then the jobs take `data/s8` from `data-s8`, check it against
   the manifest and write `data/s8/RELEASED`; the MATLAB loader keeps refusing without it. Any other set still refuses test rows, and set `s8` refuses calibration rows.
5. **After the release.** A job that dies (runner, network, time limit) is resumed; existing flights are kept, no seed is dropped or replaced. Mechanics (`mechanics_s8`) FAIL or INCOMPLETE = no ratio is printed; hypotheses only, STOP, the user decides.
   A code change after the first S8 flight voids S8 as a blind test and the paper would have to say so.
6. **Secondary tables** (`experiments/ml/s8_tables.py`, all printed, none a claim; they replace the "separate scripts" of Section 6):
   - **T1 by wind source** (motus, asit, wfip2): E2 / each opponent and the law twin at the frozen c, W 20 and W 50, lost flights.
   - **T2 self-report:** 2-DoF NEES 60 s after the entry per flyer: mean / 2, median, share inside the 95 % value 5.991; NaN rows counted.
   - **T3 true run** without a stop rule: median L20 and L50 per flyer and class.
   - **T4 S7 to S8:** each ratio of P1 and P3 on S7 (in-sample) beside S8.
   - **T5 make-up of the sets:** segments per class and source, quartiles of `u_mean_20m` and `sigma_u`, S7 against S8. Explains, never changes a verdict.
   - **T6 advantage against tolerance** (`PRE_S8_REVIEW.md` item 6): W 10, 20, 30, 40, 50 (+-5 to +-25 m), E2 / each opponent and the law twin. S7 has no scale at W 10, 30, 40, so all five use the same cross-fit inside S8: 5 folds of whole days (seed 0),
     the scale of each flyer = the smallest grid c with at most floor(17/600 x n) lost on the other four folds, applied to the fifth; ratio of mean S with the 90 % day-block interval (scales held). It is a curve for the reader; at W 20 the frozen-scale numbers of P1 are the result.
7. **Outage-replay Q tuner (Goodall class) is dropped (L34).** Decided on 2026-12-05 as one more competitor, not built. Reasons: (a) the question it answers, "is a well-tuned process noise enough?", is asked by `e0cm5_pool`, the strongest rivals `_q05`, `_q10`, `_pool`
   and the law twin P3; the constants of `_pool` come from E2's laws on all 600 S7 segments, more data than one flight can replay; (b) IAE and VB are the in-flight adaptive rivals. **What this does not show:** a tuner that adapts per flight could beat a constant.
   The paper names the class (Goodall 2009) as related work that was **not flown**, and makes no claim against it.
8. **Truth with a linear drag (user decisions 2026-10-13 and 2026-12-04, L34): run `cdrag`,** a third condition of Section 17. `config/p3n_condition.m` `drag`: the true drag is Chen & Bai's linear fit (`truth_drag.case` 'L'); no flyer and no controller is told.
   139 dev segments x `e2cm5 e0cm5 e0cm5_pool iaer1005 vb5 e0p_def e0p_def_cm` = 973 flights, set `s3`, split `pair`, nparts 37, evaluator `cond_eval.py` with `S7_calib_v5d.json`. Reading, fixed now, as Section 17: KEPT if the lower bound of `e2cm5` / `iaer1005`,
   / `vb5`, / `e0p_def_cm` at W 20 stays above 1 and E2 loses at most 7 of 139; the law twin's ratio is printed beside it; otherwise the paper reports the drag form as a limit. No retuning follows. Dev data: a sensitivity table only.
   It does not block S8 and changes nothing in it. Flown only when the user names the run.
9. **C0** (upper bound) stays dropped (user 2026-12-22). S8 has no oracle flights.
10. **Request and order of the run** (sizing from the measured walls of the same 10 flyers on S7: 212 job-hours; `nparts` 119 has no common factor with 10 flyers: about 1.9 h per job, 3 waves of 40, about 6 h). `ci/sim_request.json`:
    `{"mode": "p3n", "engine": "matlab", "tag": "s8", "set": "s8", "seeds": "s8", "split": "pair", "nparts": 119, "max_parallel": 40, "flyers": [the 10 of item 1, in that order], "post": "s5_check('s8')", "purpose": "..."}`.
    Order: the user names S8 -> `ci/s8_release.json` (with the user's words, this file's last commit and the commit whose `tests` run is green) -> push the request -> `s78_eval.py judge` -> `s8_tables.py` -> `s8_rivals.py extract` and `judge` -> report. All with `S7_calib_v5d.json`.
11. **Rehearsals done before the release** (calibration data only, no test wind): the 6000 S7 rows of the 10 flyers relabelled as S8 pass the gate and give back the S7 ratios (1.208, 1.210, 1.118, law twin 1.088);
    the loader, the run and the two exports are flown on a copy of the repository with relabelled calibration wind and unit-test seeds.
    Seen there and stated now: in-sample, the `wstd` rule on E2's own filter flies 5 % farther than E2's own bound at W 20 (0.948, it uses 17 lost flights, E2's bound 14) and equal at W 50 (1.015); cross-fitted it was a tie (16.2). Section 16.4 says what the paper writes in either case.
