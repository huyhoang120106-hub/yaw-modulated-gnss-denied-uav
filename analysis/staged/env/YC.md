# YC phase 1 result: FAIL (G-tail, G-honest); 2026-12-01 (G-drag, G-gain, G-noloss-long pending the two CSVs)

- Criteria: `YC_criteria.md` (before any flight). Run: the user's MATLAB, 150 flights. Output: `YC_output.txt`.
- **Verdict so far:**

  | rule | result |
  |---|---|
  | G-tail | **FAIL** |
  | G-honest | **FAIL** (1 of 3) |
  | G-noloss (W 20 / 50) | PASS (5 of 6) |
  | G-drag, G-gain, G-noloss-long | need `dc_drag_e2c.csv` and `lh_features.csv` |

- **Phase 1 FAILS by its rules**, so E2 v2 stays ours. Hypotheses only.

## Verified (YC_output.txt)

**Light wind: a large gain.**
- Median L\*: 116 / 240 m against E2 v2's 98 / 192.
- E2 YC / E2 v2: 1.07 [0.97, 1.27] (W 20), 1.17 [1.04, 1.32] (W 50).
- E2 YC / best competitor: **1.29 [1.10, 1.63]** (W 20), **1.69 [1.41, 2.09]** (W 50).
- The tail is better: 5 % quantile 58 / 124 m against 49 / 108.
- But ρ(60) is 0.65: under-confident, just below 0.67.

**Moderate wind: no change** on the median (0.99 / 1.01). The W 50 tail is worse: 62 against 91 m.

**Strong wind: no gain** (0.94 / 1.04), and the tail is not better (30 / 58 against 32 / 58 m). This is where O-drag had shown 1.31–1.58.

**On TD's worst segments:** the 10 s drift rate fell from 1.11 to 0.78 m/s, and the median L\* at W 50 rose from 77 to 99 m.

## Hypotheses (to check with the two CSVs)

- **H1:** in strong wind the calibration is still wrong. Even with the heading changes, the airspeed band stays one-sided and narrow (8–17 m/s). Check: `dc_drag_e2c.csv` per class.
- **H2:** the YC mission changes the flight before the final pass (heading changes, wider loops, maybe a different loop count by the settling rule), so the final pass may meet another part of the wind record than E2 v2's. The pairing with S3's flyers is then weaker. Check: loop count and entry time, E2 YC against E2 v2.
- **H3:** in moderate wind the W 50 tail fell, from a few flights where the new fit went wrong. Check: those flights' calibrated / true drag.
