# C0 criteria: the oracle-based limit in 3D — perfect state at the loss, and knowing the future wind

DRAFT 2026-12-14 by Research, **before any oracle flight**; not yet committed or approved (open questions at the end).
Governing: `CLAUDE.md` (rule 5: real estimators never read truth); `PLAN_v5.md` revision 2026-12-13 (C0, "the oracle runs are a
separate small stage ... criteria first"); the 2D precedent `OB_criteria.md` / `OB.md` and `CE2_criteria.md`; `S6_criteria.md`
(flyer list, dev segments, the "stronger" rule). On any FAIL of a mechanics check: STOP, hypotheses only. No threshold below is
changed after a number is seen.

## 1. Question and what the paper may claim

**Question.** At the tolerance W 20 (±10 m; W 50 logged), how much farther could a flyer go (a) if its state and wind were
perfectly known at the final-pass loss, (b) if it also knew the future wind, than the best real flyer?

**Name (as OB).** "Oracle-based performance bound", not "physical limit": O-init bounds estimators that dead-reckon on the same
sensors and drag model after the loss; it does not bound a method with new information (a map, a beacon). PLAN_v5's wording
"no estimator ... goes much farther" is stronger than the oracles can show (ambiguity A1, below).

**Prior numbers (2D, development, pre-audit code, uncleaned wind; `OB.md`):** O-init / best competitor 1.24-1.46 at W 20,
1.68-1.95 at W 50; O-full / O-init at least 4.2-5.4 (censored, lower bounds). The thresholds in Section 4 were set after seeing them
(disclosed); the 3D numbers are unseen.

## 2. The oracle flyers (do not exist in 3D)

Checked 2026-12-14: no oracle in `estimator/`, `experiments/p3d/`, `config/p3n_flyers.m` (the word occurs only in a comment of
`e3g_post.m:7`). The 2D ones are `e2oi` / `e2of` (`wpn_simulate.m:702`, loss logic at `:1363-1412`). To build (ticket C0-1, Kỹ thuật,
tests first, review by Engineering):

| | name | built from | what it may read, and when |
|---|---|---|---|
| O-init | `e2oi3` | the e2cm configuration (path 'ours', E2 law on, same calibration, same vibration-noise model) | **truth at ONE instant: the first filter step at or after the final-pass loss** (the second outage; the first step with the GNSS fix missing after the vehicle crosses the edge). Writes into the filter: position, velocity, attitude, gyro and accelerometer bias, the wind (3 axes, the truth's 10 s low-pass over the past 10 s, gust slot 0) and the truth drag law of the vehicle (at its mass); each with the covariance it implies (floors as OB: 1e-4 m²/s², 1e-8 rad², 1e-6 m²/s⁴; the 3D floors for position / velocity / bias are set by the engineer from the sensor model and written into the test, NUMERIC). **Nothing after that step:** it dead-reckons with its own wind law (σ, T, q) and its own noise model |
| O-full | `e2of3` | `e2oi3` | everything O-init reads, plus the **future wind**: at **every** filter step of the final-pass outage the wind slots (mean = the truth's wind of that step, 3 axes; gust slot 0; floor 1e-4 m²/s²) are overwritten from the truth wind series. This is the only other truth read |

- **Difference from the 2D O-init, disclosed:** 3D O-init also sets position, velocity and gyro bias (2D set wind, accelerometer bias and tilt);
  "perfect state" must include the ~2 m position error at the first loss (`S5_5g.md`, C5a 2.29 m), which is of the order of W 20's half-width of 10 m.
- **Isolation (CLAUDE.md rule 5, labelled).** The oracle is **the one allowed truth read**, and only for these two flyers: it is passed as a separate
  argument `orc` (built in `p3n_setup.m` from the truth state), never inside `fc` / `n3.e3x`; the code that uses it lives in new files
  `estimator/e3o_*.m` only; the flight records `r.params.mode = 'oracle'`, `r.oracle.t_read` (finite, once for O-init), `r.oracle.n_future`
  (steps with the future wind: 0 for O-init); a real flyer's config holds no `oracle` field. `tests/test_e3x_isolation.m`, `test_p3n_c4b.m`
  keep their lists (real flyers unchanged: 0 hits) and a new test asserts the same grep for `e3o_*.m` is the only place with `orc`.
  Oracle flights are **never exported as flyers for the maps or for C1**; they enter only the L\* ratios here.
- **Platform:** the oracles fly the same mission on the same segments and seeds as the real flyers (paired), `cfg.sim` empty, no other TEST ONLY setting.

## 3. Data, seeds, run

- **Dev (now):** the 60 segments of `S6_criteria.md` Section 2 (seeds 92652 ... 92799, listed there; purpose: S6 and C0 dev, nothing judged);
  oracles 2 x 60 = **120 flights**, `nparts` 40 (3 per job), tag `c0d`. The real flyers' flights are S6's files (same commit: if the commit differs,
  the 10 real flyers are re-flown first; stated in the report).
- **Test (S8):** the 600 test segments (seeds 93201-93800, `S6_criteria.md` Section 5), the same 10 real flyers + the 2 oracles in the S8 run: 1200 oracle flights
  (GIẢ THUYẾT: 1200 x 123.6 / 40 / 3600 = 1.03 h, 1.3 h with SAFETY 1.25, at e2cm's 123.6 s, `S6_criteria.md` Section 4; the C0 dev run measures it).
- Calibration seeds 94001-94600: no oracle flights (nothing to fit).
- **Mechanics checks of C0 dev (CHECK, fixed now):** (M1) 120 of 120 flights complete and enter (0 non-entries; the S6 envelope rule applies);
  (M2) O-init: `t_read` finite, within one filter step of the detected loss, `n_future` = 0, wind slots at that step equal the truth's 10 s low-pass (rel. <= 1e-9),
  position / velocity / attitude errors of the filter at that step <= 1e-6 (SI) before the update; (M3) O-full: the filter wind error to the truth through the whole outage
  has maximum <= 1e-6 m/s (2D: `ewfmax` about 0) and `n_future` = the number of outage steps; (M4) no real-flyer file contains `oracle`; the isolation tests green on the
  run's commit; (M5) S5's C5 sanity (finite logs, ordered events) for the oracles; (M6) wall per flight <= 3600 s, reported per oracle.
  Verdict of the stage's mechanics: all M1-M6; else STOP.

## 4. Metric and decision rules (fixed now; judged at S8 on test segments, read on dev only as a range)

- **L\*_W** (W = 20 judged, 50 logged): the S5 export columns `L20`, `L50` with `dref 'entry'` (distance from the entry until the true error first exceeds W/2),
  and `cen20`, `cen50`. A censored oracle value is a lower bound: no imputation; the share censored is printed per W; if > 20 % of the oracle flights
  at W 20 are censored, every ratio with that oracle is labelled "lower bound" (as OB). The real flyers have 0 censored by the S5 check.
- **Best real flyer.** Test: the real flyer (among the S7 "stronger" choices, `S6_criteria.md` Section 1, and e2cm itself) with the highest median `L20` on the **S7 calibration segments**,
  fixed at the freeze. Also logged: the real flyer with the highest median `L20` on the test segments (post-hoc, conservative); **the claim uses whichever gives the smaller ratio.**
  Dev: the highest median `L20` over the 60 dev segments (descriptive; it favours the real flyers, so it is conservative for the ratio).
- **Ratios, per segment, paired:** R1 = L\*(O-init) / L\*(best real); R2 = L\*(O-init) / L\*(e2cm); RF = L\*(O-full) / L\*(O-init).
  Each: Hodges-Lehmann estimate on the log ratios (`wsr_hl` / `br_eval.pair`), 95 % CI by a **day-block bootstrap** (resample wind days, 2000 reps,
  `ap_predict.boot_ratio`), per class and overall. The overall W 20 line is the claim; classes are logged.
- **Labels at W 20 (overall):**
  - **TIGHT:** the CI upper bound of R1 < 2.
  - **ROOM-B:** R1 >= 2 and the CI lower bound of R1 > 1.5.
  - **ROOM-C:** R1 >= 3.
  - **NEAR (ours):** the CI upper bound of R2 < 1.15 (e2cm within 15 % of the bound).
  - **FW-4:** the CI lower bound of RF >= 4; **FW-2:** the CI lower bound of RF >= 2 and not FW-4; **FW-0:** otherwise.
  - A point matching none of TIGHT / ROOM-B / ROOM-C (R1's CI straddles 2) is **UNRESOLVED**; both can hold (ROOM-B and ROOM-C are checked first, then TIGHT).
  The numbers 2, 1.5, 3, 1.15 are the user's thresholds of OB (`OB_criteria.md`); 4 and 2 for FW are new (GIẢ THUYẾT: chosen as the round numbers below the 2D lower bounds 4.2-5.4).

## 5. What the paper may claim, per outcome (written before any number)

| outcome at W 20, test segments | claim | claim NOT allowed |
|---|---|---|
| TIGHT and FW-4 | "On N measured wind segments, an estimator that knew its state and the wind perfectly at the loss would go at most R1 (CI) times farther than the best real flyer; knowing the future wind would multiply L\* by at least RF. The error after the loss is dominated by the unknowable wind." Under the name "oracle-based bound for dead-reckoning on these sensors" | "no estimator can do better"; "physical limit" for any method with extra information |
| TIGHT and FW-2 | the same with RF stated as "at least 2" | "the wind after the loss dominates" without RF's number |
| TIGHT and FW-0 | R1 only; the future-wind claim is dropped | any statement on future wind |
| ROOM-B | "a better state at the loss could still add up to R1; our flyer reaches the share R2 of the bound" (a gap analysis); C0 is not sold as a limit | "near the limit" |
| ROOM-C | no limit claim; to the user (direction: a better estimator is worth searching) | |
| NEAR | in addition: "e2cm is within 15 % of the oracle bound" | any statement that ours is optimal |
| UNRESOLVED | the numbers and CIs, no claim | |
| W 50 | reported with its labels; **never a claim of its own** (W 50 is logged, PLAN_v5 revision) | |

Dev numbers (60 segments) are a range and a mechanics check: **never quoted as a result**; they decide nothing.

## 6. Ambiguities and open questions (for the director)

- **A1** PLAN_v5 C0 says "the physical limit ... no estimator, ours included, goes much farther": the oracles only bound dead-reckoners (Section 1). Recommend the paper's wording follow Section 5; the user confirms.
- **A2** PLAN_v5 C0 says "at most about x2" for perfect knowledge, OB measured 1.24-1.95 (W 20 / 50) in 2D: TIGHT's cutoff of 2 is applied at W 20 only; this stays as written.
- **A3** Whether 3D O-init should also write position / velocity (this draft: yes, "perfect state"); the alternative is OB's 2D set (wind, bias, tilt), which keeps continuity with OB but is not "perfect". **Q-C1** to the user: recommend as drafted. **Answered 2026-12-14 (user): as drafted — position and velocity included.**
- **A4** The oracle's drag law: truth drag of the seed (`p3n_truth_drag`, tdb2a) read at the loss instant (this draft) vs at the calibration (OB). Only the loss instant is used, so that "truth at the loss" is the single read.
- **Q-C2** The best-real-flyer rule (calibration-chosen, with the post-hoc test-best as a conservative check) vs a single rule: recommend as drafted.
- **Q-C3** Whether C0 dev should fly before S7 (recommended: after S6, parallel with the S7 data build, 120 flights, 3 flights per job, GIẢ THUYẾT about 7 min at 150 s each).

## Notes from the C0-1 review (2026-12-14; nv-soat-loi, no blocking finding)

- Read instant: the oracle reads at the first GNSS epoch without a fix after the final-pass entry (test: 0.185 s after
  the entry, nothing read in between). This is "within one GNSS period of the entry"; the C0 report states it.
- Low-pass wind: `p3n_orc` averages the total truth wind (mean + Dryden gust) over 10 s; the 2D `loss_reset` averaged
  the measured wind only. Stated in the C0 report next to the 2D/3D differences.
- Drag calibration cannot overwrite the oracle's drag after the read: S5 check C2a requires t_cal_end < t_entry
  (105/105 in 5g), so the calibration is applied before the read. The C0 dev run logs t_cal_end and t_entry per flight.

## 7. Amendment 2026-12-22: the oracles on the v5 base (written before any 3D oracle flight)

User 2026-12-22: "Làm mức trần 3D". Sections 1-6 were written for `e2oi3` / `e2of3` on the first base (e2cm). The main flyer is now `e2cm5`, so the bound must be that of `e2cm5`.
Where this section differs from Sections 2-4 it replaces them. The thresholds and labels of Section 4 are unchanged. No 3D oracle flight exists at this commit.

**What was known when this was written:** all S7 numbers (`S7c.md`: `e2cm5` / IAE 1.21 at W 20 at equal safety), the V5 dev results on these same 139 segments, and the 2D prior of Section 1.

### 7.1 Flyers
- `e2oi5` (O-init) and `e2of5` (O-full) = `e2cm5` (strapdown base, `E5X_STEP`, its own law) + the oracle block `E3O_STEP`. The same single read and the same floors as Section 2.
- **One change of what is read:** the gust slot is set to (truth wind of the instant - low-pass) at variance `p_wind`, not to 0 at the stationary variance. The total wind at the loss is then exactly known,
  as the user approved ("gió hiện tại", 2026-12-14). It gives the oracle more information, never less.
  Seen before this choice, on 4 seeds of a 10 s scripted test mission (mechanics seeds 92834-92837, Octave, not a result): the oracle starts at 0 m and grows to 1.9-4.1 m in 10 s with the old write, 0.9-3.6 m with the new.
- `e2oi3` / `e2of3` stay in the code and are not flown.
- The bound is that of an estimator with THIS sensor set, THIS noise model and dead reckoning. It is not a physical limit (Section 1).

### 7.2 Run (tag `c0d`; only when the user names it)
- The 139 clean dev segments of V5 (`v5_seeds.m`, `V5_dev_segments.csv`), not the 60 of Section 3. Flyers, all on ONE commit: `e2cm5 iaer1005 vb5 e0p_def e2oi5 e2of5` = **834 flights**.
  The real flyers are `e2cm5` and the S8 opponents chosen on S7. `iaer1005` and `vb5` have never flown these segments.
- `nparts` 37 (coprime with 6), split `pair`, post `s5_check('c0d')`. Estimate 834 x about 140 s / 37 = 53 min (V5 medians: 153 s for `e2cm5`, 89 s for `e0p_def`).
- Evaluator: `experiments/ml/c0_eval.py` with `--tests-green` once the workflow `tests` is green on the run commit. Calibration seeds and S8 seeds are refused.

### 7.3 Mechanics (a FAIL: no ratio is printed, STOP)
M0 834 expected rows. M1 every flight complete, finite, no setup override. M2 one read within one GNSS period (0.2 s) of the entry, errors of position / velocity / attitude / wind at it <= 1e-6.
M3 O-init reads no future wind; O-full writes it on every outage step. M4 only the oracles carry the oracle block and the label. M5 both oracles equal `e2cm5` exactly until the entry
(times, first-loss error, identified law). M6 entered >= 95 %, wall <= 3600 s, no flip. M7 the export is complete. M8 the workflow `tests` is green.

### 7.4 What is reported
- **L\*** (distance until the true error first exceeds W/2), Hodges-Lehmann of the paired log ratios, 95 % day bootstrap: R1, R2, RF with the labels of Section 4; also O-init / IAE and ours / IAE.
- **S** (distance flown at equal safety, the measure behind 1.21; one scale per flyer cross-fitted over the two day folds as in V5; 90 % interval): ours / IAE, O-init / IAE, O-init / ours, O-full / O-init.
- **Share** = log(ours / IAE) / log(O-init / IAE) on S: how much of the gain a perfect state would give over IAE is already obtained by `e2cm5`. Descriptive, no threshold.
- W 20 is the reading; W 50 is logged.

### 7.5 How it will be read (written before the numbers)
- NEAR (upper bound of R2 < 1.15): better knowledge at the loss cannot add much; the gain over IAE is close to what these sensors allow. Then C0 supports the paper's main result at S8.
- TIGHT but not NEAR: room remains between ours and the bound; the paper states the share, not a limit.
- ROOM-B / ROOM-C: a better state at the loss is worth more than our law; no limit claim, and the user decides whether to improve the estimator before S8.
- If O-init is NOT better than ours (R2 <= 1), the oracle is not a bound: STOP and find out why before any use.
- Dev numbers are never quoted in the paper.

## 8. Amendment 2026-12-22: M5 tolerance (after the run c0d and after M5 failed; before any ratio was read)
User 2026-12-22: "Sửa m5 đi". Run 51024195443 failed M5 only: the oracles differ from `e2cm5` before the entry by at most 6.1e-12 relative (`C0d.md`), because M5 asked exact equality between flights on different runner machines.
- M5 now: `entered`, `t_loss`, `t_regain`, `t_entry`, `strap_flag` equal EXACTLY (as before); `e_first`, `law_sig`, `law_T`, `law_q` within relative **1e-9**, the value fixed earlier for the same purpose in `GH_criteria.md` (rule GH-ID).
- Tests: a relative 1e-12 passes, 1e-6 fails, on each of the four columns.
- Nothing else changes: M0-M4, M6-M8, the measures, the labels and the reading of 7.5. The same 834 flights are evaluated once more; no new flight.

## 9. Repair of the oracle, one attempt (user 2026-12-22, "Làm đi"; written before the replay on the fresh streams)
Reason: `C0d.md` Section 3. O-init knows the state but keeps a wind law that is too slow for the wind after the loss, and its drag measurement then drags the correct velocity.
- **Family (fixed):** the same truth read as `e2oi5`, then one of: `off` = no drag measurement in the outage (pure strapdown from the true state); `w2`, `w3` = wind noise (sig_h, q_wbar) x 2, x 3 of the flight's own law. `w1` = `e2oi5` as flown.
- **Pre-gate (no flight):** replay on 3 fresh recorded streams, mechanics seeds 92838, 92839, 92840 (60 s of outage, Octave). T10 = time until the position error first exceeds 10 m, capped at the end of the stream.
  PASS = one member has T10 above that of `e2cm5` on at least 2 of the 3 streams AND a median ratio T10 / T10(`e2cm5`) > 1.1. FAIL = the ceiling is dropped: no oracle flight, no ceiling claim in the paper.
  The 4 streams of `C0d.md` designed the family and do not count.
- **If PASS:** the family is flown on the same 139 segments only after the user names the run; the bound is the member with the largest median L*, and R2 <= 1 then again means: drop the ceiling. No second repair.

### 9.1 Pre-gate result (2026-12-22): PASS
T10 in s (stream length 59.9 s), seeds 92838 / 92839 / 92840: `e2cm5` 18.9 / 18.3 / 15.6; as flown 17.9 / 21.7 / 14.6; **`off` 25.8 / 27.8 / 26.6 (ratios 1.37 / 1.52 / 1.71, median 1.52)**; `w2` 20.1 / 21.7 / 16.7; `w3` 22.9 / 22.8 / 19.0.
At 45 s `off` is the worst of all on two of the three streams (59-67 m against 38 m for `e2cm5`; third stream 44 against 49 m), so it bounds short distances only; at W 50 another member may be the largest. Three streams: a check that the repair works, not an estimate of the ceiling.

### 9.2 The run `c0e` (flown only when the user names it; no flight at this commit)
- Flyers `e2cm5 e2oxoff5 e2oxw25 e2oxw35`, the 139 segments of 7.2: **556 flights**, set `s3`, split `pair`, nparts 37, post `s5_check('c0e')`. `e2cm5` flies again as the reference of M5 and of check X.
- Evaluator `experiments/ml/c0e_eval.py`: M0-M8 as Section 7 and 8 for these flyers; **X**: `e2cm5` has the same L20 and L50 as in `c0d` (relative 1e-6), so the competitors and `e2oi5` are taken from `c0d`. A FAIL prints no ratio.
- Per width the bound is the member with the largest median L*, on S the one with the largest mean S. The choice is made on the same flights and always favours the bound, so it can only make our share look smaller.
- Reading: 7.5 with R2 = bound / ours. The paper may give the share only as "of what this sensor set allows a dead-reckoning filter of this family", dev segments, never as a physical limit.
