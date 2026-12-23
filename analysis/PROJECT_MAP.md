# PROJECT MAP: read this first (rewritten 2026-12-22; the 2D history is in git: `git log -p analysis/PROJECT_MAP.md`)

One page. Read it before anything else, then only what the task needs.
- **Governing plan:** `analysis/PLAN_v5.md`. **Rules:** `CLAUDE.md`. **Closed decisions:** `analysis/decisions.md` (long; search it).
- **Main criteria:** `analysis/staged/env/S78_criteria.md` (S7 / S8, Sections 1-19). **Lessons:** `analysis/LESSONS.jsonl`. **Bugs:** `analysis/SO_LOI.md`.

## 0. Now
- `cimu`, `cmas` done, order kept in both, both small effects (`COND.md`).
- **C0 (ceiling) dropped** 2026-12-22 (`C0e.md`).
- **S8 ON HOLD (review 2026-12-22, `PRE_S8_REVIEW.md`):** no 3D rival has a tuned constant wind law (L32), the S8 judge has no completeness gate (L33). `fc` answered L32 on dev; S7 with the stronger rivals is next.
- **Run `fc` DONE, mechanics PASS (`FC.md`, dev):** against tuned rivals E2 stays AHEAD: best constant law 1.116 / 1.254 (W 20 / W 50), IAE 1.224 / 1.426, VB 1.226 / 1.460, PX4 1.240 / 1.489. At EQUAL distance (100 m, S7, in-sample): lost E2 4.7 %, PX4 21.5 %, VB 29.9 %, IAE 31.9 % (exploratory; proposed as a secondary S8 result).
- **S7d done (2026-12-23, `S7d.md`):** mechanics PASS, scales frozen in `S7_calib_v5c.json`. In-sample W 20: IAE 1.21, VB 1.21, PX4 clean compass 1.12, best constant law 1.09; **strong wind: 0.95 against PX4, 0.995 against the constant law.**
- **Strong-wind diagnosis (`STRONG_diag.md`, two passes):** `e0p_def_cm` had more sensor information than E2; repairing the learned law gives nothing in strong wind (first proposal withdrawn); E2's extra error there starts at the loss (suspect: drag measurement before it).
- **S7e done after one repair (2026-12-23, `S7e2.md`; first try FAIL, `S7e.md`):** with the SAME heading sample E2 / PX4 = 1.24 at W 20 (strong 1.08), 1.56 at W 50, in-sample; the 0.95 in strong wind is against a PX4 with a perfect three-axis compass.
- **`rec5` (`REC5.md`): cause of the strong-wind weakness NOT found**; the drag measurement before the loss is not it (ratio 1.046). By the rule fixed before: no E2 v6, v5 goes to S8, the paper states the strong-wind limit.
- **Waiting for the user:** S8 preparation, no flight: `S78_criteria.md` Section 16 (rival stop rules), L34 (Goodall-type tuner, linear-drag truth).
- **Then:** build the blinded S8 wind (storage: a `data-s8` branch proposed, user decides), the release guard, S8 (one run), the paper (`paper/` is empty).
- **The user has NO drone.** Real evidence = public data only: Matrice 100 (`RL.md`, wind law only). Survey of public Pixhawk 4 logs for the whole E2: NOT ENOUGH (`RP_survey.md`, 14 of 120 vehicles usable); a survey of Pixhawk 6C / 6X logs is proposed.
- Nothing has touched the S8 test days.

## 1. The research
- **Problem.** A quadrotor (SK8, Pixhawk 4 sensors, no camera, no airspeed sensor) loses GNSS without warning in measured wind of every kind (light, moderate, strong; mean 0.8-14.6 m/s on S7), not only gusts. How far may it go before it must stop, at +-10 m (W 20, main) and +-25 m (W 50, secondary)?
- **Ours (`e2cm5`).** An EKF with strapdown prediction that identifies today's wind law (sigma, T, q) in flight from its own observed wind and applies it after the loss, with drag calibrated on a figure-eight.
- **Claim to test at S8:** at equal safety (one scale c per flyer, frozen on S7, at most 5 % lost) E2 flies farther than the best PX4-, IAE- and VB-type filter on the SAME base and sensors.
- **Official numbers** come only from S8 (3D, seeds 93201-93800). S7 numbers are in-sample.

## 2. Stages

| stage | state | report |
|---|---|---|
| 3D port, mechanics (S5, S6), wind QC | PASS | `S5_5g.md`, `S6.md`, `WQC.md` |
| E2 v3 (vertical wind), v5 (strapdown base) | PASS on dev | `DG2_dev.md`, `V5.md`, `L31d_diag.md` |
| S7 calibration, 23 flyers x 600 segments | PASS, scales frozen in `S7_calib_v5d.json` (replaces v5c) | `S7c.md`, `S7d.md`, `S7e2.md` |
| RL: real flights (DJI Matrice 100, 99 flights, 8 unseen days) | PASS for the wind law only | `RL.md` |
| C0: ceiling with a perfect state at the loss | **DROPPED**: no oracle is a bound, before or after one repair | `C0d.md`, `C0e.md` |
| S8 rivals (fixed stop, 60 s wind-std stop) | parameters frozen on S7 | `S7_rivals.md`, `S7_rivals.json` |
| changed conditions | `cimu` KEPT (1.204 / 1.195 / 1.284 at W 20, dev), `cmas` KEPT (1.189 / 1.198 / 1.291); both weak tests | `COND.md` |
| S8 | not built, not flown | `S78_criteria.md` |

## 3. Key numbers (S7, in-sample, not for the paper)

| E2 against | W 20 | W 50 | source |
|---|---|---|---|
| best IAE on the same base (`iaer1005`) | 1.21 | 1.45 | `S7c.md` |
| best VB on the same base (`vb5`) | 1.21 | 1.45 | `S7c.md` |
| PX4 without drag fusion (`e0p_def`) | 1.28 | 1.52 | `S7c.md` |
| E2 without the learned law (`e0cm5`) | 1.13 | 1.32 | `S7c.md` |
| E2's own estimator with a 60 s wind-std stop (cross-fitted) | 1.00 (tie) | 1.00 (tie) | `S7_rivals.md` |

**These leads are against rivals with an untuned wind law (L32) and may shrink.** Weak points to state in the paper: strong wind at W 20 (the law helps only 1.03); one drone; real flights test the wind law, not the whole filter; the own bound does not stop better than a fitted wind-std rule.

## 4. Flyers (`config/p3n_flyers.m`)

| name | what |
|---|---|
| `e2cm5` / `e0cm5` | **OURS** / ours without the law |
| `iaer5 iaert5 iaer1005 iaert1005 vb5 vbt5` | IAE (window 20 / 100) and VB on the same strapdown base |
| `e0p`, `e0p_def` | PX4 port, drag fusion on / off |
| `<base>_q05`, `_q10`, `_med`, `_pool`, `iaer1005_our`, `e0p_def_cm` | fair-comparison rivals of the run `fc` (`config/p3n_wlaw.m`) |
| `e0p_def_hd` | PX4 port with the same heading sample as E2, no magnetometer (S7e) |
| `e2oi5`, `e2of5`, `e2oxoff5`, `e2oxw25`, `e2oxw35` | oracles, never estimators: bounds only |
| names without the 5 | earlier bases, kept bit for bit |

## 5. Data and seeds

- **S7 set:** `data/s7/` (600 calibration segments). **Dev list:** `V5_dev_segments.csv` (139 clean S3 segments, `v5_seeds.m`).
- **S3 set:** `data/s3_segments.csv` + `data/s3_wind.mat` (150 measured dev segments, 50 per class, 20 Hz, N-E-D). Sources: WFIP2, ASIT, MoTUS. Splits in `data/*_days.csv`.
- **Seeds:**
  - dev 92xxx (S3: 92651–92800);
  - calibration 94001–94600;
  - **test 93201–93800 only at S8.**
- **Not in git:** `results/`, `refs/pdf/`, and the Neural-Fly data (licence: the authors' written permission is needed for use in a publication).

## 6. Code map (3D)

| piece | file |
|---|---|
| one flight: set-up, mission, result | `experiments/p3d/p3n_setup.m`, `p3n_mission.m`, `p3n_result.m`; driver `p3n_run.m` |
| flyers: configuration, build, step | `config/p3n_flyers.m`, `estimator/p3n_flyer_make.m`, `p3n_flyer_step.m` |
| E2 v5 filter, wind law | `estimator/e5x_step.m`, `e5x_dyn.m`, `e2_wind_law_v3.m` |
| IAE / VB on the same base; oracles | `estimator/akf5_step.m`; `estimator/e3o_*.m` |
| changed conditions | `config/p3n_condition.m` |
| run on GitHub | `ci/sim_request.json` -> `.github/workflows/sim.yml` (skill `gh-sim`); tables by `checks/s5_check.m` |
| evaluators | `experiments/ml/s78_eval.py` (S7 / S8), `s8_rivals.py`, `c0_eval.py`, `c0e_eval.py`, `cond_eval.py`; each has a `test_*.py` |
| the 2D code (history) | `experiments/wpn`, `experiments/p2` |

## 7. Rules that bite most often

- **Criteria and scripts are committed before any run.** No threshold is loosened after a result. On FAIL: hypotheses only, and the user decides.
- **The estimator never reads truth.** Oracles and diagnosis switches are off by default and refused in judged sets.
- **A mechanism found on one segment is a hypothesis** until a pre-registered multi-segment check (lesson 2026-12-02).
- **Compare as published papers do:** competitors as published, the same conditions, ablation of our own parts (`LIT_comparison_practice.md`).
- **Talk to the user in simple Vietnamese.** Tag every claim ĐÃ KIỂM CHỨNG or GIẢ THUYẾT.
