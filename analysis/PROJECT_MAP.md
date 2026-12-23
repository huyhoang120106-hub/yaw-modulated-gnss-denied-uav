# PROJECT MAP: read this first (rewritten 2026-12-22; the 2D history is in git: `git log -p analysis/PROJECT_MAP.md`)

One page. Read it before anything else, then only what the task needs.
- **Governing plan:** `analysis/PLAN_v5.md`. **Rules:** `CLAUDE.md`. **Closed decisions:** `analysis/decisions.md` (long; search it).
- **Main criteria:** `analysis/staged/env/S78_criteria.md` (S7 / S8, Sections 1-20). **Lessons:** `analysis/LESSONS.jsonl`. **Bugs:** `analysis/SO_LOI.md`.

## 0. Now
- **S8 is READY, not released, not flown (`S8_prep.md`, 2026-12-23).** Rules: `S78_criteria.md` Section 20.
- **Flown only when the user names S8:** 600 test segments x 10 flyers = 6000 flights, about 6 h, once. Order of the run: Section 20 item 10. Also waiting for a name: `cdrag` (linear true drag, 973 dev flights; does not block S8).
- **What S7 says before S8** (in-sample): E2 leads every rival, tuned ones too (Section 3). **Weak in strong wind:** a tie with the best constant law, 0.95 against a PX4 with a perfect three-axis compass, 1.08 against PX4 with E2's own heading sample. Cause not found (`STRONG_diag.md`, `REC5.md`); no E2 v6.
- **The user has NO drone.** Real evidence = public data only: Matrice 100 (`RL.md`, wind law only). Public PX4 logs surveyed twice, NOT ENOUGH, closed (`RP_survey.md`, `RP2_survey.md`).
- **Test-day wind is sealed:** nobody opens, prints or plots `data-s8` or its build logs before the S8 run.
- **Then:** S8 report, careful literature review, the friend's repo (cite / co-author), the paper (`paper/` is empty).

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
| S8 preparation | READY: sealed wind on `data-s8` (600 segments, 104 days, checks PASS), release guard, judges rehearsed | `S8_prep.md` |
| S8 | **not released, not flown** | `S78_criteria.md` Section 20 |

## 3. Key numbers (S7, 600 segments, in-sample, not for the paper; `S7d.md`, `S7e2.md`, `S7_rivals.md`)

| E2 against | W 20 | W 50 | strong wind, W 20 |
|---|---|---|---|
| strongest IAE | 1.21 | 1.42 | 1.11 |
| strongest VB | 1.21 | 1.37 | 1.11 |
| strongest PX4 (perfect three-axis compass, more information than E2) | 1.12 | 1.35 | 0.95 |
| PX4 with E2's own heading sample | 1.24 | 1.56 | 1.08 |
| E2 with the best constant wind law (what learning in the flight is worth) | 1.09 | 1.26 | 1.00 |
| E2's own filter with a 60 s wind-std stop (cross-fitted) | 1.00 (tie) | 1.00 (tie) | |

Lost flights at the same 88 m (W 20): E2 2.3 %, best constant law 4.9 %, PX4 7.6 %, IAE / VB 8.5 %.
Weak points to state in the paper: strong wind; one drone; simulation driven by measured wind, real flights test the wind law only; the own bound does not stop better than a fitted wind-std rule on the same filter; the Goodall-type tuner was not flown.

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
