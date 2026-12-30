# PROJECT MAP: read this first (rewritten 2026-12-22; the 2D history is in git: `git log -p analysis/PROJECT_MAP.md`)

One page. Read it before anything else, then only what the task needs.
- **Governing plan:** `analysis/PLAN_v5.md`. **Rules:** `CLAUDE.md`. **Closed decisions:** `analysis/decisions.md` (long; search it).
- **Main criteria:** `analysis/staged/env/S78_criteria.md` (S7 / S8, Sections 1-20). **Lessons:** `analysis/LESSONS.jsonl`. **Bugs:** `analysis/SO_LOI.md`.

## 0. Now
- **S8 is flown and judged: PASS on P1, P2, P3 (`S8.md`, 2026-12-24).** These are the official numbers. E2, scales and rivals are closed: no new version, no tuning on S8.
- **Stage SPEED: STOP, closed (`SPEED.md`, run 51490229246, dev, 2026-12-24).** Flying 14 instead of 5 m/s doubles the distance for EVERY filter; at +-10 m E2's lead over IAE / VB is gone (0.98 / 1.00). No speed version. At +-25 m still 1.3 (descriptive).
- **XSITE (secondary, no flight, 2026-12-24): WEAK (`XSITE.md`).** Scale from one site, flown at the others: only E2 (5.4 %) and PX4 stay within the limit from every home; E2 17 % / 37 % farther than the best PX4. Not proven against constant laws and strengthened IAE / VB. One paragraph in the paper.
- **PREDICT (2026-12-24): PARKED by the user, nothing flown (`PREDICT_criteria.md`).** Formula predicts the distance before the loss from E2's three wind numbers: right on average on S7, but about 6 % behind a simple 60 s wind-std rule at +-10 m, so most likely only a second contribution. Rules and splits stay valid if it is taken up again. Next step: the user's choice.
- **CRC (2026-12-24): E2 v5 against the closest published quadrotor method (Crocoll, KIT 2015) on the same base.** Dev AHEAD 1.126 / 1.276 (`CRC.md`); S7 scales frozen, 1.088 [1.070, 1.106] at +-10 m and 1.259 at +-25 m in-sample, strong wind level (`CRC_S7.md`, `CRC_calib.json`). His dissertation (p. 149) and Khaghani & Skaloud 2016 (p. 357) name the gap E2 fills (`LIT_E2.md` Section 5). **On the 600 S8 segments: AHEAD, 1.085 [1.068, 1.102] at +-10 m, 1.256 at +-25 m, strong wind level; lost at the same 87 m 2.5 % against 4.4 % (`CRC_S8.md`; rival added after S8 was opened, check R corrected after the flights).**
- **LEARN (2026-12-26): done, closed (`LEARN.md`, run 51962959828, S7, side table).** How long must E2 observe the wind? 60 s is enough at +-10 m by the rule (4.7 % lost, 1.118 against no learning), but loses twice as many flights as 900 s; at +-25 m 60 and 120 s are not enough, 300 s holds both. Advice: 300 s. E2 keeps 900 s.
- **RF (2026-12-27), CLOSED: whole filters on public recorded real PX4 flights with GNSS hidden (`RF.md`, rules `RF_criteria.md`, stage A `RF_stageA.md`). Reading: NOT CONFIRMED (own bound too small).** Test half once, 323 outages, 115 vehicles. Error 40 s after the loss, rival / E2: IAE 1.58, VB 1.51, PX4 2.13, Crocoll 1.24 (all BETTER); **constant law 0.94: E2 WORSE, learning gives nothing here**. Own 95 % ellipse holds 78 % (80 % needed). At equal safety with scales from other real drones, +-10 m: E2 1.03 x IAE and VB, 1.29 x PX4 (unequal safety); +-25 m no claim. The test half is used up. Say "recorded real flights, replayed", never "flight tested".
- **Cause of the larger error on real recordings (2026-12-28, exploratory, dev half; `analysis/diag_rf/CAUSE.md`):** roll and pitch drift after the cut (known tilt: 24.8 -> 13.5 m; simulation 11.4 -> 10.7 m). Noise settings do not lower it, but GNSS velocity noise 0.3 m/s repairs the self-report (76 -> 81 %). Learning the wind does not pay on these recordings even with perfect attitude.
- **SS (2026-12-29): STOP, closed (`SS.md`, rules `SS_criteria.md`, run 52587734677).** Straight and steady flight after the loss, 86 unseen stretches of 36 dev vehicles: constant law / E2 0.983 [0.872, 1.090] at 40 s, 1.05 needed. **Learning the wind is dropped as a main contribution**: a gain in simulation only. E2 as a whole still ahead of IAE 1.22, VB 1.22, Crocoll 1.46, PX4 1.47 (dev vehicles). Proposed to the user, not decided: the paper answers "how far without GNSS and camera, what limits it, can the self-reported error be trusted", E2 the strongest method in it.
- **Next (each waits for the user):** the main claim of the paper (see SS), a literature review for it, then the paper (`paper/` is empty; IEEE TAES first). Also waiting for a name: `cdrag` (linear true drag, 973 dev flights, sensitivity table), the friend's repo (cite / co-author).
- **Weak points the paper must state:** Section 3 of `S8.md` (a fitted wind-std stop on E2's own filter flies 5 % farther at +-10 m; no gain in strong wind over the strongest rivals; simulation with measured wind).
- **The user has NO drone.** Real evidence = public data only: Matrice 100 (`RL.md`, wind law only). Public PX4 logs surveyed twice, NOT ENOUGH, closed (`RP_survey.md`, `RP2_survey.md`).

## 1. The research
- **Problem.** A quadrotor (SK8, Pixhawk 4 sensors, no camera, no airspeed sensor) loses GNSS without warning in measured wind of every kind (light, moderate, strong; mean 0.8-14.6 m/s on S7), not only gusts. How far may it go before it must stop, at +-10 m (W 20, main) and +-25 m (W 50, secondary)?
- **Ours (`e2cm5`).** An EKF with strapdown prediction that identifies today's wind law (sigma, T, q) in flight from its own observed wind and applies it after the loss, with drag calibrated on a figure-eight.
- **Claim (confirmed at S8):** at equal safety (one scale c per flyer, frozen on S7, at most 5 % lost) E2 flies farther than the best PX4-, IAE- and VB-type filter on the SAME base and sensors.
- **Official numbers** come only from S8 (3D, seeds 93201-93800). S7 numbers are in-sample.

## 2. Stages

| stage | state | report |
|---|---|---|
| 3D port, mechanics (S5, S6), wind QC | PASS | `S5_5g.md`, `S6.md`, `WQC.md` |
| E2 v3 (vertical wind), v5 (strapdown base) | PASS on dev | `DG2_dev.md`, `V5.md`, `L31d_diag.md` |
| S7 calibration, 23 flyers x 600 segments | PASS, scales frozen in `S7_calib_v5d.json` (replaces v5c) | `S7c.md`, `S7d.md`, `S7e2.md` |
| RL: real flights (DJI Matrice 100, 99 flights, 8 unseen days) | PASS for the wind law only | `RL.md` |
| C0: ceiling with a perfect state at the loss | **DROPPED**: no oracle is a bound, before or after one repair | `C0d.md`, `C0e.md` |
| SPEED: E2 chooses its speed after the loss (dev) | **STOP** (G2 not met) | `SPEED.md` |
| XSITE: safety scale from one place, flown in another (S7 -> S8 flights) | WEAK, secondary | `XSITE.md` |
| S8 rivals (fixed stop, 60 s wind-std stop) | parameters frozen on S7 | `S7_rivals.md`, `S7_rivals.json` |
| changed conditions | `cimu` KEPT (1.204 / 1.195 / 1.284 at W 20, dev), `cmas` KEPT (1.189 / 1.198 / 1.291); both weak tests | `COND.md` |
| S8 preparation | READY: sealed wind on `data-s8` (600 segments, 104 days, checks PASS), release guard, judges rehearsed | `S8_prep.md` |
| **S8, official test** | **PASS** (P1, P2, P3) | `S8.md` |
| REH stage 1: the drone practises outages while GNSS is there and sets its own stop scale (dev half of the real logs) | run done, check C1 FAIL (millimetres between processor types), **nothing judged yet**, waits for the user | `REH_criteria.md`, `REH.md` |

## 3. Key numbers (S8, 600 unseen segments, 104 days, official; `S8.md`)

| E2 against | +-10 m | +-25 m | strong wind, +-10 m | S7 (+-10 m) |
|---|---|---|---|---|
| IAE (`iaer1005`) | 1.195 [1.171, 1.219] | 1.46 | 1.11 | 1.21 |
| VB (`vb5`) | 1.192 [1.167, 1.216] | 1.45 | 1.10 | 1.21 |
| PX4, perfect three-axis compass (more information than E2) | 1.120 [1.092, 1.148] | 1.35 | 0.98 (tie) | 1.12 |
| PX4 with E2's own heading sample | 1.237 [1.208, 1.267] | 1.54 | 1.09 | 1.24 |
| E2 with the best constant wind law (what learning in the flight is worth) | 1.084 [1.067, 1.100] | 1.26 | 1.00 (tie) | 1.09 |
| E2's own filter with a 60 s wind-std stop | **0.951 [0.928, 0.974]** | 1.01 (tie) | | 1.00 |

E2 lost 2.5 % of the flights (15 of 600). At the same 87 m: E2 2.5 %, best constant law 4.6 %, PX4 7.1 %, IAE 7.9 %, VB 8.4 %.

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
