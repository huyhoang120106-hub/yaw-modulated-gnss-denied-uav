# YC phase 1 result: FAIL (G-tail, G-honest, G-gain); G-drag and G-noloss-long PASS; 2026-12-01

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

## The remaining rules (`YC_eval_output.txt`; `dc_drag_e2c.csv` and `lh_features.csv` from the user's MATLAB)

The e2c rows of `lh_features.csv` carried one extra column (three holdout RMSEs). It was removed before reading, and `ap_export` now writes two.

| rule | result | detail |
|---|---|---|
| **G-drag** | **PASS** | median calibrated / true drag 0.98–0.99 at 5 and 8 m/s (E2 v2: about 0.5 at 5 m/s) |
| **G-noloss-long** | **PASS** | 10 of 12 |
| **G-gain** | **FAIL** | strong wind, E2 YC / E2 v2: 1.05 [0.91, 1.24] at W 100 and 1.08 [0.94, 1.24] at W 200 |

**Final: phase 1 FAILS** (G-tail, G-honest, G-gain). E2 v2 stays ours.

**Forms chosen:** M 126, L 22, Q 2 (the two Q are strong-wind flights 92759 and 92779, with drag about 0.24× the truth).

**Share of flights with both axes within 15 % at 5 m/s:** light 0.98, moderate 0.76, strong 0.68.

**Light wind**, E2 YC / E2 v2: 1.23 [1.08, 1.44] at W 100 and 1.21 [1.10, 1.37] at W 200.

## H1 refuted: the drag is now right in strong wind too, and the gain is still small

- **On the 32 strong-wind flights whose drag is within 15 %:**

  | W | E2 YC / E2 v2 | O-drag / E2 v2 (same flights) |
  |---|---|---|
  | 50 | 1.12 | 1.46 |
  | 100 | 1.12 | 2.06 |
  | 200 | 1.22 | 1.76 |

- On the other 18 flights: 0.91–1.02.
- **A right drag shape is not enough to get O-drag's gain.**

## What else differs between E2 YC and O-drag (hypotheses)

- **H-sig: the calibration's reported uncertainty.** O-drag sets the drag scale to 1 with the floor uncertainty (2 %). E2 YC's median sig_rel is 5.8 % in strong wind (E2 v2's: 2 %), a larger consider uncertainty that changes the gains. Check: E2 YC with the floor uncertainty, logged as a diagnosis.
- **H-mis: the mission.** O-drag flew the old mission. E2 YC flew the YC figure-eight (heading changes, wider loops), which may change the wind law it learns, the loop count and the entry time. Check: E2 v2 (old calibration) on the YC mission.
- **H-res:** within 15 % is still not exact. O-drag's law is the truth's own shape and coefficients.
