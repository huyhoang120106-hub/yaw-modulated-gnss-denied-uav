# S7 rivals: does the drone need its own error bound? (2026-12-22)

Exploratory, on the 600 calibration segments, no new flight. It wrote `S78_criteria.md` Section 16; it is not a result of the paper.

Rules: stop at a fixed distance; stop at k s^-p with s the standard deviation of the flyer's own wind estimate in the last 60 s (`wstd`). Everything is cross-fitted by day (half the days fit, the other half score), as the own bounds here.

| estimator : rule | W 20 mean m / lost | E2 / it | W 50 mean m / lost | E2 / it |
|---|---|---|---|---|
| **e2cm5, own bound** | 88.0 / 19 | 1 | 152.6 / 14 | 1 |
| e2cm5 : wstd | 87.6 / 16 | 1.004 [0.979, 1.031] | 153.1 / 22 | 0.997 [0.970, 1.024] |
| e2cm5 : fixed | 77.7 / 17 | 1.132 [1.106, 1.159] | 125.0 / 15 | 1.221 |
| e0cm5 : own | 76.2 / 15 | 1.155 | 120.5 / 18 | 1.267 |
| e0cm5 : wstd | 74.1 / 16 | 1.187 [1.164, 1.211] | 119.1 / 16 | 1.281 |
| e0cm5 : fixed | 73.5 / 19 | 1.197 | 116.3 / 17 | 1.312 |
| iaer1005 : own / wstd / fixed | 70.0 / 70.5 / 70.5 | 1.257 / 1.248 / 1.247 | 106.1 / 102.1 / 102.6 | 1.438 / 1.494 / 1.487 |
| vb5 : own / wstd / fixed | 70.1 / 70.9 / 70.9 | 1.256 / 1.240 / 1.241 | 107.6 / 105.0 / 104.4 | 1.419 / 1.453 / 1.461 |

1. **On E2's own estimator the simple wind rule stops as well as E2's own bound.** The paper must not claim the opposite.
2. **On an estimator that does not learn the wind no simple rule comes near E2.** The gain comes mainly from navigating better with the learned law, not from the stop rule.
3. Calibrated on the other wind sources, W 20 lost (asit / motus / wfip2, of 276 / 48 / 276): own bound 6 / 0 / 8, wind rule 11 / 2 / 1. W 50: 5 / 0 / 12 against 16 / 0 / 5. The own bound is more even at W 20; at W 50 both are uneven. Weak evidence.

Frozen parameters for S8: `S7_rivals.json` (all 600 segments, 17 lost allowed per rule).
