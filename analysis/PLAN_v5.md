# PLAN v5 (2026-11-28, user: "bỏ hết plan đi, viết lại plan mới"; revised the same day: contributions, the two maps, what if it does not win; the root and the new algorithm)

The only governing plan from 2026-11-28. It replaces `PLAN.md` (13/10), `PLAN_ERR.md`, `PLAN_v3.md`, `PLAN_ENV.md` and `PLAN_v4.md`; those stay in git as history only. The working rules of `CLAUDE.md` still hold: criteria and scripts committed before every run, no loosening after a result, PASS / FAIL with numbers then STOP, the estimator never reads truth, seeds and data splits, MATLAB R2022b / Octave tests, parameter source tags. `analysis/decisions.md` keeps the record.

## 1. The paper in one sentence

> After an unforeseen GNSS loss in gusty wind, a quadrotor that **identifies, in flight, the law by which today's wind changes** (from its own wind estimates) **knows how far it may have drifted, which wind it is in and how far it can go safely**, and it goes farther at the same safety than drones whose filters learn their noise one step at a time. Shown in 3D 6-DoF simulation on hundreds of measured wind segments.

## 1b. The root and the answer (the user and the advisor, 2026-11-28)

- **The root:** after the loss the wind **cannot be predicted** (the user).
- **The advisor's answer:** do not try to predict it; use statistics over many measured winds.
- **This plan's answer:**
  - do not predict the wind's value;
  - learn, in the flight, **the law by which today's wind changes over every horizon** (seconds to minutes);
  - put that law inside the EKF (E2), then build the wind-class and safety maps on many measured winds.
- **E2 is the user's own algorithm.** It uses no other paper's method: IAE, VB, Goodall's tuning and PX4's fixed model are competitors or background, not parts of it.

## 2. Why (what is already measured)

- **The error that matters is model error that accumulates over minutes** (drag law, the wind's change). Every adaptive filter in use learns its noise from one-step residuals, which barely see it.
  - Stage OC (PASS, 2026-11-28): IAE-R, VB (both readings) and E1h are consistent while GNSS is there, and 2–20× overconfident one minute into the outage.
  - Their covariance at 60 s is about 60 m in every condition, while the true error ranges from 51 to 232 m.
- **The physics bounds L\*.** Even perfect knowledge at the loss gives only 1.28–1.83× the best competitor (CE, CE2, CE3), because the wind's change after the loss is unknowable to everyone. A large margin in L\* everywhere is not available.
- **The decision is where a large margin can be.**
  - A drone must decide on its own how far to go. A filter that does not know its error either overshoots (unsafe) or must stop early everywhere.
  - Earlier 2D results: the wind-class map plus the filter's own covariance gave an honest safe distance, +15 / +34 % over one fixed distance (CS2 PASS); the class map alone was not honest at W 50 (CS FAIL).

## 3. Contributions (ranked)

| | contribution | what shows it | expected strength |
|---|---|---|---|
| **C1 (main)** | **A drone that knows how far it can go after a GNSS loss.** The chain wind-class map → safety map → stop / turn-back point, built on a filter whose uncertainty is honest over the outage. At the same miss rate it reaches farther than the same chain built on each competitor. | **The self-decided distance at equal miss rate (5 %), and the mission outcome** (back in GNSS before a violation, distance reached, false "safe", wasted range), against each competitor with its own maps | the large margin, if any, is here |
| **C2 (the mechanism)** | **One mechanism instead of an assembly:** the EKF identifies the wind process itself (gust σ, T and the mean wind's random walk q) in flight from its own wind estimates over lags of 1–300 s, not from one-step residuals and not from simulated outages | consistency (NEES per horizon) against IAE / VB / PX4; ablation against E1h / E1hd | needed for C1 |
| **C3** | **L\* of the final pass** (the advisor's metric): the same or farther than the best competitor | paired HL ratios per stratum | parity to modest gain (bounded by the physics) |
| **C4 (finding)** | **One-step adaptive filters are overconfident over GNSS outages**, measured on many real winds; a single-scale wind model looks honest on Dryden wind and is 2–4× overconfident on measured wind (`WS_extra.md`) | NEES per horizon, per wind class and source | holds whatever C1–C3 give (OC already PASS in 2D) |

**Literature check for E2 (2026-11-28, searches only, to be deepened before any claim):**
- no work found that identifies a multi-scale wind process in flight for GNSS-denied multirotor dead reckoning;
- related pieces exist:
  - rational / Gauss-Markov approximations of von Kármán spectra (simulation);
  - persistence and autoregressive wind forecasting (wind energy);
  - an IMM-UKF bank over turbulence regimes that adapts its noise online for fixed-wing wind estimation (closest to the wind-class idea).

**Deeper literature check (2026-11-29, `analysis/staged/env/LIT_E2.md`):**
- **Goodall's 2009 Calgary PhD thesis** tunes the process noise ONLINE from simulated outages while GPS is there. Its cost weighs both accuracy and consistency, the predicted drift against the real drift. It covers land-vehicle IMU noise only; there is no wind.
  - So **"the filter learns its process noise from practice outages so its covariance stays honest" is published.** E2 must not be sold that way.
- **What remains E2's own:**
  - identifying the **wind process itself** (mean-wind random walk, gust σ and T) from the vehicle's own wind estimates with a multi-lag structure function (1–300 s), on a drag-aided multirotor without an airspeed sensor, frozen at an unforeseen loss;
  - the fit is a classical Allan-variance-style noise fit (El-Sheimy et al. 2008), so the novelty is the use, not the fit.
- **The wind-class + safety-map layer:** no published combination was found. The parts exist separately: wind-regime classification, conformal safety regions (Lindemann et al. 2023), and ArduPilot's dead-reckoning failsafe with a fixed timeout, the obvious baseline.

**Novelty boundary, stated in the paper.**
- Outage-drift tuning of Q is known for INS/GPS: Goodall & El-Sheimy (offline), RL-AKF (online, ground vehicles); see `analysis/staged/env/LIT_goodall.md`.
- What is ours:
  - identifying the wind process in flight from the vehicle's own estimates (no simulated outages), before an unforeseen loss;
  - the environmental model error (wind, drag) of a drag-aided multirotor;
  - the chain to a safe distance;
  - the evaluation on many measured winds against one-step adaptive filters.

## 4. Fixed principles

1. **The mission (the advisor, PR #15 review, 2026-11-24).**
   - Before the loss: a normal mission.
   - Fixed return, nose held, back until GNSS.
   - Every special activity only after the return: the drag calibration on a figure-eight for every flyer (E1hd's rehearsals, an ablation, also only there).
   - Only the **final pass** into the denied zone is judged.
   - Passive estimation before the loss (each filter's normal work, the wind features) is allowed.
2. **One mechanism in the estimator (the advisor, 2026-11-28).**
   - Ours is the EKF plus the in-flight wind law, and nothing else added inside the filter.
   - The maps are not part of the estimator: they are the decision layer, and **every flyer gets its own maps built the same way**.
   - Shared items (the drag calibration) go to every flyer. Competitors run as their sources define them.
3. **Statistics from many real winds (the advisor, 2026-11-28).** Hundreds of measured wind segments; every flyer and map frozen first, then all flown at once on the same segments; claims only from the statistics.
4. **Official numbers from the 3D 6-DoF simulator (the user, 2026-11-14).** 2D is for development only.

## 5. The system

**① Estimator.**

| role | flyer | definition |
|---|---|---|
| ours | **E2** | E0-style EKF, drag model, the shared post-return drag calibration, and **the wind process identified in the flight** (as coded, `estimator/e2_wind_law.m`). The filter's two wind slots are a Gauss-Markov gust (σ, T) and a mean-wind random walk (q). While GNSS is there, they are fitted every 10 s to the structure function of the vehicle's **own** wind estimates over the last 900 s (how much its wind changes after 1 s … 5 min). No rehearsals and no simulated outages: that variant is Goodall's 2009 approach (`LIT_E2.md`). The planned v2 fits the law through the estimator's own response (WSC). After the loss the filter uses that law for both: the **statistical prediction** of its two-slot law (the gust decays, the mean persists; WS: only 1–5 % better than simpler predictors), and the **right growth of its uncertainty**. It replaces E1h's single-scale gust fit, the gust-model choice, the drift correction and the separate noise estimate |
| base / competitor | **E0 (PX4)** | the same EKF and calibration, nominal process noise; E2 without its mechanism |
| competitors | **IAE-R, IAE-R(s), VB, VB(s)** | as their sources (Mohamed & Schwarz; Särkkä & Nummenmaa), both readings |
| ablations | **E1h, E1hd** | the earlier assembled design |

**② Wind-class map.**
- Before the final pass, the vehicle's own measured wind features (mean wind along the path, gust intensity, turbulence intensity; from its own estimates in the GNSS phase) give a class probability.
- Classes from the distribution of the measured segments (wind class × gust level, about 3 × 3).
- Trained on calibration segments; tested on held-out ones.
- Built per flyer from its own estimates.

**③ Safety map.**
- Per class, and per flight through the flyer's own covariance (CS2's form: class plus own covariance, split-conformal corrected), the distance it may fly into the denied zone at the 95 % level.
- Built per flyer on calibration segments.

**④ Stop / turn-back point.**
- On the final pass the flyer stops, or turns back, when its safe budget from ③ is spent.
- The return path itself stays fixed (nose held), as the advisor asked. Only the point is decided.

**Baselines without the maps:**
- one fixed distance for all winds;
- the flyer's own covariance alone.

## 6. Data

- **Wind** (`analysis/staged/env/WD_plan.md`):
  - measured 3D wind from WFIP2 (z18, z21, z23 at 10–21 m, complex terrain), ASIT (offshore) and MoTUS (light);
  - 1600 s segments at 20 Hz, a quality filter and wind-only labels;
  - days split by rule R4 before use.
- **Three uses, never mixed:**

  | use | wind | seeds |
  |---|---|---|
  | dev | calibration/dev days | the 92xxx blocks |
  | **calibration** (building the maps ② ③) | calibration/dev days, segments not used for dev runs | 94001–94600 |
  | **test** | test days only, at S8 | 93201–93800, one per test segment (93201+ never used) |

- **Vibration:** the measured PX4 library (low / mid / high), rotated within each wind class.

## 7. Metrics (all fixed in the frozen-run criteria before the run)

- **C1 (main):**
  - the self-decided distance at equal miss rate (5 %); each competitor gets its own maps and also its best fixed inflation factor;
  - the mission outcome: back in GNSS before a violation; distance reached; false "safe"; wasted range.
- **C2:** NEES per horizon; ablation ratios.
- **C3:** L\*_W of the final pass (W = 20, 50 m), paired HL ratio with 95 % CI per stratum and overall, and the share of segments won.
- **C4:** NEES per horizon for every flyer, per wind class and source.

## 8. If it does not win (written now, before any result)

Each outcome maps to a fixed claim. No metric, threshold or stratum is changed after a result.

| outcome | what the paper claims | what happens next |
|---|---|---|
| RC NO ROOM (S1) | — | E2 is still built; its aim becomes C1 / C2 (honest uncertainty), not a longer L\*. C3 is expected at parity and reported as such |
| E2's dev check fails (S3): not consistent, or C1 not better than E1hd's chain on dev | — | STOP; hypotheses to the user. The user chooses among written options: (a) use the identified law only for the post-loss covariance (no change to the gains while GNSS is there); (b) fit the law through the estimator's own response (WSC, E2 v2); (c) drop E2 and make C4 plus the chain on the best existing filter the paper, stating the assembly honestly. **2026-11-30: S3 FAILED (G1); the user chose (b).** As built, E2 v2 fits the same law on the *observed* wind (GNSS velocity minus the drag-model air velocity per fix) instead of the smoothed estimate; gate S3b (`staged/env/S3b_criteria.md`, S3's rules) |
| S8: C1 wins, C3 at parity | **the main result:** farther at the same safety; L\* level; one-step learners overconfident | paper |
| S8: C1 and C3 both win | the above plus a longer L\* | paper |
| S8: C1 at parity or worse, C2 holds | an honest-uncertainty filter and a measurement study (C2 + C4) on many real winds | paper with that scope; no "better" claim |
| S8: nothing holds except C4 | a measurement paper: one-step adaptive filters are overconfident over GNSS outages on measured winds, how much, and where | paper with that scope; the method is reported as not better |

## 9. Stages (each: criteria first, run, PASS / FAIL with numbers, STOP on FAIL)

| # | stage | platform | status |
|---|---|---|---|
| S0 | **WS, root check on measured wind, no flight:** on dev segments, from the wind alone, (1) does a multi-scale law fitted on the pre-loss window predict the next 30–300 s better than holding the wind or E1h's single-scale model? (2) is its predicted spread honest where the single-scale one is not? | data (Python) | criteria next |
| S1 | **RC**: room check, E1h process noise × {3, 10} on wind / velocity | 2D, user's MATLAB | running |
| S2 | **WD**: wind segment bank (dev and calibration now, test at S7); the segment wind input in the simulator | data + 2D | dev bank building |
| S3 | **E2 in 2D**: design, unit tests, Octave pilot, dev run on dev segments against E0 (PX4), E1h, E1hd and the competitors (consistency, L\*) | 2D | after S1 |
| S4 | **The maps in 2D**: the wind-class map and the safety map per flyer on calibration segments; checked on held-out dev segments (honesty of the 95 % level; the self-decided distance) | 2D | after S3 |
| S5 | **3D port**: E2, E0 (PX4), IAE / VB, E1h / E1hd, the NM mission, the 3-axis segment wind, the map features; staged checks as B3b | 3D | |
| S6 | **3D pilot** on dev segments: mechanics and **run time**; decides the sizes of the 3D calibration and test runs (before them, never after) | 3D | |
| S7 | **3D calibration run** (maps built in 3D, frozen) and **freeze** of every flyer and map (tag); the frozen-run criteria committed; test segments built | 3D, user's MATLAB | |
| S8 | **The one test run:** about 600 test segments × the flyers, maps applied, all at once | 3D, user's MATLAB | |
| S9 | report (claims as in Section 8), then the paper | | |
| S10 (optional) | real PX4 logs: artificial outages on logged flights, to check E2's consistency and the class features outside simulation | real data | |

**Dropped from the earlier plans:** yaw excitation and retrodiction (PLAN.md / ERR), the pre-loss figure-eight and pre-loss calibration, and the return manoeuvre comparison (the return is fixed). Any of them comes back only by a new user decision.

## 10. Where the work stops for the user

- a result needed from the user's MATLAB (S1, the S3 / S4 dev runs, S6, S7, S8);
- any FAIL (hypotheses and the written options of Section 8; the choice is the user's);
- the run sizes, if S6 shows they do not fit;
- before S8;
- any change to this plan.

Between those points the work runs on. Every ruling made on the user's behalf is written to `analysis/decisions.md`. Before every plan, criteria file or report, the process audit is run (`analysis/staged/env/AUDIT_2026-11-28.md` lists what it checks).

## Revision 2026-12-13 (the user: "giữ đề làm hướng 1")

The problem and the system of Sections 4–5 stay. What changes is what the paper sells and the tolerance judged:

| | contribution | shown by |
|---|---|---|
| **C0 (new, first)** | **The physical limit.** After the loss no estimator, ours included, goes much farther: even perfect knowledge at the loss gives at most about ×2 (earlier CE/OB, pre-audit; to be re-flown), and only knowing the future wind gives ×4–5, which no one can. | oracle flyers (perfect at the loss; knowing the future wind) against the best real flyer at W 20, on the dev and test segments |
| **C1 (main)** | **The safe decision at small tolerance.** E2 knows its own error, so its own-bound stop / turn-back point is safe (danger ≤ 5–10 %) and as far as the physics allows; competitors that are over-confident overshoot, or must be inflated and stop early. | own-bound safe distance at W 20, and at equal danger (each competitor at its best inflation) |
| C2 | honesty (NEES per horizon, per class) | as Section 7 |
| C3 | L\* at parity (bounded by C0) | as Section 7 |
| C4 | one-step adaptive filters are over-confident in outages | as Section 7 |

- Tolerance: **W 20 (±10 m) main, W 50 logged.** W 100 / 200 are not judged (dropped 2026-12-09).
- The dev gates move from W 100 / 200 to W 20 in RN revision 12 (`staged/env/RN_criteria.md`). The 15 interim
  segments whose W 20 numbers were already seen are left out of the gates and reported apart.
- The oracle runs for C0 are a separate small stage after RN, criteria first.
- Section 8's table holds with C0 added: whatever C1 gives, C0 and C4 are reported.
