# RQ criteria: does the set 1 % keep its edge when the drone turns back?

Written 2026-12-02, before any RQ flight. The user: "nó chỉ đúng bay thẳng thì mình bay ko thẳng thử xem".

## Why (`KM_criteria.md`)

- The honest claim (KM: the drag-scale uncertainty as accelerometer noise) is honest (NEES60 1.0–1.5). In strong wind it flies about half as far straight as the set 1 % (360–600 m vs 732–916 m).
- **H-trade:** the set 1 % gains on the straight leg because its wind absorbs the drag error. That holds while the air velocity stays as during the calibration; a turn back reverses the air velocity, so the absorption should fail there.

## Flights (Octave, full simulation; set `rq`)

| id | flyer | segment | half width |
|---|---|---|---|
| Q1 | e2k1 (set 1 %, Schmidt) | 92754 | 60 |
| Q2 | e2c + KM (own claim, `kd_meas` inflate) | 92754 | 60 |
| Q3 | e2k1 | 92757 | 60 |
| Q4 | e2c + KM | 92757 | 60 |

- After the entry, for each W in {100, 200} m: bisection (tolerance 10 m) on the true depth d.
- The drone flies straight out to d, turns back and flies home. The trial succeeds if it regains GNSS without its true position leaving W/2.
- Lr(W) = the deepest success; Lc(W) = the straight L\* at that W (`lstar`, return_mode 'bisect'; `wpn_simulate`, stage RQ).

## Labels (fixed now)

| label | condition | reading |
|---|---|---|
| **T-flip** | at W 200 on both segments, the honest claim's Lr ≥ the set 1 %'s Lr | the straight-leg edge of the set 1 % does not carry to a return: H-trade supported |
| **T-same** | at W 200 on both segments, the set 1 %'s Lr ≥ 1.15 × the honest claim's | the set 1 % keeps its edge on the return too: the honest claim needs the drag–wind correlation (H-corr) |
| otherwise | | mixed; reported |

Logged: Lr / Lc per flyer and W (how much of the straight distance survives a turn back).

## Result (Octave, full simulation, 2026-12-02): **mixed** (neither T-flip nor T-same) → STOP

| segment | flyer | W | Lc (straight) [m] | Lr (return) [m] | Lr / Lc |
|---|---|---|---|---|---|
| 92754 | e2k1 (set 1 %) | 100 | 367 | 86 | 0.23 |
| 92754 | e2c + KM (honest) | 100 | 252 | 165 | 0.65 |
| 92754 | e2k1 | 200 | 724 | 198 | 0.27 |
| 92754 | e2c + KM | 200 | 359 | 264 | 0.74 |
| 92757 | e2k1 | 100 | 574 | 269 | 0.47 |
| 92757 | e2c + KM | 100 | 364 | 131 | 0.36 |
| 92757 | e2k1 | 200 | 914 | 543 | 0.59 |
| 92757 | e2c + KM | 200 | 592 | 287 | 0.48 |

Source: `results/env/rqQ{1..4}_seg_v5_tdb2a_Y0_cl{e2k1,e2c}_{92754,92757}.mat`, `r.mis.mr.S.ret` (bisection
trials logged there; all four flights entered the corridor).

- **T-flip:** W 200, honest ≥ set 1 %: 92754 264 ≥ 198 (holds), 92757 287 < 543 (fails) → not met.
- **T-same:** W 200, set 1 % ≥ 1.15 × honest: 92754 198 < 304 (fails), 92757 543 ≥ 330 (holds) → not met.
- On 92754 the set 1 %'s straight edge is gone on the return (it keeps 23–27 % of its straight distance; the honest
  claim keeps 65–74 % and returns farther at both widths). On 92757 the set 1 % keeps its edge (Lr 1.9–2.1× the honest).
- Two segments only: a diagnosis, not a reported result.

**Hypotheses (not tested; no fix made):**
- **H-trade-dir:** the wind's absorption of the drag error fails on a turn back only when the return reverses the
  air velocity along the axis carrying the drag error; that depends on the wind direction against the corridor,
  which differs between 92754 and 92757.
- **H-corr:** the honest claim still loses on 92757 because the filter drops the calibration's drag–wind
  correlation; carrying it would give the honest filter the set 1 %'s straight-leg gain without its return loss.
- **H-size:** the honest claim on 92757 (4–8 %) is larger than its true calibration error, so it spends margin it
  need not; on 92754 the claim and the error agree.

## RQ2: more segments, by wind direction (written 2026-12-02, before any RQ2 flight)

The user: "làm đi" (run the return test on more segments). Purpose: tell H-trade-dir, H-corr and chance apart.

**Wind direction of the strong dev segments** (whole-segment mean of `data/s3_wind.mat`, the corridor runs north):
92754 37° from the corridor (oblique, along), 92757 89° (across). Every strong segment with the wind along the
corridor blows north (a tailwind on the way out); none blows south, so the head-out case is not covered.

**New segments** (one per vibration group in each direction, the same flyers and settings as Q1–Q4):

| direction | vrlo | vrmid | vrhi |
|---|---|---|---|
| along (≤ 16°) | 92790 (16°) | 92758 (6°) | 92768 (13°) |
| across (≥ 85°) | 92769 (85°) | 92761 (87°) | 92777 (89°) |

12 flights (Q5–Q16: e2k1 and e2c + KM on each), set `rq`. With Q1–Q4: 4 along (92754 + 3), 4 across (92757 + 3).

**Labels at W 200 (fixed now; mutually exclusive):**

| label | condition | reading → next step |
|---|---|---|
| **D-dir** | along: honest Lr ≥ set 1 % Lr on ≥ 3 of 4; across: set 1 % Lr ≥ 1.15 × honest on ≥ 3 of 4 | H-trade-dir: the set 1 %'s edge holds only in a crosswind → H-corr, to get the crosswind gain honestly |
| **D-1pct** | set 1 % Lr ≥ 1.15 × honest on ≥ 6 of 8 | the edge is general → H-corr |
| **D-honest** | honest Lr ≥ set 1 % Lr on ≥ 6 of 8 | the honest claim returns at least as far → it becomes ours (RN revision) |
| mixed | none of the above | chance or another cause; reported, STOP |

W 100 and Lr / Lc are logged. Eight segments, one flight each: a diagnosis, not a reported result.

## RQ2 result (Octave, full simulation, 2026-12-02): **mixed** → STOP

Source: `results/env/rqQ{1..16}_seg_v5_tdb2a_Y0_cl{e2k1,e2c}_<seed>.mat`, `r.mis.mr.S.ret` (all 16 entered);
calibration from `r.mis.mr.S.env.e1cal` (calibrated / true drag acceleration per axis, as `cf_refit` `ratio`).

| segment | wind | set 1 %: Lc / Lr W 200 [m] | honest (e2c + KM): Lc / Lr W 200 [m] | Lr 1 % / honest | honest's drag error x, y @5 m/s | honest's claim x, y |
|---|---|---|---|---|---|---|
| 92754 | along 37° | 724 / 198 | 359 / 264 | 0.75 | +5 %, +6 % | 9.9 %, 9.1 % |
| 92790 | along 16° | 1571 / 399 | 1509 / 448 | 0.89 | +5 %, +11 % | 7.9 %, 6.3 % |
| 92758 | along 6° | 665 / 436 | 575 / 368 | 1.18 | +3 %, 0 % | 2.0 %, 6.6 % |
| 92768 | along 13° | 898 / 330 | 900 / 324 | 1.02 | +3 %, −6 % | 2.0 %, 2.0 % |
| 92757 | across 89° | 914 / 543 | 592 / 287 | 1.89 | −1 %, −9 % | 3.7 %, 4.7 % |
| 92769 | across 85° | 397 / 93 | 376 / 88 | 1.06 | +19 %, +33 % (form L) | 3.3 %, 6.6 % |
| 92761 | across 87° | 737 / 392 | 754 / 418 | 0.94 | −1 %, −1 % | 2.0 %, 2.0 % |
| 92777 | across 89° | 1029 / 306 | 476 / 134 | 2.28 | +5 %, +3 % | 5.9 %, 2.8 % |

W 100 (Lr, 1 % / honest): 92754 86 / 165, 92790 170 / 183, 92758 212 / 204, 92768 244 / 222, 92757 269 / 131,
92769 71 / 70, 92761 228 / 245, 92777 277 / 74.

- **D-dir:** along, honest ≥ 1 % on 2 of 4 (92754, 92790; needs 3); across, 1 % ≥ 1.15 × honest on 2 of 4 (92757,
  92777; needs 3) → not met. **H-trade-dir is not supported.**
- **D-1pct:** 1 % ≥ 1.15 × honest on 3 of 8 (92757, 92777, 92758; needs 6) → not met.
- **D-honest:** honest ≥ 1 % on 3 of 8 (92754, 92790, 92761; needs 6) → not met. Two more are within the bisection
  tolerance of 10 m (92768 6 m, 92769 5 m).
- Sum of Lr at W 200 over the 8: set 1 % 2697 m, honest 2331 m. The gap comes from 92757 and 92777, where the honest
  claim is also much shorter on the straight leg (Lc 592 vs 914, 476 vs 1029). On the other six the two are within
  about 20 % of each other, both straight and back.
- The share of the straight distance kept on a return (Lr / Lc) is about the same for both flyers on 7 of 8
  segments; only 92754 shows the set 1 % losing its straight edge on the return.

**Hypotheses (not tested; no fix made):**
- **H-straight:** the honest claim's loss is not about turning back; it is the straight-leg gap of `KM_criteria.md`
  on some segments (92757, 92777), carried into the return. Its cause is open.
- **H-corr:** the honest filter drops the calibration's drag–wind correlation; on segments where that correlation is
  strong (the claim of 4–6 % on one axis, against 2 % where the two tie: 92761, 92768) it loses wind information the set
  1 % keeps by accident.
- **H-chance:** one flight per turn depth; a gust at the turn decides a trial (non-monotone results were not seen,
  but are not excluded).
