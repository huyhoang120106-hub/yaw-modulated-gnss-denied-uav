# Stage ENV-D pilot result: who flies the vehicle after the loss? (Octave, dev seeds, N = 16) — **replay is biased**

Criteria: `ENVD_criteria.md` (0fa0412), committed before any pilot flight except one disclosed smoke set.
- Run in Octave (cloud): 48 flights, all complete. Light (MoTUS) and moderate (WFIP2) wind, 5 m/s, heading held, 300 s, seeds 92101–92108.
- Summary: `envd_summary` (0dd64e8).

This is a pilot: one platform (Octave), two winds, one speed, 16 pairs. It decides whether a full stage is needed; it is not a result for the paper.

## Readings (paired HL ratio of T_ε [95 % CI]; T_ε = time until |estimate − truth| first exceeds ε)

| | ratio | T25 | T50 |
|---|---|---|---|
| R_open | kdall / E0, both in replay | 1.80 [1.38, 2.65] | **2.61 [1.61, 4.07]** |
| R_own | kdall flying / E0 flying | 1.14 [1.03, 1.34] | **1.20 [0.95, 1.51]** |
| A_E0 | E0 flying / E0 replay | 1.01 [0.99, 1.04] | 1.01 [0.97, 1.07] |
| A_kdall | kdall flying / kdall replay | 0.68 [0.48, 0.89] | **0.46 [0.29, 0.84]** |
| P_kdall | kdall passive on E0's flight / kdall flying | 1.10 [0.98, 1.26] | 1.07 [0.95, 1.26] |
| P_E0 | E0 passive on kdall's flight / E0 flying | 1.00 [0.98, 1.01] | 1.00 [0.98, 1.04] |

**Interpretation fixed in the criteria: replay is biased**, because A_kdall's CI excludes 1 and R_own is not within 20 % of R_open.

## Medians

| | light: T25 / T50 [s] | light: e at 60 / 120 / 300 s [m] | moderate: T25 / T50 [s] | moderate: e at 60 / 120 / 300 s [m] |
|---|---|---|---|---|
| E0 replay | 26 / 44 | 60 / 91 / 180 | 26 / 36 | 102 / 176 / 341 |
| kdall replay | 43 / 171 | 28 / 32 / 112 | 44 / 89 | 31 / 64 / 157 |
| kd replay | 30 / 69 | 47 / 90 / 218 | 30 / 41 | 77 / 153 / 402 |
| E0 flying | 26 / 42 | 55 / 124 / 230 | 27 / 37 | 101 / 196 / 471 |
| kdall passive (E0 flies) | 28 / 54 | 34 / 58 / 183 | 36 / 53 | 60 / 99 / 290 |
| kdall flying | 28 / 49 | 43 / 46 / 127 | 29 / 52 | 39 / 74 / 173 |
| E0 passive (kdall flies) | 27 / 45 | 34 / 87 / 223 | 25 / 39 | 89 / 162 / 310 |

Ground distance flown in 300 s (commanded 1500 m): replay 1500; E0 flying 1428 / 1451; kdall flying 1419 / 1488 m.

## What it shows

1. **kdall's large replay advantage at the safety thresholds does not survive closed loop.** Its T50 advantage over E0 falls from 2.6× (replay) to 1.2× (each flies its own flight; CI contains 1). kdall's own T50 is more than halved once an estimate flies the vehicle.
2. **E0 is unaffected** (A_E0 = 1.01). The bias is specific to the estimator with the released drag scale.
3. **What matters is whether an oracle flies, not which estimator flies.** A passive estimate on the other estimator's closed-loop flight behaves like the flying one (P ≈ 1.0–1.1).
4. **kdall keeps an advantage at long horizon.** Its error at 300 s is about half of E0's in closed loop: 127 against 230 m in light wind, 173 against 471 m in moderate.

## Cause hypothesis (not tested here)

- In replay, the truth controller holds the ground velocity constant against every gust.
- A drag scale 2–3× too high makes the inferred air velocity respond less to drag changes, so the estimate leans toward "the ground velocity stays what it was at the loss". Under an oracle controller that is exactly right.
- With an estimate in the loop, nothing holds the ground velocity. The vehicle drifts with the wind change, and the lean no longer helps at short range.

This would also explain why every variant with a higher effective drag scale gained D25 / D50 in replay (kd, cons15, kdg05, kdgm).

## Consequences

- **The D_ε numbers of ENV1, ENV1b and ENV1c are replay numbers.** They do not describe a real total loss for estimators with a released or raised drag scale. The same holds for any GNSS-cut replay of a flight that was flown with GNSS, including public flight logs.
- The envelope, and any comparison for the paper, must come from **closed-loop** flights.
- Pilot limits: N = 16, Octave only, one speed, two winds. The A_kdall and R_own readings need a full stage on MATLAB (more winds and speeds, calm air, N = 50, criteria committed first) before they are claimed.

**Stop here.**
