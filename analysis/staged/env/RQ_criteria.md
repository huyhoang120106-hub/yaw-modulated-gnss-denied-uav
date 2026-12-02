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
