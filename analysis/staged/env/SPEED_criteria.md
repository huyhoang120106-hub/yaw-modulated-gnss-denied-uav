# Stage SPEED: does E2 fly farther by choosing its own speed after the GNSS loss? (criteria, committed before any flight)

User, 2026-12-24: the S8 result is not a breakthrough; proposal accepted ("Lm đi"): "after the GNSS loss the drone decides by itself how far it may go and
how fast to fly, only from the wind it learned, with nobody calibrating it". Speed after the loss is free (decisions.md, 2026-11-30): rivals get their best
fixed speed. **No flight has been made for this stage.** The run needs the user to name it.

## 1. What is known before the run

- The error after the loss grows with time, not distance (SPD_pilot.md: 2D, 3 segments), so every flyer gains from speed. **Being faster is not E2's merit.**
- Plan check without flying: `p3n_speed_plan` on 40 recorded E2 v5 filter states (run rec5, dev segments, state about 130 s before the entry). At 5 m/s the
  predicted own stop (±10 m) is close to the flown one (median about 80 m against about 90 m). The predicted gain of 14 over 5 m/s is about 2.3–2.5, not 2.8.
  **E2 chooses 14 m/s on 33 of 40, 11 on 4, 8 on 3.** So the choice matters only on days with a strong headwind, and it may well turn out to be level with
  "always fly fast". Rule G4 decides that.
- Dev winds: the mean airspeed needed for 12 m/s over ground exceeds 14.7 m/s (the nominal 45° tilt limit) on 50 of 139 segments, for 8 m/s on 23.

## 2. Flights

- Tag `spd`, set s3, the 139 dev segments of `v5_seeds.m` (purpose: this stage), MATLAB on GitHub, 33 flyers (`spd_flyers.m`), **4587 flights**, `split` pair,
  nparts 115 (coprime with 33), max_parallel 40.
- Eight flyers of S8, estimators unchanged: `e2cm5` (E2), `e0cm5_pool` (LAW: best constant wind law), `iaer1005`, `iaer1005_q10` (IAE), `vb5`, `vb5_q05` (VB),
  `e0p_def_cm`, `e0p_def_hd` (PX4). Each flies its final pass at 5, 8, 11 and 14 m/s: names `<flyer>_v05` … `_v14`. Plus `e2cm5_va`: E2 at the speed it chooses on board.
- 5 m/s = PX4 cruise default, 14 m/s = the platform's airspeed at the 45° tilt limit (decisions.md 2026-11-01). PX4's own cap MPC_XY_VEL_MAX is 12 m/s by
  default and would have to be raised for 14 m/s (its range allows it); this is stated wherever 14 m/s is reported.

## 3. Mission and choice

- The flight is the S8 mission up to 1 s after the calibration window ends, bit for bit the same for all speeds of a flyer. Then, still in the GNSS zone, the
  reference changes to the pass speed with the mission's mean acceleration (1 m/s²). Final pass 300 s (S8: 600 s).
- **Waiting reference**, all flyers and speeds of this run: PX4's own rule (v1.15.4 `PositionSmoothing.cpp`, MPC_XY_ERR_MAX 2 m) on the flyer's own position
  estimate, so that a fast flight into a headwind is flown as a real autopilot flies it and rivals are not made weak.
- **E2's choice** (`estimator/p3n_speed_plan.m`), from its own states only: (a) a speed is feasible when its calibrated drag model needs at most 45° of tilt
  against its own mean wind, with the airspeed raised by 1.645 of its learned gust sigma; (b) for each speed its own covariance is rolled forward without
  fixes until the 95 % bound reaches the corridor; (c) it takes the feasible speed with the largest speed × time; none feasible: 5 m/s.
- **The rivals get a choice too** ("own"): the constant-law twin the same rule with its constant law; IAE and VB the fastest speed feasible by their own drag
  model, wind and sigma; PX4 by its nominal drag, own wind and the nominal sigma. Offline selection among the flown speeds, since the flights are the same until the decision.

## 4. Scoring

- Judged table `spd_corr.csv`: as S8, and in addition a flight whose TRUE position is more than W/2 from the mission's line counts as lost. A drone pushed off its line has
  left the corridor. The S8 definition (estimation error only, `spd_features.csv`) is printed beside it, without a rule.
- A strategy = flyer at one fixed speed, or at its own choice: 8 × 5 = 40. Each has ONE scale c, cross-fitted over the two day halves of V5 (lost at most 5 %), S = safe
  distance at equal safety, day-cluster bootstrap with the scales re-chosen (2000 replicates, 90 % intervals). W 20 (±10 m) is judged; W 50 (±25 m) is reported.
- A strategy for which no scale keeps the loss at 5 % on a selection half is **not at equal safety**: it is printed with a mark and cannot be the best of anything (unless its whole family is so).
- **Best rival** of a family = its strategy at equal safety with the largest mean S on these same flights, chosen after the fact in the rival's favour. The best fixed speed of E2 (G4) is chosen the same way.

## 5. Rules (W 20, judged table)

| rule | statement | if not met |
|---|---|---|
| G0 safety | E2's own choice is itself at equal safety (Section 4) | STOP |
| G1 gain | S(E2 own choice) / S(E2 at 5 m/s): lower bound ≥ 1.5 | speed is no lever in 3D: STOP |
| G2 lead | S(E2 own choice) / S(best strategy of the family): lower bound > 1 for IAE, for VB and for PX4 | E2's lead is lost at speed: STOP |
| G3 no calibration | E2 own choice with its own bound as it is (c = 1): lost at most 11 of 139 (5 % not rejected at the 5 % level, `v5_eval.g3_limit`) | "nobody calibrates it" does not hold at speed: STOP |

**GO = G0 and G1 and G2 and G3.** GO only allows the next step: new calibration at speed and a new blind test (wind days never opened, a new strong-wind source), each with its own criteria.
STOP: the stage is closed, no speed version, and the paper is written on S8.

Wording, decided by two more rules that gate nothing:
- **G4 choice:** S(E2 own choice) / S(E2 at its best fixed speed). Lower bound > 1: "E2 chooses its speed" may be claimed. Interval includes 1: the paper may say only that E2 flies fast and needs no
  speed tuning; **self-chosen speed is not a contribution**. Upper bound < 1: use the fixed speed.
- **G5 law:** S(E2 own choice) / S(best strategy of LAW). Lower bound > 1: learning the wind law pays at speed. Otherwise no such claim at speed.

## 6. Mechanics (a FAIL voids the run: no ratio is printed)

K0–K4 as the condition runs (all 4587 files, readable, finite, own estimate, no set-up override, export rows, green tests). Then:
SP1 every entered flight took a decision and flew the speed in its name. SP2 `e2cm5_va` = the flight of `e2cm5` at the speed it chose (L20, L50 and both stop distances at c = 1, relative 1e-6).
SP3 the plan of a flyer is the same in its four flights (choice equal, predicted distances relative 1e-6). SP4 only E2 applied an identified law.

## 7. Also reported, no rule

Choice per wind class; speed over ground reached against commanded; flights pushed out of the corridor per speed; predicted against flown own stop of E2 (median and 5–95 % of the ratio); the c = 1
table of all 40 strategies (lost, mean distance); NEES 60 s after the entry per flyer and speed; W 50; light / moderate / strong; sensitivity of G1–G4 to k_gust 0 and 1 (from the logged plans:
own drag tilt is logged at 1.645 only, so this needs `p3n_speed_plan` re-run and is done only if G4 is not level).

## 8. Limits stated beforehand

- **Dev segments, flown many times.** These numbers never go into the paper as results.
- **Fixed-point wind.** The measured wind is replayed 1:1 in time. A drone at 14 m/s crosses eddies faster than a mast sees them, so real gusts would change faster for it. The direction of the effect on
  the ratios is not known (HYPOTHESIS: shorter gusts average out more, so the absolute distances here are on the low side). A run with the wind read at the airspeed rate is due before any claim.
- Drag above 10 m/s airspeed extrapolates the B2a data. Energy and battery are not modelled.
- 139 segments give about ±5 % on a ratio (run fc), so a small G4 or G5 effect will read as level.

## Debate: SPEED, hypothesis, 2026-12-24

- Innovator: three decisions from one learned law (how far, how fast, when to stop), without calibration, is a stronger statement than a filter that is some per cent better. Boldest test: E2 at c = 1 with its own speed.
- Pragmatist: the flights are the same until the decision, so fixed speeds give the choice for free, for the rivals as well. Cost: about 3.5–4 h on GitHub, no money.
- Contrarian: the plan already picks the top speed on 33 of 40. A reviewer will say "fly fast" is trivial and helps everybody. Drag-scale error grows with airspeed, so E2, which leans on drag, may lose
  its lead to PX4, which does not. A rival with the same simple rule may equal E2.
- Main risk: GO on G1–G3 with G4 level, i.e. longer distances but no new contribution. The wording rules G4 and G5 exist for that case.
- Decision input: Proceed with code and tests; fly only when the user names the run.
