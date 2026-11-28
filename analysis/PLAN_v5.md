# PLAN v5 (2026-11-28, user: "bỏ hết plan đi, viết lại plan mới")

The only governing plan from 2026-11-28. It replaces `PLAN.md` (13/10), `PLAN_ERR.md`, `PLAN_v3.md`, `PLAN_ENV.md` and `PLAN_v4.md`; those stay in git as history only. The working rules of `CLAUDE.md` still hold: criteria and scripts committed before every run, no loosening after a result, PASS / FAIL with numbers then STOP, the estimator never reads truth, seeds and data splits, MATLAB R2022b / Octave tests, parameter source tags. `analysis/decisions.md` keeps the record.

## 1. The question

A quadrotor loses GNSS (and its camera) without warning, in gusty wind. It must fly on by dead reckoning: IMU plus a drag model, with the wind estimated.

What makes the error grow is **model error that accumulates over minutes**: the drag law and the wind's change.

Every adaptive filter in use learns its noise from **one-step** residuals (one GNSS fix at a time), which barely see that error. Stage OC (PASS, 2026-11-28) measured it on the advisor's mission:
- all one-step learners (IAE-R, VB in both readings, E1h) are consistent while GNSS is there;
- one minute into the outage they are 2–20× overconfident.

**Claim to test:** a filter that learns its model-error process noise from **rehearsed outages** (short artificial GNSS losses it flies itself) knows its long-horizon error. With that, it:
- **(a)** decides how far it can go safely better than the one-step learners and PX4;
- **(b)** possibly flies farther. Stage RC tells whether there is room.

**Limits known before we start:**
- **L\*.** Ceiling studies (CE, CE2, CE3) found that even perfect knowledge at the loss gives only 1.28–1.83× the best competitor. The wind's change after the loss is unknowable to everyone, so a large L\* margin everywhere is not physically available.
- **Safety.** The large margin, if any, is in the vehicle's own stop decision.
- **Novelty.** Outage-drift tuning of Q is known for INS/GPS: Goodall & El-Sheimy offline; RL-AKF online on ground vehicles (`analysis/staged/env/LIT_goodall.md`). What may be new must be shown:
  - in-mission, from a few rehearsals, after an unforeseen loss;
  - on the environmental model error (wind, drag) of a drag-aided multirotor;
  - against one-step adaptive filters, with consistency and a mission metric.

## 2. Fixed principles

1. **The mission (the advisor, PR #15 review, 2026-11-24).**
   - Before the loss: a normal mission.
   - The return is fixed for every flyer: nose held, back until GNSS.
   - Every special activity happens only after the return, in the GNSS zone: the drag calibration on a figure-eight for every flyer, and the rehearsals for ours.
   - Only the **final pass** into the denied zone is judged (stage NM).
2. **One mechanism, not an assembly (the advisor, 2026-11-28).** Ours is the EKF plus process noise learned from rehearsed outages. Nothing else of ours is added: no gust measurement, no gust-model choice, no drift correction, no separate noise estimate. Everything shared (the drag calibration) is given to every flyer. Competitors run as their sources define them.
3. **Statistics from many real winds (the advisor, 2026-11-28).**
   - Many measured wind datasets, cut into hundreds of segments.
   - Every flyer frozen first, then all flown at once on the same segments.
   - Claims only from the statistics.
4. **Official numbers from the 3D 6-DoF simulator (the user, 2026-11-14).** 2D is for development only; no 2D number goes into the paper.

## 3. Flyers

| role | flyer | definition |
|---|---|---|
| **ours** | **E2** | the E0-style EKF with the drag model and the shared post-return drag calibration, plus **process noise learned from the rehearsals** of the run-up (below) |
| base / competitor | **E0 (PX4)** | the same EKF and calibration, nominal process noise (PX4-style); E2 minus its one mechanism |
| competitors | **IAE-R, IAE-R(s)** | innovation-based adaptive estimation of R (Mohamed & Schwarz), both readings |
| competitors | **VB, VB(s)** | variational-Bayes adaptive R (Särkkä & Nummenmaa), both readings |
| ablations | **E1h, E1hd** | the earlier assembled design, to show what one mechanism does against it |

**E2's mechanism (designed in its own criteria file after RC; this is the frame):**
- During the run-up, the vehicle flies K rehearsals: a clone of the filter predicts without GNSS for T_r s, scored against the GNSS fixes at checkpoints.
- The process-noise levels of the model-error channels (mean-wind random walk and velocity noise; candidates from RC) are chosen to **maximise the likelihood of the rehearsals' errors under the clone's own predicted covariance**. This is a multi-step likelihood, not a one-step innovation.
- The filter flies on with those levels: they change its gains while GNSS is there and its covariance after the loss.

## 4. Data

**Wind** (`analysis/staged/env/WD_plan.md`):
- measured 3D wind from WFIP2 (z18, z21, z23 at 10–21 m, complex terrain), ASIT (offshore) and MoTUS (light);
- segments of 1600 s at 20 Hz with a quality filter and wind-only labels;
- days split into calibration/dev and test by rule R4 before use;
- test days are not touched before the frozen run.

**Other randomness** (IMU errors, drag-law draw, GNSS error, t_loss, vibration draw) **comes from seeds:**
- dev: the 92xxx blocks;
- **test: 93201–93800**, one per test segment (93201+ never used).

**Vibration:** the measured PX4 library (low / mid / high), rotated within each wind class.

## 5. Metrics (fixed in the frozen-run criteria before the run)

- **Primary:** L\*_W of the final pass (W = 20, 50 m): the true distance from the loss at which the error first exceeds W/2.
  - Per stratum (wind class × source) and overall: the paired HL ratio with 95 % CI against each competitor and the best competitor, and the share of segments won.
- **Secondary (to be shown to the advisor):** the **self-decided L\***. Each flyer stops on its own bound (its covariance reaches W/2 at a fixed confidence). It fails if the true error passed W/2 first. Compared at equal miss rate (5 %), each competitor allowed its best fixed inflation factor.
- **Logged:** consistency (NEES per horizon, as OC), the run time, flights that did not enter.

## 6. Stages (each: criteria first, run, PASS / FAIL with numbers, STOP on FAIL)

| # | stage | platform | status |
|---|---|---|---|
| S1 | **RC**: room check, process noise of E1h × {3, 10} on wind / velocity | 2D, user's MATLAB | running |
| S2 | **WD**: wind segment bank (dev now, test at S6); measured-segment wind input in the simulator | data + 2D | dev bank building |
| S3 | **E2 in 2D**: design, unit tests, Octave pilot; a dev run on dev segments against E0 (PX4), E1h, E1hd and the competitors (development, no claim) | 2D | after S1 |
| S4 | **3D port**: E2, E0 (PX4), IAE / VB, E1h / E1hd, the NM mission, the 3-axis segment wind; staged checks as B3b (Jacobians, consistency, sanity) | 3D | after S3 |
| S5 | **3D pilot** of moderate size on dev segments: mechanics and **run time**; decides the size of S7 (before S7, never after) | 3D | |
| S6 | **Freeze:** every flyer tagged; frozen-run criteria committed; test segments built | — | |
| S7 | **The one run:** about 600 test segments × the flyers, all at once | 3D, user's MATLAB | |
| S8 | report; then the paper | | |
| S9 (optional) | real PX4 logs: artificial outages (as rehearsals) on logged flights, to check E2's consistency outside simulation | real data | |

**Dropped from the earlier plans:** the cluster map and the class-quantile safety map (PLAN_v4 ② and ③), the return rule (the return is fixed), yaw excitation and retrodiction (PLAN.md / ERR), the pre-loss figure-eight and pre-loss calibration. Any of them comes back only by a new user decision.

## 7. Where the work stops for the user

- a result needed from the user's MATLAB (RC, the S3 dev run, S5, S7);
- any FAIL (hypotheses only; the next step is the user's);
- the S7 size, if S5 shows it does not fit;
- before S7;
- any change to this plan.

Between those points the work runs on, and every ruling made on the user's behalf is written to `analysis/decisions.md`. Before every plan, criteria file or report, the process audit is run (`analysis/staged/env/AUDIT_2026-11-28.md` lists what it checks).
