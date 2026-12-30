# AP result: the learned safe-distance predictor does not add enough (by the fixed rules); 2026-11-30

- Criteria: `AP_criteria.md` (b72cb72, R-edge-pub added in d00b0a4, both before the data).
- Data: `ap_features.csv` from the user's MATLAB (1012 rows). **115 segments** have E2 v2 and all five competitors (E0 (PX4) entered the final pass on 119 of 150).
- Output: `AP_output.txt` (10 repeats × 5 folds by segment, 25 min).

## Verdict

| rule | W 20 | W 50 | result |
|---|---|---|---|
| R-safe: E2 v2 + AI danger ≤ 8 % | 3.7 % | 4.0 % | PASS |
| R-help: E2 v2 + AI / its best plain method ≥ 1.15, CI lower > 1 | 1.09 [1.06, 1.13] (fixed) | 1.12 [1.07, 1.16] (bound) | **FAIL** |
| R-edge: / best competitor (any method, AI included) | 0.87 [0.84, 0.91] (VB + AI) | 0.93 [0.89, 0.97] (VB + AI) | none |
| R-edge-pub: / best competitor as published (no AI) | 0.90 [0.86, 0.94] (VB(s), fixed) | 0.96 [0.91, 1.01] (VB(s), fixed) | none |

**AP decision: AI does not add over the own bound / fixed distance.** STOP; hypotheses only.

## What the numbers say (from `AP_output.txt` and the CSV)

- **The AI helps every flyer a little, ours slightly more.**
  - E2 v2: +9 % / +12 %.
  - VB: +3 % / +4 %.
  - IAE-R: +4 % / −4 %.
  - The interaction exists but is small.
- **At a 95 % guarantee every flyer is far below the perfect predictor.**
  - Perfect / E2 v2 + AI: 2.70 (W 20) and 2.97 (W 50).
  - The guarantee is set by the worst ~5 % of flights, as in CS (2026-11-17).
- **E2 v2 has the best typical flight but not the best worst flights** (115 common segments):

  | quantity | E2 v2 | VB(s) |
  |---|---|---|
  | median L\*, W 20 / W 50 [m] | 85 / 152 | 73 / 120 |
  | 5 % quantile of L\*, W 20 / W 50 [m] | 41 / 70 | 46 / 82 |

  - Paired: E2 v2 is below half of VB(s)'s L\* on 1.7 % / 2.6 % of segments, and VB(s) below half of E2 v2's on 9.6 % / 20.9 %.
  - A guaranteed distance uses the 5 % quantile, so E2 v2's wider spread costs it there.
- **The logged linear quantile model extrapolates badly** (D_pred overflow for E0, VB, IAE-R(s): E_cal values of 10^3–10^111 m). It is logged only and does not enter any rule; noted, not fixed.

## Hypotheses (not tested)

- **H1: E2 v2's lowest flights are the strong-wind ones where it is overconfident** (ρ(60) about 3, S3b), and its law there lets the error grow faster than it believes.
  - Check: E2 v2's 5 % quantile and its ρ per class, on the CSV and S3b's files; which segments are E2 v2's lowest, and what the law was there.
- **H2: no feature known at the loss carries the tail; the post-loss wind does** (CS; WS 1–5 % predictable).
  - Check: the AI's gain is ≤ 12 % for every flyer and every model here; OB's O-full / O-init will say how much of the error is the post-loss wind.
- **H3: the 35 segments without E0 are not random** (E0 failed to enter there), so the 115 may be easier or harder than the 150.
  - Check: the same table without E0 (150 segments), logged.
