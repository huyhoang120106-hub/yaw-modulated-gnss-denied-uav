# S5 criteria: 3D pilot (5f) and smoke run (5g) — mechanics only

Ticket T-K0 (`S5_tickets.md`), written 2026-12-13 by the head of Engineering, **before any 3D flight**. Governing:
`CLAUDE.md`; `S5_design.md` §8, §11 and the review / T-M / T-Q notes; `PLAN_v5.md` S5–S6; RN revision 12
(`RN_criteria.md:451-467`); bugs L6, L9, L10 (`analysis/SO_LOI.md`).

**What these checks are.** 5f and 5g test that the 3D port *works*: every flight finishes, every mission phase and
every flyer mechanism (calibration, E2 law, isolation) fires at mission length, and the 3D numbers are in the range
of the 2D ones for the same flyer. **They are not results.** Nothing here compares one flyer with another: no
ratio, ranking or label between OURS (e2cm) and its ablation (e0cm) or any competitor is computed or reported in
S5. Each flyer is checked only against itself (its own config, its own logs, its own 2D twin).

On any FAIL: STOP, write hypotheses only in `S5f.md` / `S5g.md`, no fix, no re-run; the director takes it to
the user. No threshold below is changed after a 3D number is seen.

## 1. Flights, seeds, flyers

| | 5f pilot | 5g smoke |
|---|---|---|
| segments (seed = row of `data/s3_segments.csv`) | 92651 (light), 92701 (moderate), 92751 (strong): the first seed of each class in `experiments/p2/rn_pre_seeds.m` order (rule fixed now) | all 15 interim RN segments of `rn_pre_seeds.m`: 92651 92663 92675 92688 92700 92701 92713 92725 92738 92702 92751 92763 92775 92788 92800 |
| flyers (`config/p3n_flyers.m`) | e2cm, e0cm, iaer, iaert, vb, vbt, e0p, e0p_def | same 8 |
| flights | 3 × 8 = 24 | 15 × 8 = 120 |
| jobs | `nparts` 24 (one flight per job, so wall time per flight is clean) | `nparts` 40 (3 flights per job) |
| starts | when the user names the run ("chạy S5f") | only after 5f PASS, when the user names it ("chạy S5g") |

- **Why these segments.** The 15 interim segments are calibration/dev (`p3n_seg_table` asserts the split), their
  2D W 20 medians were already seen (2026-12-09), and RN revision 12 keeps them out of every RN gate. No test seed
  (93201–93800) and no test day is touched.
- **Dev block 92801–92850** (decision 2026-12-13, S5 unit and mechanics checks only): **5f and 5g use none of
  it** (a 3D flight needs a segment seed; `p3n_run.m` asserts the seed is a table row). Taken today by the unit
  tests (`git grep`, 2026-12-13): 92801–92810, 92815–92829, 92836–92850; free: 92811–92814, 92830–92835. The
  registry line `decisions.md:773` ("92808+ T-P") is out of date.
- **Flyer list.** These are the 3D configurations that exist for the RN flyers with their published settings
  (NM path, published memory, q 0.01 from `params_default.m:261`). RN's choice of each competitor family's best
  variant (our path `*60`, memory ×0.5 / ×2, q 0.05) has no 3D configuration yet; every variant added later passes
  5f's checks (its own 3 flights) before S6. e3x0 (E0-3D settings) is a unit-test configuration and does not fly.
- **No TEST ONLY setting** in any flight: `cfg.sim` empty, `mode 'flyer'`, no oracle, no diagnosis switch.

## 2. What is known about the 2D twin, and how pairing works

- 2D reference: `lh_features_rn.csv` of run 47549788985 (`ci/gh_sim.sh fetch 47549788985 <dir>`, file
  `results/env/pre/lh_features_rn.csv`: 150 rows = 15 seeds × 10 flyers, `dref` = 1 (entry), 0 of 150 rows censored
  at W 20 or W 50; read 2026-12-13). Its 150 rows equal the user's on the shared rows (`GH.md`); GH-ID's FAIL was
  the user's extra rows, not these.
- **Same seed = same wind segment only** (review note c, §11). Verified 2026-12-13 that also **t_loss differs**:
  3D draws it in `p3_draw_run.m:24,38` (8th draw call), 2D in `wpn_simulate.m:184-190,278` (6th). For 92651,
  92663, 92800 the 3D t_loss from `p3_draw_run` is 353.3, 214.3, 142.6 s; the 2D values recomputed from the 2D
  draw order (code read, not a 2D flight) are 156.9, 570.8, 460.7 s; all 15 interim seeds differ (Octave, a
  few seconds: `rand_stream` / `stream_rand` / `stream_randn` called in each file's draw order; the 2D side is a
  recomputation, not read from a 2D result file). So the final pass meets a **different section** of the same segment, with a different truth
  drag share, vibration vehicle and offset, IMU errors and noise. A per-segment 3D / 2D ratio is therefore **not**
  a paired effect; only the per-flyer median over segments is used (check P below), and per-segment ratios are
  logged only.
- Twins: 3D e2cm, e0cm, iaer, iaert, vb, vbt ↔ the 2D row of the same name (same mission path, same calibration
  method, same memory, q 0.01). **3D e0p / e0p_def have no 2D twin**: 2D e0p is E0-std + batch calibration
  (`wpn_simulate.m:3084-3111`), 3D e0p is the PX4 EKF2 v1.15.4-class filter (decision 2026-12-04 #6). Their 3D / 2D
  ratio is logged, never banded.

## 3. Checks (thresholds fixed now)

Unit: one flight = one (seed, flyer). "Entered" = the flight reached the final pass (`r.mis.mr` leg 'nm',
`entered` true). Every number below is computed from the flight files and the export with `dref 'entry'`.

### C1 Every flight completes (L9) and non-entry is handled as in 2D RN

- **C1a failed flights = 0.** Failed = an expected (seed, flyer) with no result file after the run and its
  resumes (skill `gh-sim` §4), or a file whose 1 Hz log (`env.t, d, ev(3:4,:), Pp(4:6,:), ez, Pz`) has a
  non-finite value. Reported: the count, the resume count, the job and the error line of each.
- **Non-entry, as the 2D RN criteria.** In 2D a flight that is not regained has an empty `r.mis.mr`, so
  `ci_summary` writes `entered` NaN; a regained flight that does not reach the edge has `entered` 0. Neither gets
  an export row (`ap_export.m:73-75`; the 3D export does the same, `p3n_export.m:62-64`). RN pilots: a flight that
  does not enter is a STOP (`RN_criteria.md:250-252`). The judged RN evaluator keeps only segments where every
  flyer has a finite L\* (`rn12_eval.py:66-72`), so a non-entry drops that segment from every cross-flyer gate.
  RN full run 49085875941 (`ci_flights.csv`, fetched 2026-12-13): 5250 flights, 5230 entered, 20 not regained
  (`entered` NaN), all competitors: iaer / vb / iaert at seeds 92662, 92693, 92709 (none an interim seed); 0 of
  450 e2cm / e0cm flights; 20 of 4200 competitor flights (0.48 %).
- 3D does the same: a non-entering flight is counted and listed with its class (not regained; regained, not
  entered; ended early at `e_stop` 1000 m) and the last event reached; it writes no export row; in check P it
  drops that segment **for that flyer only** (S5 compares no flyers, so there is no cross-flyer set to shrink).
- **C1b 5f:** any non-entry → STOP (the 2D pilot rule).
- **C1c 5g:** e2cm and e0cm: 0 non-entries (2D: 0 of 450). Competitors and e0p / e0p_def (90 flights): ≤ 2
  non-entries. GIẢ THUYẾT for the bound: at the 2D competitor rate 0.48 %, independent flights, P(≥ 3 of 90) =
  0.9 % (binomial; the 2D non-entries cluster on 3 segments, so independence is optimistic).
- **C1d** a non-entry whose class cannot be read from the file (no event, no flag) counts as a failed flight.

### C2 Calibration fires at mission length

Calibrating flyers: e2cm, e0cm (`cal_method 'sm'`, batch fallback), iaer, iaert, vb, vbt (`'batch'`); e0p if
T-e0p1 implements `E0P_spec.md` §14 Q-2 (judged e0p uses T-C's calibrated coefficients). e0p_def does not calibrate.
On every **entered** flight of a calibrating flyer:
- **C2a window filled:** `events.t_cal_end` finite, `t_runup < t_cal_end < t_entry`, and `env.e1cal.n ≥ n_min_cal`
  (100 fixes, `e1g_params.m:15`). 100 % of flights. (The unit tests never showed this: their missions were short.)
- **C2b fit ok:** `env.e1cal.ok = 1`. 5f: every flight. 5g: ≥ 14 of 15 per flyer; each `ok = 0` listed with the
  cause the fit returns (`e3_dragfit.m:31-32`: too few fixes, which C2a already excludes; `:69-71`: a non-physical
  coefficient).
- **C2c applied:** when `ok = 1`, the flyer's drag model at the entry equals the calibrated one (rel. ≤ 1e-12;
  needs log field `dm_entry`, §5).
- e0p_def: `env.e1cal` empty on every flight.

### C3 E2 updates em in flight (e2cm); e0cm stays nominal

On every entered flight (100 %), from the log at the final entry (fields of §5):
- **C3a e2cm:** `env.e2law` finite with `sig > 0, T > 0, q ≥ 0`; law updates applied ≥ 1; `em.sig_h, tau_h, q_wbar`
  at the entry equal `max(law.sig, sig_floor), law.T, max(law.q, e2_qfloor)` (`e3g_post.m:135-137`; rel. ≤ 1e-12);
  and at least one of the three differs from its nominal `em0` value by more than 1e-6 relative (the law reached
  the filter; lesson 2026-12-04, a setting that silently did not reach it).
- **C3b e0cm:** `env.e2law` finite (identified and used by the calibration); `em.sig_h, tau_h, q_wbar` at the
  entry equal `em0` (rel. ≤ 1e-12): `e2_apply` false really leaves the filter nominal.
- **C3c competitors, e0p:** `env.e2law` empty.

### C4 Truth isolation

- **C4a static (0 hits):** on the run's commit, in MATLAB R2022b and in Octave, `tests/test_e3x_isolation.m` and
  `tests/test_p3n_log.m` §5 pass, with the grep list extended to every estimator file S5 added outside the
  covered prefixes: `estimator/e3_dragfit*.m`, `estimator/e3_air_velocity.m` (and `e3_wind_law_v.m` if built).
  Today those files are outside both lists (checked 2026-12-13; they hold no truth name now).
- **C4b the estimator never receives full n3 (0 violations):** a test asserts (i) the only `n3` reads that reach
  a flyer are `fc.n3e = n3.e3x` and `fc.n3p = n3.e3p` (`p3n_setup.m:154-155`); (ii) no file under `estimator/`
  (code outside comments; today 3 files match, in comments only) names `n3.` other than `n3e` / `n3p` inputs, nor `truth_drag`, nor `p3n_params`; (iii) the fieldnames of `fc`
  handed to `p3n_flyer_make` are a fixed whitelist (kind, path, em, post, akf_mem, n3p_over, name, n3e, n3p, u_drag,
  u_gust, wbar_nom, sigma_nom, t_straight); (iv) `n3.e3x`, `n3.e3p` hold no field named `truth*`, `vib*`, `mis`,
  `seg*`, `D`.
- **C4c per flight:** `r.params.mode = 'flyer'` and the recorded `cfg.sim` is empty (§5) on 100 % of flights.

### C5 Sanity (as B3b check S, `B3b_criteria.md:40`)

- every log finite (C1a); horizontal error at the first loss (`env.e(2, 1)`) median ≤ 3 m over all flights;
- events strictly increasing on every entered flight: `t_loss < t_det < t_regain < t_f8 < t_runup < t_entry`
  **Amended 2026-12-14 (L24, user "Làm đi" to the S6 report's item 2; a change made after seeing S6, approved by the user):**
  `t_loss <= t_det` — a loss that falls on a GNSS epoch is detected at that epoch (S6: seeds 92743, 92769). Every other pair stays strict.
  (`t_back` between `t_regain` and `t_f8` when there is no fallback), `n_loops = 4`;
- every export row: L20 > 0 and L50 > 0; **0 censored rows** at W 20 and W 50 (`cen20 = cen50 = 0`; the 2D twin
  has 0 of 150; a pass that holds ±10 m for the whole 600 s pass, 3000 m, is ten times the largest 2D L20 of 289 m
  and would mean a log or isolation fault).
- logged: the error at the entry, `frac_sat`, `frac_clamp`, max tilt.

### P 2D → 3D port band (5g; 5f logs it only)

- Per 3D flyer f with a 2D twin (§2) and W: m_f,W = median over the segments where **both** entered of
  L\*\_3D / L\*\_2D (columns `L20`, `L50`, `dref` entry on both sides).
- **Gate at W 20: 1/3 ≤ m_f,20 ≤ 3 for each of e2cm, e0cm, iaer, iaert, vb, vbt.** W 50: the same band computed
  and logged (RN revision 12: W 20 judged, W 50 logged); a W 50 value outside is written in the report, not a FAIL.
- At least 13 of 15 segments must be paired for a flyer; fewer → P is not evaluable for it → FAIL.
- Why this band flags a broken port and not a result: a working port may legitimately be shorter in 3D (attitude
  dynamics, thrust coupling, vertical wind): B3b measured E0-3D / bound against the 2D E0 / bound at 0.58–0.95 per
  class and W (`B3b.md` table, 0.34/0.59, 0.49/0.65, 0.28/0.34, 0.42/0.44). A factor 3 either side leaves room for
  that. A port defect (sign, axis, units, calibration not applied, a truth leak) typically moves L\* by far more
  (L\* near 0 or censored). GIẢ THUYẾT on the false-flag rate: with an assumed per-segment log-ratio s.d. of 0.6 and
  15 segments, the s.d. of the log-median is about 1.25 × 0.6 / √15 = 0.19; the band edge sits ≥ 0.59 from a
  0.6× legitimate shift, about 3 s.d. The s.d. 0.6 is a guess, not measured.
- Logged only: e0p / e0p_def's 3D / 2D-e0p ratio; every per-segment ratio; no ratio between two 3D flyers.

### W Wall time per flight on GitHub MATLAB (to size S6–S8)

- Reported per flyer: median, p95, max of `r.wall`; per job; total flight hours. Sizing written as GIẢ THUYẾT:
  hours = flights × median wall / (40 jobs) for the S7 / S8 sizes PLAN_v5 gives (S6 decides them, not S5).
- **Guard: every flight `r.wall` ≤ 3600 s.** Reason (sizing, not speed): 5g puts 3 flights in a job and a job
  attempt stops at 300 min (`sim.yml:112`); 3 × 3600 s = 180 min leaves margin. A slower flight is a hang or a
  runaway loop until shown otherwise. Reference only: 2D RN on GitHub median 93.6 s per flight, max 186.5 s (run
  49085875941); B3b E0-3D 470–490 s per flight (`B3b.md:3-5`; platform chưa kiểm).

### N Own bound and NEES (RN rev. 12 needs; LOGGED ONLY in 5f and 5g, never a gate in S5)

- Per flyer, alone: own-bound danger at W 20 and W 50 = mean of `dg20_6` / `dg50_6` (scale c = 1, index `I_C1` of [Note 2026-12-14: `_6` is c = 1 on the old grid 0.5:0.1:4 used by every run up to the S6 re-run 7e77d74; from commit 53ee4d7 the grid is 0.1:0.1:4 and c = 1 is column `_10`; evaluators find it by value.]
  `lh_eval.py:27`, the definition of `rn12_eval.py:39-42`) over its entered segments; `nees60`, `nees3_60` medians.
- e2cm's W 20 danger is written next to the RN revision 12 reference (≤ 10 %) as a number, with no PASS / FAIL.
  15 interim segments are too few and outside every RN gate; the RN gate is read only at S7 / S8.

### V Vertical: horizontal law only (user, 2026-12-13, `decisions.md` "User answers: vertical wind, PX4 drag, ...")

`S5_Q1_vertical.md`: the vertical law is not identifiable (gust D g ≤ 0.107 in 18 of 18 runs); `S5_Q1_thrust.md`:
a thrust model does not help the horizontal error (verdict NONE). The user's answer: no thrust model; E2 identifies
the horizontal law only; the vertical wind stays in the truth; one common MIL ratio for every flyer, the ratio swept
as a sensitivity range (S7, not S5; 5f / 5g fly the nominal ratio `p3.wind.sigma_w / p3.wind.sigma_u`).
**Open (to the director):** "common MIL ratio" can mean (A) the filter's vertical gust stays at its build value
`em.sig_v = em.sig_h(build) × ratio` (the code today: `e3_model.m:15`; `e3g_post.m:135-137` writes sig_h, tau_h,
q_wbar only), or (B) it follows the learned horizontal one, `em.sig_v = em.sig_h × ratio` after each law update.
The checks hold either way:
- **(A):** for e2cm and e0cm, `em.sig_v, tau_v` at the entry equal `em0` (rel. ≤ 1e-12).
- **(B):** the rule is written in the code by its ticket and committed before 5f; on every e2cm flight `em.sig_v`
  at the entry equals `em.sig_h × p3.wind.sigma_w / p3.wind.sigma_u` and `em.tau_v` the rule's value (rel.
  ≤ 1e-12); e0cm as (A) (its sig_h stays nominal, so both readings give the same value).
- **Both:** C3 unchanged (horizontal); `law_v_sig, law_v_T, law_v_q` NaN on every export row (no vertical law);
  state 39 inert (`em.q_wz = 0`, `P(39, 39) = 0` at the entry); the competitors and e0p keep their own vertical
  models untouched; **every entered flight: `alt_err` ≤ 12.5 m** (the whole barometer bias range, ±150 Pa /
  (1.225 kg/m³ × 9.81 m/s²) = 12.48 m, `p3_params.m:117-119`; an error beyond it means the vertical channel, not the
  bias, is wrong).

### D Determinism (5g, only if it runs on the same commit as 5f)

The 24 5g flights on the 5f seeds equal 5f's (`isequal` on `env`). Different commit → not evaluated, stated.

## 4. Verdicts

- **5f PASS** = C1a, C1b, C2, C3, C4, C5, V, W guard all hold. P and N logged.
- **5g PASS** = C1a, C1c, C1d, C2, C3, C4, C5, P (W 20), V, W guard, D (if evaluated) all hold. N logged.
- **S5 mechanics PASS** = 5f PASS and 5g PASS; then S6. Reports: `analysis/staged/env/S5f.md`, `S5g.md`
  (skill `gh-sim-report`), every number with its file and column, each claim tagged.

## 5. Missing before 5f can run (none of it is a flight)

1. **T-e0p1:** the filter, kind `e3p` and configurations e0p / e0p_def are committed (d8f92da, with `experiments/p2`
   on the run path of `p3n_run.m`: `e1g_params`, `akf_params`, `akf_memory` live there; no file name in p2 collides
   with another path directory, checked 2026-12-13); part (A), e0p's in-flight drag calibration as `E0P_spec.md`
   §14 Q-2, has its tests only (13c44cd, failing until the code lands; work in progress in the tree). Needed: (A)
   committed, tests green on `tests.yml`, review PASS; the user's PX4-drag answer (2026-12-13) keeps both e0p and
   e0p_def flying, as listed. C2 counts e0p as calibrating once (A) is in; e0p_def stays non-calibrating.
2. **`config/p3n_flyers.m` header** still says "TODO(T-e0p1): configurations of the e3p kind" (line 9) and the e0p
   comment (lines 40-42) says the in-flight fit is not used: to correct with (A).
3. **Log fields** (T-L follow-up, tests first): at the final entry `em_entry` (sig_h, tau_h, q_wbar, sig_v, tau_v,
   q_wz, P(39,39)), `em0` (the same at the flyer's build), number of law updates applied, `dm_entry` (the drag
   model used); per flight `r.out` (ended at `e_stop`), `r.cfg_sim` (the setup overrides, empty in a judged
   flight), `r.commit` (`GITHUB_SHA` when set).
4. **Isolation tests extended** (C4a list; C4b whitelist test).
5. **Run path on GitHub** (Vận hành with Kỹ thuật): `sim.yml` has modes `stage` and `cells` only, and `cells`
   flies 2D. Needed: a mode `p3n` that runs `p3n_run(PART, n, tag, seeds, struct('flyers', {...}, 'outdir',
   fullfile('results', 'env')))` (outdir `results/env` so the part artifacts and `resume_run` work unchanged),
   with `p3n_run` splitting over (seed, flyer) pairs (it splits over seeds today, `p3n_run.m:36`), and a `post`
   for that mode. `ci_summary` reads 3D files but labels the flyer '?' (its name pattern wants `_cl<flyer>_`).
6. **Evaluators, committed with planted tests before 5f:** `experiments/p3d/s5_check.m` (summary job, MATLAB:
   per expected (seed, flyer) one row of `results/env/<tag>_flights.csv` with every field C1–C5, V, W, D read, and
   `results/env/<tag>_features.csv` = `p3n_export(..., 'entry', ...)`) and `experiments/ml/s5_eval.py` (every
   threshold above as a `CHECK` constant; prints each check PASS / FAIL; P and N need the 2D table as third
   argument). Planted-file tests: each check fails on a planted violation (lesson 2026-11-30).
7. **User:** names the run (skill `gh-sim` §1.0; bug L4). The vertical answer is recorded (2026-12-13); the
   director states reading (A) or (B) of check V before 5f (under (B), its code and test land first).
8. Open, not blocking 5f: L6 (300 vs 600 s text; 3D flies 600 s, `p3n_params.m:52`); L10 (2D post block stops at
   the true loss step, 3D at its own detection; ≤ 1 GNSS period).

## 6. Run requests (for the director; `ci/sim_request.json` is NOT written by this ticket)

Each needs the user's go-ahead **by name** in their current message, and items 1–7 of §5 done. Mode `p3n` does not
exist yet (§5 item 5); the field names follow the existing `cells` request.

5f:
```json
{
  "purpose": "Stage S5 pilot 5f (analysis/staged/env/S5_criteria.md; s5_check + s5_eval.py): 3D mechanics only, 3 interim RN segments x 8 flyers = 24 flights, one per job. Not a result; no flyer compared with another. User go-ahead by name required.",
  "mode": "p3n",
  "tag": "s5f",
  "flyers": ["e2cm", "e0cm", "iaer", "iaert", "vb", "vbt", "e0p", "e0p_def"],
  "seeds": [92651, 92701, 92751],
  "split": "pair",
  "post": "s5_check('s5f')",
  "engine": "matlab",
  "nparts": 24,
  "max_parallel": 40
}
```

5g (after 5f PASS):
```json
{
  "purpose": "Stage S5 smoke 5g (analysis/staged/env/S5_criteria.md; s5_check + s5_eval.py): 3D mechanics and the 2D->3D port band, 15 interim RN segments x 8 flyers = 120 flights. Not a result. User go-ahead by name required.",
  "mode": "p3n",
  "tag": "s5g",
  "flyers": ["e2cm", "e0cm", "iaer", "iaert", "vb", "vbt", "e0p", "e0p_def"],
  "seeds": "rn_pre",
  "split": "pair",
  "post": "s5_check('s5g')",
  "engine": "matlab",
  "nparts": 40,
  "max_parallel": 40
}
```

After the run: `ci/gh_sim.sh fetch <run> <dir>`, then
`python3 experiments/ml/s5_eval.py <dir>/results/env/<tag>_flights.csv <dir>/results/env/<tag>_features.csv
<2D dir>/results/env/pre/lh_features_rn.csv` (2D dir from `ci/gh_sim.sh fetch 47549788985 <2D dir>`).
