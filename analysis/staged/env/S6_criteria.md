# S6 criteria: 3D pilot on dev segments — mechanics, run time, and the sizes of S7 / S8

DRAFT 2026-12-14 by Research, **before any S6 flight**; not yet committed, not yet approved (open questions Q1–Q5 at the end
go to the user via the director). Governing: `CLAUDE.md`; `PLAN_v5.md` S6 and Section 10; revision 2026-12-13;
`S5_criteria.md` (evaluator `experiments/ml/s5_eval.py`, `checks/s5_check.m`), `S5_5g.md` (re-run section), `WQC.md`.
`decisions.md` 2026-12-13 ("compare the competitors as published", "Competitor settings after reading the full texts")
and 2026-12-14 (WQC).

**What S6 is.** The S5 checks, repeated on the **full flyer list** and on **60 fresh dev segments**, plus a run-time
measurement that fixes the sizes of S7 and S8. **Not a result:** no flyer is compared with another; the only numbers
that leave S6 are mechanics, wall times and sizes. On any FAIL: STOP, hypotheses only, no fix, no re-run; the director
takes it to the user. No threshold below is changed after a 3D number is seen.

## 1. Flyers (S7 / S8 list, fixed now)

| flyer | in `config/p3n_flyers.m` today | note |
|---|---|---|
| e2cm, e0cm | yes | ours; ablation without the E2 mechanism |
| iaer, iaert | yes | IAE-R, N = 20 epochs / 20 s (`akf_params.m:7,11`, Mohamed diss. 1999 Sec. 5.2.3) |
| **iaer100, iaert100** | **NO: code work (W1)** | IAE-R with the window N = 100 epochs / 100 s (Mohamed & Schwarz, J. Geodesy 73, p. 200: `decisions.md` 2026-12-13) |
| vb, vbt | yes | VB-AKF, single published setting (rho = 1 - e^-4, 2 iterations) |
| e0p, e0p_def | yes | PX4 EKF2-class, drag fusion on / shipped default |

- **10 real flyers.** Oracles (C0, `C0_criteria.md`) are not S6 flyers; they fly on the same segments in stage C0.
- **W1 (code, tests first; nv-lap-trinh).** N = 100 needs no new estimator code: `akf_memory(akf_params(), 5)` gives
  `iae_N = 100`, `iae_T = 100` (`experiments/p2/akf_memory.m:9-10`; `vb_rho` is also scaled but IAE does not use it).
  Needed: names `iaer100`, `iaert100` in `p3n_flyers.m` (`kind 'akf3'`, `fc.akf_mem = 5`, rest as iaer / iaert);
  `p3n_flyer_make.m:41-42` passes the name to `akf3_settings`, which errors on unknown names
  (`akf3_settings.m:12`), so the settings must be built from the base name (iaer / iaert); the `fc` whitelist
  (`tests/test_p3n_c4b.m:12`) is unchanged (`akf_mem` is already in it); `FLYERS`, `CALIBRATING`, `NO_LAW` in
  `s5_eval.py:22-25` and the log of the settings at build. Check A (Section 3) tests it.
- **"Stronger" of two published settings, chosen on CALIBRATION data only (S7), fixed at the S7 freeze, never on test
  data.** Pairs: IAE (the four iaer, iaert, iaer100, iaert100; per reading the two windows), PX4 (e0p, e0p_def); VB keeps its
  readings vb / vbt. Two scores, one winner per score (generous to the competitor, never weakened by a broken setting):
  - for the C1 comparison (own-bound stop): mean over calibration segments of `ds20_6 * (1 - dg20_6)` at W 20, the [Note 2026-12-14: `_6` is c = 1 on the old grid 0.5:0.1:4 used by every run up to the S6 re-run 7e77d74; from commit 53ee4d7 the grid is 0.1:0.1:4 and c = 1 is column `_10`; evaluators find it by value.]
    definition of `rn12_eval.own` (`rn12_eval.py:39-42`);
  - for the C3 / C0 comparison (L\*): median `L20` over calibration segments.
  Ties (equal to 3 digits) go to the shorter window / the e0p. Both winners and their scores are written into the S7
  freeze note. On S6 dev data the same rule is applied **for logging only**.

## 2. Segments and seeds (fixed now)

- **Block and purpose.** The **60 rows of `data/s3_segments.csv`** below (dev block 92651-92800, calibration/dev days).
  Purpose: S6 mechanics and run time, and the dev flights of stage C0. Taken from the 128 segments that are QC-accepted
  (`data/s3_qc.csv`, qc_ok = 1) and not in `rn_pre_seeds.m`; the other 68 stay unflown as a reserve.
- **Rule (fixed now, computed from the table on 2026-12-14).** Per class, accepted non-interim segments sorted by seed, positions
  `round(linspace(1, n, 20))`; a segment whose day is already taken inside the class is replaced by the next seed
  (wrapping) on a new day. Result (51 distinct days; sources asit 25, motus 11, wfip2 24):
  - light: 92652 92654 92656 92659 92661 92664 92666 92668 92671 92673 92676 92678 92681 92683 92685 92687 92690 92693 92695 92698
  - moderate: 92703 92705 92708 92710 92712 92716 92718 92720 92724 92726 92728 92730 92733 92736 92737 92742 92743 92745 92748 92704
  - strong: 92752 92755 92757 92760 92762 92766 92767 92769 92771 92777 92781 92783 92784 92785 92790 92791 92794 92796 92798 92799
- **Not overlapping:** no seed of `rn_pre_seeds.m` (S5 5f / 5g, the only 3D flights so far), none of 92801-92850
  (S5 unit tests, `decisions.md` 2026-12-13), no test seed (93201-93800), no calibration seed. These seeds were flown in 2D
  RN (run 49085875941, uncleaned wind); the 3D draws differ (S5_criteria.md Section 2), so this is dev, not a repeat.
- **Flights: 60 x 10 = 600**; `nparts` 40 (15 per job), `split 'pair'`, tag `s6`, request written by the director only
  when the user names the run.

## 3. Mechanics checks (thresholds fixed now)

Evaluator: `s5_eval.py` extended with tag `s6` (EXPECTED_SEEDS 60, FLYERS 10); every check below is the S5 check of the
same number, `CHECK:` constants unchanged unless a line says so.

- **C1 completion.** C1a failed flights = 0. C1c: e2cm, e0cm non-entries = 0 of 120; the other 8 flyers: <= 6 of 480
  (GIẢ THUYẾT: Poisson with the 2D competitor rate 0.48 %, mean 2.3, P(>= 7) = 0.9 %; the 2D non-entries cluster on three
  segments, so independence is optimistic). C1d: a non-entry of unknown class = a failed flight.
  **Envelope rule (because of 5g, L20):** if the failures all sit on one seed and >= 4 flyers fail there, the verdict
  is STOP with the seed and its `sigma_u`, `frac_sat` listed; exclusion of such seeds is a user decision (Q4), not applied here.
- **C2** calibration at mission length: 100 % windows filled; `cal.ok` >= 56 of 60 per calibrating flyer (S5: 14 of 15,
  the same 93 %); drag at the entry = the calibrated one; e0p_def no calibration. iaer100 / iaert100 calibrate as iaer / iaert (batch).
- **C3** E2 law: e2cm law moved and applied 100 %; e0cm filter nominal; competitors no law.
- **C4** isolation: C4a, C4b on the run commit green (`--tests-green`), the whitelist as it stands; C4c `mode 'flyer'`, `cfg.sim` empty, 100 %.
- **C5** sanity: finite logs; error at the first loss median <= 3 m; events ordered; 0 censored rows at W 20 and W 50 (a cut
  pass, `pass_cut`, that leaves a flyer inside its corridor is a censored row: a FAIL, as in S5); L20, L50 > 0.
- **V** vertical: as S5 (law inert, `alt_err` <= 12.5 m).
- **A** the new flyers: the settings logged at build: iaer100 `N_am = N_b = N_g = 100`; iaert100 `N_am = round(100 / dt)`,
  `N_b`, `N_g` from 100 s (`akf3_settings.m:16-22`); every other field equal to iaer / iaert's; iaer, iaert, vb, vbt unchanged
  from S5 (isequal on the settings).
- **P** (2D port band) is **not evaluated** in S6: RN 2D flew the uncleaned wind and iaer100 / iaert100 have no 2D twin.
  The six twinned medians are logged. **D** (determinism): not required.
- **Verdict:** S6 mechanics PASS = C1a, C1c, C1d, C2, C3, C4, C5, V, A and the W guard (below) all hold.

## 4. Run-time measurement and sizing

**Measured (from the S6 files, `r.wall`, and from the workflow, `gh api .../actions/runs/<id>/jobs`):**
per flyer and per class: mean, median, p95, max of `r.wall`; wall vs `t_loss`; per job: job time and the sum of its flight walls,
so the **job overhead fraction** ovh = job time / sum(walls) - 1 (setup, install, upload; floored at 0); the share of flights that
needed a resume. **Guard (CHECK): every flight `r.wall` <= 3600 s** (as S5).
Reference (S5 5g re-run, `S5_5g.md`): median 87-150 s per flyer, max 217 s, 4.12 flight-hours for 120 flights = 123.6 s mean per
flight; GIẢ THUYẾT 0.82 h per 1000 flights on 40 jobs (= 118 s per flight). Run-time of the oracles: **chưa có số** (they do not exist in 3D); taken equal to e2cm's
mean until C0 dev (`C0_criteria.md`) measures them (GIẢ THUYẾT).

**Sizing rule (fixed now; the same for S7 and S8):**
- S7: 600 calibration segments (seeds 94001-94600) x 10 real flyers = **6000 flights**.
  S8: 600 test segments (seeds 93201-93800) x (10 real + 2 oracles) = **7200 flights**.
- Projected wall-clock H = sum over flyers of (n_segments x mean wall_f) / (J x 3600) x (1 + ovh) x SAFETY, with J = 40 jobs
  (`CHECK`, GitHub Pro, user 2026-12-09), SAFETY = 1.25 (`CHECK`, GIẢ THUYẾT for resumes and slow jobs).
  With 5g's 123.6 s and ovh = 0, before S6: S7 5.15 h x 1.25 = **6.4 h**, S8 6.18 h x 1.25 = **7.7 h** (GIẢ THUYẾT; to be replaced by S6's numbers).
- **Budget (CHECK, proposed, Q1): BUDGET_H = 12 h wall-clock per run.** Cost in money: none (public repo; `sim.yml` header).
- **Per-job bound.** nparts = the smallest multiple of 40 with flights per job x p95 wall <= 240 min (a job attempt stops at 300 min,
  `sim.yml:130`; 5g used 3 flights per job). At 40 jobs, S7 would put 150 flights x 123.6 s = 309 min in a job: **too long**, so
  nparts >= 80 with max_parallel 40. Whether the workflow accepts nparts of 80-160 (GitHub's matrix cap is 256: chưa kiểm in `sim.yml`) is a check for Vận hành.
- **Decision.** If H <= BUDGET_H for both S7 and S8: sizes as PLAN_v5 (600 / 600 segments, all flyers). If not: STOP; the user chooses
  (PLAN_v5 Section 10). Options written now: (a) more budget; (b) S7 on 400 segments (maps from fewer; recommended only if the S4 map's
  need is known: **chưa có số**); (c) split into runs of <= BUDGET_H, resumed; never (d) dropping a published competitor setting.
  S6 writes H, nparts and the option list in `S6.md`, then the director asks.

## 5. What S7 needs (data work, listed now; nothing is built by S6)

The wind for S7 / S8 does **not exist yet**: `data/s3_wind.mat` has the 150 dev segments only, `p3n_run.m:46-60` reads that file and
`data/s3_segments.csv`, and asserts the seed is a table row. Work (Research with Vận hành / Kỹ thuật; all before S7 criteria are frozen):
1. **Inventory** (nv-phan-tich, script, no flight): from `data/{motus,wfip2,asit}_days.csv` count the non-overlapping 1600 s segments
   per source x class available on calibration/dev days (S7) and on test days (S8), and which raw 20 Hz files are on hand. Known
   today: days (calibration/dev / test) ASIT 60 / 59, WFIP2 159 / 157, MoTUS 53 / 6; WFIP2 raw files were fetched for some
   calibration days only (`README_wind.md`, R9: 16 days): **segments available: chưa có số**.
2. **Raw data fetch.** WFIP2 raw needs the user's Wind Data Hub login (cloud env variables, `README_wind.md`); ASIT is a 5.8 GB Zenodo tar.
   Test days are fetched only with `--test` and only for S8 (`wd_segments.py`).
3. **Build** with `experiments/wd/wd_segments.py` (random non-overlapping starts, `SEG_SEED`), class by P1 rule R1, then **`wind_qc.py` /
   `s3_qc_apply.py` on every segment before any flight** (WQC rule, the same code; a rejected segment is replaced by the next
   passing one of its class on a day not taken; QC uses the wind only, never a flight outcome).
4. **Tables and files:** `s7_segments.csv` (seeds 94001-94600) and `s8_segments.csv` (93201-93800) in the layout of `s3_segments.csv`,
   QC flags, wind `.mat` (600 x 3 x 32000 int16 = 115 MB per set: above GitHub's 100 MB file limit, so split by source or kept on a data branch:
   Vận hành decides); `p3n_seg_table` / `p3n_run` pointed to them; `p3n_seg_table`'s split assertion (calibration/dev vs test) kept.
5. **Target design (proposal, Q3):** 200 per class, >= 40 distinct days per set, each source in each class it has. If a class cannot reach 200,
   the user decides before S7 (it changes the claims).
6. **Freeze** (S7): every flyer and map tagged; the "stronger" choices of Section 1; the S8 criteria committed before any test seed flies.

## 6. Open questions for the user (via the director)

- **Q1** the wall-clock budget per run (proposed 12 h; projection 6.4 h and 7.7 h).
- **Q2** the iaert100 reading: flown by default for parity with iaert (2 extra flyers = 1200 flights at S7, about 1 h); drop if the user says published
  sources are epoch-based only.
- **Q3** class balance and minimum days for S7 / S8 (Section 5 item 5).
- **Q4** a flyability rule (5g found a segment the platform cannot fly, tilt limit 0.6 rad, `S5_5g.md`): apply none, or exclude by a wind-only rule
  (e.g. `sigma_u` above a cap), fixed before S7 and identical for every flyer and split. QC already removes faulty wind.
- **Q5** two scores for "stronger" (Section 1) or one.

## 7. Answers (2026-12-14)

- User: **Q2** yes, iaert100 flies too. **Q4** exclude by a wind-only rule fixed before S7, identical for every
  flyer and split (rule to be written with the S7 data build, before any S7 flight). **Q-C1** (C0_criteria) the
  init oracle knows everything at the loss, position and velocity included.
- Director (no money involved, GitHub minutes free for this public repo): **Q1** 12 h per run; **Q5** two scores.
- Open until the S7 data inventory with wind values: **Q3** (class balance, days). Raw 20 Hz wind is not on disk for
  any source (`S7_inventory.md`), so S7 / S8 segments need the raw fetch first.

## 8. Amendment before the run (2026-12-14, no S6 flight yet)

Rule H (`S7_data_criteria.md` section 2, fixed from physics) is applied to S6 as well, so S6 flies only segments S7 / S8
could hold: 92765 (WFIP2, mean 14.71 m/s) and 92774 (ASIT, 15.04 m/s) fail H1 and are replaced by the Section 2 rule
(next strong seed, QC- and H-passing, new day): 92765 -> 92766 (ASIT 2019-11-28), 92774 -> 92777 (WFIP2 2016-08-07).
The criteria are final from this commit; the user named the run ("Chạy s6", 2026-12-14).

## 9. Amendments after the S6 run (2026-12-14, user "Làm đi" to the three items of `S6.md`)

- **L23 (code, not a threshold):** the re-entry window is cut at the last wind draw, as L18 does for the final pass
  (`p3n_mission.m`); a flyer not back in the zone by then is a non-entry `regained_not_entered`, logged with
  `reenter_cut` (s). C1a / C1c thresholds unchanged: such flights now count as non-entries, not crashes.
- **L24 (criterion, changed after seeing S6, approved by the user):** C5b reads `t_loss <= t_det`; every other event pair
  stays strict (`S5_criteria.md` C5, `s5_eval.py`).
- **L25:** the PX4 port is diagnosed before any re-run; the re-run of S6 still needs the user to name it.
- **L25 (competitor setting, before the re-run, user-approved):** PX4 EKF2_ABL_LIM 0.4 -> 0.8 (`config/p3n_params.m`),
  for e0p and e0p_def; thresholds unchanged.
