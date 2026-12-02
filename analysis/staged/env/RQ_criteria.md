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
