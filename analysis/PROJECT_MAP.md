# PROJECT MAP: read this first (rewritten 2026-12-02 after the code audit)

One page. Read it before anything else, then only what the task needs.
- **Governing plan:** `analysis/PLAN_v5.md`.
- **Rules:** `CLAUDE.md`.
- **Closed decisions:** `analysis/decisions.md` (long; search it).
- **Every stage in one line:** `analysis/staged/env/STAGES.md`.
- **Earlier versions of this map:** git history (`git log -p analysis/PROJECT_MAP.md`).
- **Research kit:**
  - lessons: `analysis/LESSONS.jsonl`;
  - number checks: `.claude/skills/rk-verify`.

## 0. Latest (2026-12-14, afternoon)
- **S6 re-run PASS** (run 49227633116; `staged/env/S6.md`). S5/S6 mechanics done. L23-L26 closed.
- Main claim changed (user): **equal safety -> E2 flies farther**; S7 calibrates one scale c per flyer (lost <= 20/600),
  per-flight safety map = secondary (`staged/env/S78_criteria_draft.md`, evaluator `experiments/ml/s78_eval.py`).
- **Warning (dev, descriptive):** with ABL_LIM 0.8 the PX4 port without drag fusion (e0p_def) ties E2 on L20 (ratio 1.04,
  31/60) and at a single 5 % scale reaches 78.9 m vs E2 55.7 m. Under investigation before S7.
- Open: E2 bound diagnosis (lag of the own wind estimate; user: predict ahead to compensate); S7 loader ready (set s7).

## 0. Latest (2026-12-14)

- 3D port S5: pilots **5f PASS** (run 49187872679) and **5g PASS** on QC-cleaned wind (run 49193111314,
  `analysis/staged/env/S5_5g.md`). Fixed on the way: L18 (draw overrun), L19 (PX4 GNSS restart).
- Wind QC (`analysis/staged/env/WQC.md`): 7 of 150 segments rejected (6 WFIP2 stuck, 92772 by the user);
  `data/s3_qc.csv`; `p3n_run` refuses rejected seeds. RN 2D used uncleaned wind (re-run = user decision).
- Next: S6 (flyer list, IAE N = 20 / 100, run sizing: GIẢ THUYẾT 0.82 h per 1000 3D flights on 40 jobs), C0 criteria.

## 1. The research

- **Problem (advisor and user).** A quadrotor (SK8, Pixhawk 4 sensors, no camera, no airspeed sensor) loses GNSS without warning in random wind, on an empty straight course.
  - The question: how long each algorithm lasts, and ours as long as possible.
  - **Criteria: farther and safer.**
  - **Direction (user, 2026-12-13): path 1** — the physical limit (C0) + the safe stop / turn-back decision at
    ±10 m (C1); PLAN_v5 revision 2026-12-13, RN revision 12 (gates at W 20). Tried and not taken this session:
    magnetic map (MG0 WEAK), hop navigation (HOP0 WEAK, dropped as unrealistic), ground ranging (published).
  - ~~Direction: long range, corridors W = 100 / 200 m~~ **dropped by the user 2026-12-09** (an error of 50-100 m is
    not usable). New direction open (`decisions.md` 2026-12-09).
- **Why it is hard.** After the loss, the future wind cannot be predicted. Knowing it would multiply L\* by ≥ 4–5 (OB). That is the physical limit.
- **Ours (E2 family).**
  1. The EKF identifies today's wind law (σ, T, q) in flight from the observed wind.
  2. It calibrates its drag on a figure-eight with heading changes. The whole-series fit holds the wind by that law (YC).
  3. It flies on with both after the loss.
  - Candidate additions, being judged:
    - the claimed drag uncertainty as a RANGE parameter (KS, 1–2 %);
    - the accelerometer bias re-initialised from the calibration (BR).
- **Competitors**, as published, on the same base filter (E0-std), sensors and winds: E0 (PX4-style), IAE-R / IAE-R(s) (Mohamed & Schwarz), VB / VB(s) (Särkkä & Nummenmaa). Our parts are not given to them; their share is shown by ablation on our side (decision 2026-12-01).
- **Official numbers** come only from 3D 6-DoF, calibration seeds (S7), then the one test run (S8). Everything below is 2D dev data.

## 2. Where we are (2026-12-04)

1. **Code audit done** (`staged/env/AUDIT_2026-12-02.md`):
   - 35 findings fixed in the estimator, simulator, export, evaluators and parameters;
   - tests: 43 / 45 pass in Octave (2 explained), plus the Python evaluator tests.
   - **Results before the audit came from code with defects.** They are re-flown with the fixed code before they are used.
2. **Root cause of the gross over-confidence found** (`staged/env/KS_debug.md`, `RN_criteria.md`): the base filter's
   drag-measurement noise was an unsourced 0.05 m/s²; set to PX4's EKF2_DRAG_NOISE (sd 1.58), the user's choice "sửa nền
   cho tất cả". RN pilot (Octave, e2k1, 4 worst strong segments): bias NEES 67–3056 → 4–30, L\*200 longer on 3 of 4.
3. **Ours carries no set value** (user, 2026-12-02; RN revision 2): candidates e2c (own claim) and e2bc (+ BR); the
   set claims 1 / 8 % are references only. Blocker found: the whole-series calibration is often wrong in strong
   wind (14 % of flights off > 30 %) and its claim does not track the error → **stage CF** (`CF_criteria.md`):
   multi-start / least-squares claim / profile likelihood, chosen on the flights' own calibration data.
3b. **CF → B2 → KM → RQ (Octave diagnosis, 2026-12-02):** one wind per calibration window fixes the calibration's
   large errors (CF V6/V7); B2 (strapdown) changes little (`B2_criteria.md`); KM (drag-scale uncertainty as
   accelerometer noise) makes e2c honest (NEES60 1.0–1.5) but in strong wind it flies about half as far straight as
   the set 1 % (`KM_criteria.md`); RQ (turn back, `RQ_criteria.md`) is **mixed**: on 92754 the honest claim returns
   farther (264 vs 198 m at W 200), on 92757 the set 1 % does (543 vs 287 m). RQ2 (8 segments, along / across):
   **mixed**, the wind direction does not explain it; the two tie (within ~20 %) on 6 of 8, the set 1 % wins big on
   92757 and 92777 where the honest one is also short straight. Open: H-straight, H-corr, H-chance.
   DX / DX2 (`DX_criteria.md`, 2026-12-03): the split of the losing segments' error into wind vs air velocity is
   **invalid** (the parts miss the position error by 22–58 %; per-step integrals did not fix it). Rev. 2 adds the
   position moved by the updates: closure met (≤ 1.4e-4), labels **mixed** — 92777 is the honest flyer's wind error
   alone; on 92757 the set 1 % cancels its (larger) wind error more. H-corr checked on the logs: not supported (the
   drag–wind correlation is small in both, ≤ 0.23). No single defect found; H-chance open.
   PV (`PV_criteria.md`, 2026-12-03): the honest flyer against e0p / iaer / vbt on the 8 segments: W 200 farther on
   8/8 (median ×1.78), W 100 on 7/8 (×3.07), NEES60 ≤ 2.1 on 6/8 → **PV-lead**. Thin on 92769 / 92777 (×1.05, ×1.06,
   where it is over-confident). The win mixes method and mission (ours has the loop). STOPPED, awaiting the user:
   RN rev. 3 with rows separating method from mission.
   RN revision 3 (`RN_criteria.md`, 2026-12-03): e2cm (honest KM claim, 60 m) as a proper flyer + the 2 × 2 ablation
   (claim form × loop width: e2c, e2c60, e2cm20, e2cm) on our side; competitors as published (decision 2026-12-01);
   label KM = e2cm / e2c60. Candidates e2c, e2bc, e2cm, e2cm20. Pilot on 92754 PASS (e2cm reproduces PV exactly;
   e2cm20 754 m vs e2cm 363 m there). Preview on PV's 8 segments (`rn3p_eval.m`, diagnosis): KM beats Schmidt
   at 60 m (e2cm / e2c60 median 1.28 at W200, 7/8; NEES60 ok 6/8 vs 4/8); loop 20 vs 60 m under KM ≈ equal (1.03).
   CF (§49, 150 segments, 2026-12-03): **FAIL**, no variant passes (`CF_criteria.md` result). One wind (V7) halves the
   strong-wind median drag error (0.214 → 0.119) but 40 % stay > 15 % off; V6's claim covers 0.86–0.96 at 13.5 %.
   Revision 4 (e2cmw = e2cm + one wind, 8 segments): **STOP-drag**. At 60 m the 2 s-block fit is already good
   (median drag error 0.062, e2cm) and one wind is not better (0.081; L* equal).
   RN revision 4 (2026-12-04, the user: fix the comparison before testing): ablation e0cm (our mission without E2's
   law), LAW gate (e2cm / e0cm) for OURS, METHOD label (e2o vs every competitor on their own mission). 2100 flights
   (1800 left).
   RN revisions 5–9 (2026-12-04, `RN_criteria.md`; decisions in `decisions.md`):
   - 5 / 5b: the competitors also fly our wide loop with heading changes (set rnw, flyers `*60`);
   - 6: confidence intervals and folds by wind DAY (88 days, 150 segments), not by segment;
   - 7: OURS frozen to e2cm before results; competitor memory ×0.5 / ×2 on our path (rnt05 / rnt2); model-form case
     (truth = CB linear fit) required at S7;
   - 8: everyone flies 4 calibration loops (prefix `r4*`; the old `rn_*` files are not used). Pilot: e2cm and vbt
     now enter the area 20 s apart (was 90 s);
   - 9: LAW = LAW-SAFE (own-bound safe distance e2cm / e0cm, CI lower > 1, own danger ≤ 10 %) AND LAW-ACC
     (L\* CI upper > 1).
   - 10: E0's wind random walk q was an unsourced 0.01 (PX4 default 0.05): e0p / e0cm also fly at 0.05 (sets rnq /
     rnqw); each competitor keeps its better q; LAW must hold against both e0cm.
   - 11: the 4 adaptive competitors adapt R only, so they too fly at q 0.05; e2k1, e2k8, e2bc, e2cm20 dropped.
   Theory predictions P1–P5 written before results (`staged/env/E2_theory.md`; `experiments/ml/e2_theory_eval.py`).
4. **Next MATLAB run:** `RUN_MATLAB.md` §48: 5250 flights (about 80 h on 8 workers), then `summaryrn` → 6 CSVs
   (`lh_features_rn.csv`, `_rnw`, `_rnt05`, `_rnt2`, `_rnq`, `_rnqw`) → `rn_eval.py` + `e2_theory_eval.py`. Biggest risk: LAW
   (e0cm flew farther than e2cm in L\* on the pilot). Still open: E0-std tilt over-confidence; the bias drift after BR.
   Interim (15 segments, `RN_interim.md`): H-qstrong (E2's q inflated in strong wind) checked in stage QS
   (`staged/env/QS.md`, 2026-12-05): FAIL at the mapping check QS-0 (pilot 92754 corr N 0.84, mean E −0.56 m/s),
   so no verdict. QS2 (`staged/env/QS2.md`): mapping PASS (lag 0, corr 0.96 vs block truth); QS-INFL FAIL and
   QS-TRUE FAIL (rho strong 1.67, light 2.49): no strong-specific inflation; E2's q above truth's in all classes
   (hypothesis H-qall; windows approximated, n = 5). Observation error ≈ constant offset, its q ≈ 0. Nothing changed.
   Addendum: QS/QS2 read the no-return branch (S0) instead of the flown mission (mr); rho and H-qall unreliable.
   Checked 2026-12-05: RN flights fly the advisor's mission (loss → return nose held → regain → figure-eight → final
   entry); the 15 interim seeds are calibration/dev, 15 distinct non-test days, 5 per class; tables match.
   **GitHub Actions runner (skill `gh-sim`, 2026-12-05):** pilot e2cm × 15 interim segments on MATLAB R2022b, 15 jobs,
   6.5 min; 76 s median per flight; `ap_export` table identical to the user's r4 e2cm (324 columns, diff 0). Estimate
   (e2cm timing only): 5250 flights ≈ 6.6 h at 20 jobs. Moving the RN rest there is the user's call.
   **Stage GH (run 47549788985, `staged/env/GH.md`): GH-ID FAIL.** 525 interim flights, 20 jobs all green, median 75 s
   per flight. 5 of 6 tables identical to the user's (diff 0); rn: runner 150 rows, user 780 (the 150 shared rows
   identical). Hypothesis: extra r4 files in the user's results/env. Waiting on the user.
5. **3D port (S5), decisions closed 2026-12-04** (`decisions.md`, `S5_port_plan_draft.md`): time base 1:1; Dryden
   vertical wind for MoTUS; z vibration re-extracted from the 12 public PX4 logs; E2 learns horizontal AND vertical
   law (vertical claims only from the 117 measured-w segments, with its own ablation); barometer its own IAE / VB
   group; e0p = full PX4 EKF2-class baseline. In the cloud meanwhile: novelty literature check, real-log check
   (public PX4 logs, GNSS cut in replay for scoring only).
   Added 2026-12-05: ArduPilot dead-reckoning failsafe (decision layer, no new flights) and an outage-replay
   Q tuner (Goodall / RL-AKF class: grid search, own GNSS as reference, no RTK, no toolbox).

## 3. Key numbers (2D, dev; pre-audit code unless marked; each from its report)

| what | number | source |
|---|---|---|
| Perfect knowledge at the loss vs the best competitor | 1.24–1.95× (no point ≥ 2); knowing the post-loss wind ×4.2–5.4 | `OB.md` |
| Drag calibration, heading held (old) | ≈ 0.5× the truth at 5 m/s (bias / wind confounded) | `DC.md` |
| Drag calibration, YC (heading changes, whole series) | median 0.98–0.99×; strong wind median error 8.5 %, rms 21 % (heavy tail) | `YC.md`, `YD.md` |
| E2 v2 vs every competitor (fair stop), W 100 / 200 | 0.94 / 1.12 | `YD_lh_logged_output.txt` |
| E2 YC, claim 1 % (e2k1) vs every competitor, W 100 / 200 | fair 1.53 / 1.82; own bound 1.85 / 2.17; own danger 8.7–10.4 % vs 36–86 % | `KS.md` (logged) |
| Learned force model (Neural-Fly DAIML) vs our physics model, real flights | ties at light wind; physics better 1.24× strong, 1.64× gusty | `NF_check.md` |
| AI safe-distance predictor | no gain at the 95 % guarantee (FAIL) | `AP.md` |

## 4. Flyers

| name | what |
|---|---|
| `e2o` | E2 v2: law from the observed wind, old calibration |
| `e2c` | E2 YC: YC mission and whole-series calibration, its own claimed drag uncertainty |
| `e2cf`, `e2k1`, `e2k4`, `e2k8` | E2 YC with the claim set to 2 / 1 / 4 / 8 % (YD, KS) |
| `e2b1`, `e2b2`, `e2b8` | E2 YC + bias re-initialisation (BR), claim 1 / 2 / 8 % |
| `e2oi`, `e2of`, `e2od`, `e2ow` | oracles (bounds only) |
| `e2cm` | **OURS (frozen, RN rev. 7)**: 60 m figure-eight with heading changes, all-loop smoothed calibration, KM claim, E2 law |
| `e0cm` | e2cm without E2's law (ablation for LAW) |
| `e0p`, `iaer`, `iaert`, `vb`, `vbt` | competitors; suffix `60` = on our path, `60m05` / `60m2` = memory ×0.5 / ×2 |

## 5. Data and seeds

- **S3 set:** `data/s3_segments.csv` + `data/s3_wind.mat` (150 measured dev segments, 50 per class, 20 Hz, N-E-D). Sources: WFIP2, ASIT, MoTUS. Splits in `data/*_days.csv`.
- **Seeds:**
  - dev 92xxx (S3: 92651–92800);
  - calibration 94001–94600;
  - **test 93201–93800 only at S8.**
- **Not in git:** `results/`, `refs/pdf/`, and the Neural-Fly data (licence: the authors' written permission is needed for use in a publication).

## 6. Code map

| piece | file |
|---|---|
| 2D simulator, missions, bank, logging | `experiments/wpn/wpn_simulate.m` (large: grep) |
| filter step / constants | `estimator/wps_ekf_step_aug.m`, `wps_ekf_consts_aug.m` |
| E2: wind law, observed wind, calibration hook | `estimator/e2_wind_law.m`, `e2_air_velocity.m`, `e1g_post.m`; settings `experiments/p2/e1g_params.m` |
| drag calibration | `estimator/e1g_dragfit_sm.m` (whole series), `e1g_dragfit.m` (old) |
| competitors | `estimator/akf_ekf_step.m`, `experiments/p2/akf_params.m` |
| runs | `experiments/p2/env_run.m`, `s3_cells.m`, `*_jobs.m`, `env_matlab_run.m` |
| export / evaluators | `experiments/p2/ap_export.m`; `experiments/ml/*_eval.py` (tests: `test_evaluators.py`) |
| user's MATLAB commands | `analysis/staged/env/RUN_MATLAB.md` |

## 7. Rules that bite most often

- **Criteria and scripts are committed before any run.** No threshold is loosened after a result. On FAIL: hypotheses only, and the user decides.
- **The estimator never reads truth.** Oracles and diagnosis switches are off by default and refused in judged sets.
- **A mechanism found on one segment is a hypothesis** until a pre-registered multi-segment check (lesson 2026-12-02).
- **Compare as published papers do:** competitors as published, the same conditions, ablation of our own parts (`LIT_comparison_practice.md`).
- **Talk to the user in simple Vietnamese.** Tag every claim ĐÃ KIỂM CHỨNG or GIẢ THUYẾT.
