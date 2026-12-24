# CRC: the quadrotor vehicle-model rival of Crocoll on the common base (criteria; written before any flight of it)
User 2026-12-24: "Thêm Crocoll", after the finding that IAE and VB were never made for a GNSS loss (`LIT_competitors.md`, last section). This commit holds code, tests and rules only.
**It flies only when the user names the run.**

## 1. Question
Crocoll's navigation (diss. KIT 2015, ch. 6; Crocoll et al., NAVIGATION 61(4) 2014) is the closest published method to ours: a quadrotor, GNSS lost, no added sensor, drag model and wind in the filter.
It is not among the S8 flyers. Its only earlier flights (2D, stage G3f) were on the OLD base, where it lost control 190 times, so they say nothing fair about it.
Does E2 v5 fly farther than it when both stand on the same base?

## 2. Flyers (tag `crc`, `checks/s5_check.m`)

| flyer | what it is |
|---|---|
| `e2cm5` | ours, unchanged; also proves that the run equals the run `fc` (check X) |
| `crc5` | as published: horizontal drag model, quadratic, k_fx and k_fy constant states estimated inside the filter from take-off on and through the outage; wind = static part + first-order Gauss-Markov; datasheet noise |
| `crc5n` | + accelerometer noise measured in flight (E2's own), because the source demands that vibration be treated (Sec. 6.3.4.1) |
| `crc5n_pool` | + the best constant wind law we know, fitted on 597 S7 flights, because the source asks that the wind noise be "at least roughly" matched to the prevailing wind (Sec. 6.5.2) |
| `crc5x_pool` | everything `e0cm5_pool` has (linear, quadratic or mixed drag law fitted on the whole loops, noise, wind law) + the drag estimated throughout: the strongest build we can make |

- Common with E2: strapdown prediction, GNSS velocity, sensors, wind, mission, the wide figure-eight with heading changes (speeds along body x and y, which Sec. 6.4.1.4 asks for; 4 loops against the 30-60 s of
  manoeuvre he found enough). Code: `estimator/e5x_kd_free.m` (the drag scale leaves the consider list), `config/p3n_flyers.m`; the filter step is E2's `e5x_step.m`, untouched.
- Deviations from the source, all disclosed: k_f per body axis, no direction interpolation (eq. 6.58); the "Unified Model" fusion is replaced by strapdown prediction + drag as a measurement (same two sources of
  information, other algebra); first drag value = Chen & Bai's law +-15 % with a broad prior (1 sigma = 100 %), not his +-30 % (3 sigma), because no earlier flight exists; the pooled wind law of the
  `_pool` builds is something a real user would not have (in his favour).
- Beside them, from the run `fc` on the same segments: `e0cm5_pool`, `iaer1005_q10`, `vb5_q05`, `e0p_def_cm` (the S8 opponents).
- First draft, discarded before any flight: the drag was held until the end of the loops and learned only afterwards. It denied him the manoeuvres his method learns from.

## 3. Run and evaluation
- 139 dev segments (`v5_seeds`), set `s3`, split `pair`, 5 flyers = **695 flights**, nparts 39 (coprime with 5), post `s5_check('crc')`. About 27 flight-hours, one wave of 39 machines: about 1 h. No S7 and no S8 segment.
- Evaluator `experiments/ml/crc_eval.py`, tests `test_crc_eval.py`. Mechanics, all must pass, else no ratio is printed: K0-K4 as `fc`; **L** (every build holds exactly its constant law; batch fit only in `crc5x_pool`);
  **E** (the drag scale is an estimate in every Crocoll build and 1 in `e2cm5`; only `crc5` keeps the fixed noise); **X** (`e2cm5` has the L20 and L50 of the run `fc` within 1e-6).
- Score as in `fc`: mean safe distance S at equal safety, one scale c per flyer cross-fitted over two halves of whole days, 90 % day-cluster bootstrap that re-chooses c. **W 20 (+-10 m) is judged**, W 50 beside it.
  Opponent = the build with the largest mean S on these same segments (after the fact, in his favour).
- Printed, not judged: per wind class; every flyer's own bound untuned (c = 1); `crc5x_pool` / `e0cm5_pool` = does estimating the drag throughout help.

## 4. Reading, fixed now (AHEAD: lower end > 1; BEHIND: upper end < 1; LEVEL: otherwise)

| result | what follows |
|---|---|
| AHEAD at W 20, not BEHIND at W 50 | proposed to the user: the strongest build and `crc5n` on S7 (scales frozen there), then on the 600 S8 segments |
| LEVEL at W 20 | no claim "farther than Crocoll" at +-10 m; the user decides whether it still goes to S7 / S8 |
| BEHIND at a width | stop and tell the user. The paper must report it |

- A build that misses the final pass on more than 7 of 139 flights is not quoted as beaten; its cause is looked for first. All four: VOID.
- **The result is reported in the paper whatever it is.** Dev numbers themselves never enter it as results.
- **S8 is not reopened for E2.** No setting of E2 v5 may change because of this run. If the rival later flies the S8 segments, its scale is frozen on S7 before, it is judged by the rule of P1 (lower end > 1 at W 20), and the
  paper says that it was added after the test set had been opened.

## 5. Expected (HYPOTHESIS, written before the flights)
E2 ahead of `crc5` and `crc5n` clearly (their wind law is badly set and the true drag is mostly linear), ahead of `crc5x_pool` by about what it leads `e0cm5_pool`, a few percent at +-10 m. What could make this wrong: the
drag estimated throughout could absorb slow wind errors and help the rival; or absorb gusts and hurt it, more in strong wind.

## 6. Scales on S7 (user 2026-12-24, "Bay Crocoll S7"). Written AFTER the dev run (`CRC.md`) and BEFORE any S7 flight of these builds
- **Run:** `crc5n` and `crc5x_pool`, unchanged since 48c06ee, on the 600 S7 segments 94001-94600 = **1200 flights**; tag `s7`, set `s7`, split `pair`, nparts 79, post `s5_check('s7', ..., struct('flyers', {{'crc5n', 'crc5x_pool'}}))`.
  E2 and the other rivals are not flown again; their S7 flights are the ones behind `S7_calib_v5d.json`. No `.m` file changed between the dev run, where `e2cm5` repeated its older flights exactly, and this run.
- **Scale:** the rule of every S8 flyer, with the frozen margin: the smallest grid c with at most 17 of 600 lost, at W 20 and at W 50 (`experiments/ml/crc_s7.py`, tests `test_crc_s7.py`), written to `CRC_calib.json`.
  `S7_calib_v5d.json` is read, never changed; E2's scale stays 1.2 / 1.3. Fed with the S7 rows of `iaer1005_q10` and `e0cm5_pool`, the program returns their frozen entries exactly.
- **Mechanics (all must pass, else nothing is frozen and no ratio is printed):** C0-C2 complete tables, L constant law held, E drag estimated and noise measured, R the frozen file and its reference table are the right ones.
- **Opponent on the S8 segments:** the build with the larger mean safe distance at W 20 at its own scale on S7 (the rule of Section 4 of `S78_criteria.md`). The other build is reported beside it.
- **Reading:** E2 / opponent <= 1 in-sample at W 20 -> STOP, the S8 segments are not flown before the user has decided. A build with more than 30 of 600 flights (5 %) not in the final pass or flipped = WEAK BUILD, not quoted as
  beaten, cause first; both weak = VOID. Otherwise: scales frozen, and both builds on the 600 S8 segments are proposed.
- Flights whose drag scale lies outside 0.3-3 at the entry are counted and reported (the lesson of the dev run). They stay in the score; the rival is not repaired, because `crc5x_pool` has none and carries the reading.
- S7 ratios are in-sample for both sides and are not a paper result.
- Expected (HYPOTHESIS): `crc5x_pool` close to `e0cm5_pool`, i.e. about 1.09 at W 20 and 1.26 at W 50; `crc5n` about 1.15-1.20 at W 20.

## 7. The two builds on the 600 S8 segments (user 2026-12-24, "Bay Crocoll S8"). Written AFTER S8 was opened and AFTER `CRC_S7.md`, BEFORE any flight of these builds on test wind
- **Status, stated in the paper:** the test set was opened on 2026-12-23 for the ten flyers of S8. This rival was added afterwards. Its builds, scales and this rule were fixed without any flight of it on test wind, and nothing of E2 may change because of it.
  It is therefore a pre-registered **addition**, not part of the original test P1-P3, whose verdict stays as it is in `S8.md`.
- **Run:** `crc5n` and `crc5x_pool` on 93201-93800 = **1200 flights**; tag `s8`, set `s8`, split `pair`, nparts 79, post `s5_check('s8', fullfile('results','env'), '', '', struct('flyers', {{'crc5n','crc5x_pool'}}))`. Flown once.
  E2 and the other rivals are **not** flown again: their S8 flights (run 51343645545) are the reference. The flown code is the one of the dev run, where `e2cm5` repeated its older flights bit for bit, so the two sets are paired on the same segments and draws.
- **Guard:** `ci/s8_guard.sh` accepts a second request, exactly this one, with its own release file `ci/s8_release_crc.json`; it never accepts E2 in it. The release of 2026-12-23 does not release it, nor the other way round. Tests: `ci/test_s8_guard.sh`.
- **Scales:** `CRC_calib.json` (sha256 5f62b07c...) and `S7_calib_v5d.json`, both frozen: `crc5n` 1.2 / 1.4, `crc5x_pool` 1.2 / 1.4, E2 1.2 / 1.3 at W 20 / W 50.
- **Evaluation:** `experiments/ml/crc_s8.py` (tests `test_crc_s8.py`). Mechanics C0-C2, L, E as on S7, and R: both calibration files are the frozen ones and the official S8 export gives back the published `S8_flights.csv`. Any FAIL: no ratio is printed, hypotheses only, stop.
- **Judged:** E2 / `crc5x_pool` (the opponent fixed on S7), mean safe distance at the frozen scales, **W 20**, 90 % day-block interval: the rule of P1.
  - **AHEAD** (lower end > 1): the paper may say that E2 flies farther than the closest published quadrotor method at equal safety, with the note above.
  - **LEVEL:** no claim against this method at +-10 m. **BEHIND** (upper end < 1): reported among the main results; stop and tell the user.
  - **WEAK BUILD** (more than 30 of 600 not in the final pass or flipped): not quoted as beaten, cause first.
- **Beside it, no claim:** `crc5n`; W 50; wind class; wind source; lost flights and the band of P2 (more than 5.7 % lost is printed as unequal safety); lost flights at the same commanded distance; `crc5x_pool` / `e0cm5_pool`; the tolerance curve T6; flights with a drag scale outside 0.3-3.
- Whatever comes out is reported. No second run, no new scale, no repair of the rival or of E2.
- **Checks before the flights:** fed with the official S8 rows of two known flyers, the evaluator returns their published ratios (1.195, 1.192, 1.120, 1.084), the published loss at equal distance and the published T6 curve.
- **Expected (HYPOTHESIS):** `crc5x_pool` flew like `e0cm5_pool` on dev and on S7, and that flyer is already known on S8: so about 1.08 at W 20 and 1.26 at W 50, level in strong wind at W 20. The result is largely foreseeable; the run turns it into a number the paper may quote.

### 7.1 Repair of check R (user 2026-12-24, "Sửa đi", in answer to the request to repair this one check and judge the same flights again). Written AFTER the flights and after the independent ratios had been seen
The check compared the lost flags of the official export (error at the stop, the rule of the S8 judge) with those of the compact table `S8_flights.csv` (first exit from the corridor); the two rules differ on one flight of `e0cm5_pool` at W 50 (`CRC_S8.md`, L42).
**R now asks:** the export is, by sha256 (4f076b2f...), the file the S8 judge read; its stop distances equal the published table; its lost counts at the frozen scales equal those printed in `S8_judge_output.txt` (W 20 / W 50: `e2cm5` 15 / 15, `e0cm5_pool` 16 / 16, `iaer1005` 13 / 22,
`vb5` 11 / 16, `e0p_def_cm` 17 / 19). Nothing else of Section 7 changes: same flights, scales, judged quantity, limits and readings. The evaluator is run once more on the same 1200 flights.
