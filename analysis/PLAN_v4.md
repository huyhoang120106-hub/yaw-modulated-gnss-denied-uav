> **Superseded on 2026-11-28 by `analysis/PLAN_v5.md` (the user: "bỏ hết plan đi, viết lại plan mới"). Kept as history only; it governs nothing.**

# PLAN v4 (2026-11-14, user): measure → classify → safety map → return, official results in 3D 6-DoF

Governing plan from 2026-11-14. It consolidates `PLAN_v3.md` (13–01 Nov), `PLAN_ENV.md` (05 Nov) and the user's decisions since (`decisions.md`: 2026-11-12 paper scope, 2026-11-13 TI-2 scope and drag scale from calibration). Where they disagree, this file holds. The working rules of `CLAUDE.md` and PLAN_v3 Section 5 (seeds, criteria before runs, no loosening, PASS / FAIL then STOP) are unchanged.

## 1. The paper in one sentence

> After a complete GNSS loss, a multirotor that **measured its own wind while GNSS was available** knows **which wind class it is in, how far it can fly safely in that class, and when it must turn back** — shown in 6-DoF simulation with measured winds and checked on real PX4 logs.

## 2. The chain (user, 2026-11-14)

| | GNSS available | → GNSS lost | → | → |
|---|---|---|---|---|
| step | **① Measure**: the vehicle measures its wind (gust intensity, mean wind) | **② Cluster map**: which wind class it is in, with a probability ("light gusts, 85 % sure") | **③ Safety map**: how far / how long that class flies safely ("this class: about 150 s") | **④ Return**: when to turn back |
| in the code | estimator **E1g**: G1 statistic with the GNSS velocity and its own air velocity; noise-aware; drag scale from calibration (`E1a_criteria.md`) | classifier on the measured features, with the measurement's own uncertainty | per class, a safe time / distance quantile from Monte Carlo on calibration seeds, E1g flying | decision rule: turn back while the remaining safe budget still covers the way back |
| status | **G1b PASS** (E1a, MATLAB, 728 flights); G3 running | to design | to design (G4 is its core) | to design |

Why both maps: the cluster map says **where** the vehicle is (with what certainty). The safety map says **what that means** for its range. The return decision needs both: it uses the safety quantile under the class probabilities, so an uncertain class gives a more cautious decision.

## 3. Platform and where results come from (user, 2026-11-14)

- **Official results, the safety map and every number in the paper come from the 3D 6-DoF simulator**: B3a plant (cascaded controller → rotor speeds, 3-axis Dryden, SK8-X + Pixhawk 4) with E1g ported onto E0-3D (B3b). 3D is closer to a real vehicle: tilt and thrust coupling, vertical gusts, barometer.
- **2D is for development only**: fast iteration of the design, about 2–3× faster per flight. No 2D number is reported as a result of the paper. The 2D gates (G1b, G3, …) decide whether a design is worth porting.
- Real PX4 logs (P5) check the measurement and the safe-distance prediction outside simulation.

## 4. Stages (each: criteria committed first, run, PASS / FAIL with numbers, STOP)

| stage | content | platform |
|---|---|---|
| E1a / G1b | gust measurement of E1g | 2D dev, **done: PASS** |
| RV1–RV1c | real vibration levels from PX4 logs (healthy vehicles) | real data, **done**: core 0.15 / 0.85 / 2.2 m/s² |
| G1c | gust measurement at the real levels, E1g flying, lag-1 | 2D dev, **done: FAIL by 1 corner cell, accepted as a limit of use** (user) |
| DR | realistic drag: truth law per seed from B2a, E1g calibrated by the batch fit (consistency checks 1–3) | 2D dev, next |
| G3 | E1g flies farther than E0, kdall, khgm (closed loop; competitors given the vehicle's noise) | 2D dev, after DR |
| G4 | E1g's own prediction of its safe distance is honest (misses ≤ 5 %, not over-cautious) | 2D dev |
| G5 | robustness: calibration ±15 %, drag-law shape, J ±30 %, crosswind, speeds, the 2.8 m/s² outlier | 2D dev |
| CM | ② cluster map: classes, features, probability; tested on held-out flights | 2D dev, then 3D |
| 3D-a | port E1g (blocks ①, noise-aware R) onto E0-3D; staged checks (B3b equivalents) | 3D |
| 3D-b | G1b, G3, G4 repeated in 3D (the design confirmed in 6-DoF). **kdall becomes the full VDM of Khaghani & Skaloud 2018** (dynamic model driven by the rotor speeds, parameters and wind as states), as its paper (user 2026-11-14). Each 3D step is first flown as a pilot of moderate size to see the process before the large run (user) | 3D |
| SM | ③ safety map built in 3D on calibration seeds 94001–94200 / calibration days | 3D |
| RT | ④ return rule designed on dev seeds, then evaluated | 3D |
| P5 | real PX4 logs: ① and the safe-distance prediction against the logged GNSS | real data |
| P6 | **official test in 3D**: test seeds 93201–93400, frozen test days, N = 200, criteria frozen first | 3D |
| P7 | paper | |

## 4b. Where the comparison with other algorithms happens (accepted by the user 2026-11-14)

**Level 1: the estimator alone.** Each algorithm flies its own flight, with the same seed, wind and vibration, and we measure its safe distance L*_W.
- In 2D: G3 (now).
- In 3D: 3D-b, and in P6 for the reported numbers.
- Question answered: how much farther does E1g fly than E0 (PX4-style), kdall (published, learns the drag scale) and khgm, before it is outside the corridor?

**Level 2: the whole chain (②–④).** Each competitor gets **its own** cluster map, safety map and return rule, built the same way from its own flights. That is the fair version: a map built for E1g says nothing about E0. On the same test flights, measure:
- the mission outcome: back inside GNSS before a violation, or not;
- the distance reached before turning back;
- false "safe" (it believed it was safe when it was not) and wasted range (it turned back much earlier than needed).

Question answered: with its own maps, which system gets farther **and** comes back safely more often?

**Baselines without the maps:**
- one fixed safe time for all winds (no cluster map);
- the estimator's own covariance alone (no safety map).

These show what the maps add, separately from the estimator.

All reported comparisons (both levels) come from the 3D official test (P6, N = 200, test seeds and days).

## 4c. Drag: what is calibrated, what is estimated in flight (user, 2026-11-14; one logic for simulation, 3D and real logs)

| quantity | changes during a flight? | how E1g handles it |
|---|---|---|
| drag per unit mass (k_d; the mass is inside it, as PX4 EKF2_BCOEF) | **no**: a property of the airframe (shape, mass, propellers) | **calibrated once per vehicle configuration** and held as a consider state with its calibration uncertainty. It is re-calibrated only when the configuration changes (payload, propellers). |
| mean wind, gusts | **yes**, continuously | **estimated in flight**: the wind states, and the gust intensity measured by E1g (block ①) |

- Why not learn k_d in flight: on a straight path the filter cannot separate "more drag + less wind" from "less drag + more wind". It pushes the wind error into k_d, which drifts 50–110 % (kdall; `E1a_pilot.md`). Learning in flight spoils a quantity that was right.
- **How calibration is done** (the same in every setting): a batch least-squares fit of the drag coefficient and a constant mean wind, on GNSS-phase data **with heading or speed changes**; it is not done by a filter.
  - When the heading turns, the wind stays fixed in NED while the drag turns with the body, so the two separate.
  - The fit is cross-validated on another segment or flight of the same vehicle, and that holdout error is the calibration uncertainty given to E1g.
  - A log whose calibration part has too little heading change is **excluded, not guessed**. The exact threshold is fixed in the P5a criteria.
- **In simulation (2D and 3D):** the calibration error is the per-seed ±15 % draw (user, 2026-10-13), with its ends (dp15 / dm15) as robust cases.
- **On real logs (P5):** the GNSS part of the same log before the cut is used. This is the method of B2a, where 20 real PX4 vehicles had a drag fit with a cross-flight holdout.

### Consistency checks to keep simulation and reality in line (each done at the stage named; a mismatch goes to the user)

1. **Calibration error, simulation against reality (P5a).** The holdout error of the real calibration (B2a style) must be compared with the ±15 % used in simulation. If the real error is larger, the larger level enters G5, the 3D stages and the safety map.
2. **Drag-law shape (before 3D-a; DECIDED by the user 2026-11-14: realistic per-seed law).** The simulation truth is CB's quadratic law (user, 2026-10-13). B2a found real PX4 vehicles **linear-dominated**, with the mixed form not identifiable from logs. The sh08 case (linear share 0.8, from B2a) is therefore the realistic one. Today it is a robust case, and G1b passed in it. **Decision (user, 2026-11-14: "oke nếu thực tế ổn và có khả năng như vậy"):**
   - From the calibration step on (before 3D-a), the simulation truth draws a **mixed drag law per seed**, with its linear share sampled from B2a's measured range (D5: about 0.75–0.99 by axis and airspeed). This replaces the fixed CB quadratic law of 2026-10-13.
   - E1g's drag form is one identifiable effective form (check 3). It is calibrated by the **same batch fit as on real logs**, run on the simulated GNSS phase (check 1). The calibration error then comes from the method, not from an assumed ±15 %.
   - The 2D stages already run (G1b, G3) keep their committed setting and are not re-labelled.
3. **E1g's drag form on real logs (P5a).** The form E1g uses must be the form that is calibrated: one effective form, chosen in the P5a criteria by holdout error, since B2a found the mixed form not identifiable. It must not be a form the logs cannot pin down.
4. **Vibration (RV1, now; user 2026-11-14: healthy vehicles only).** E1g's own accelerometer white-noise estimate on real logs should fall in the 0.15–0.85 m/s² range used in simulation (B2a). If it does not, the simulated levels are revised before the 3D safety map.
5. **Mass or configuration change.** The safety map and k_d hold for one configuration. A change means re-calibration, and it is stated as a limit of use.

## 5. Decided (kept)

- E0-std frozen (87b4e69). The new estimator is E1g, in its own files.
- Drag scale from calibration and held, as PX4 EKF2_BCOEF (2026-11-13). Learning it in flight (kdall) is a competitor and a reported flaw: it drifts on a straight path and loses control in closed loop.
- No-turbulence winds are out of scope (2026-11-13).
- Vibration (user, 2026-11-14, after RV1 / RV1b): per-sample core levels **0.15, 0.85 and 2.2 m/s²**, every gate passing at all three (user: 2.2 is the upper end of normal real vehicles that pass PX4's own vibration rules, RV1b; the upper level may only be raised by RV1c). Above 2.2 m/s² is out of scope: damaged or badly vibrating vehicles should not fly the mission. E1g's own noise estimate flags "outside the validated envelope".
- Thresholds are tied to the mission corridor W = 20 / 50 m (`E1_gates.md`).

## 6. Chosen (user, 2026-11-14: "cũng được", after the proposal)

**Comparison**
- Both levels of Section 4b. The paper's main claim rests on level 2, the whole chain with each competitor given its own maps.
- Level 1 is the supporting evidence.
- The two no-map baselines are kept.

**② Cluster map**
- Classes: gust intensity × mean wind along the path (head / tail), about 3 × 3. Boundaries come from the distribution of the measured winds (MoTUS, WFIP2).
- Probability: from the measurement's own uncertainty (number of fixes, spread of the estimate), checked for calibration on held-out flights ("85 %" must be right about 85 % of the time).

**③ Safety map**
- Measured in distance, with the time at the path speed given beside it.
- "Safe" = the 95 % level: at most 5 % of flights exceed it, as G4.
- Built in 3D, with E1g, for the platform simulated.

**④ Return rule**
- Turn back when out + back + a turn margin reaches the 95 % safe distance of the **probability-weighted mixture** of classes. A less certain class therefore turns back sooner.
- The turn margin is measured in 3D.
- Success = back inside GNSS with no corridor violation at any time.

**Real data (P5)**
- **PX4 Flight Review only.** Public, CC-BY. FMU-v5 / Pixhawk 4 logs carry the platform's sensor suite. The download works from the session (as B2a).
- **Not available:** the user has no vehicle to fly, and cannot reach the INSANE dataset (2026-11-14).
- Method:
  1. select moving steady segments of 60 s or more (about 65 of 130 FMU-v5 logs in the P1 survey);
  2. split dev / test and freeze the test list before any run; exclude the P1 survey and B2a logs;
  3. calibrate the drag scale from each log's GNSS phase (as PX4 EKF2_BCOEF; block ③ on real data);
  4. hide GNSS from a random time, run E1g on the logged IMU, magnetometer and barometer, and compare with the logged GNSS.
- Checks:
  - ① the stability of the gust measurement between the two halves of a segment (there is no wind truth);
  - ③ the honesty of the safe-distance prediction (false "safe" ≤ 5 %).
- **Limits:**
  - the truth is GNSS, at meter level, small against W/2 = 10–25 m; the 19 RTK logs give a cm-level subset;
  - mass and drag of each vehicle are unknown (hence calibration per log);
  - replay only: the logged vehicle was not flown by E1g, so ④ is tested in 3D only.

## 7. Still open (decided with the user before the stage that needs them)

- Whether a short realistic yaw manoeuvre stays as an option in the return (PLAN_ENV's Y1 / Y2 factors).
- The exact class boundaries and numbers, fixed in the CM stage's criteria before any classification run.
