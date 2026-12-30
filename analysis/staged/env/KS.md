# KS result: the claimed drag uncertainty, swept

Run: the user's MATLAB, 2026-12-01 to 02, `env_matlab_run('ks')` + `summaryks` (e2k1, e2k4, e2k8 × 150 dev segments;
e2cf from YD, e2c from YC). Evaluator `experiments/ml/ks_eval.py`, rules in `KS_criteria.md` (fixed before the run).
Output `KS_output.txt`; LH comparison of e2k1 (logged) `KS_lh_logged_output.txt`.

## Verdict by the fixed rules

- **H-con: CONFIRMED.** Strong wind, same calibrated drag. W 100 / 200:
  - e2k4 / e2k8 1.35 [1.25, 1.47] / 1.37 [1.26, 1.50];
  - e2cf / e2k4 1.21 [1.11, 1.32] / 1.23 [1.15, 1.33].
  - The same direction holds in every class and at every W.
- **TURN: "still rising at 1 %".** Strong wind, e2k1 / e2cf 1.10 [1.05, 1.16] at W 100 and 1.11 [1.05, 1.19] at W 200.
  - By the rule, the grid must extend below 1 % before S7, in a new pre-registered sweep.
- **Admissible (SAFE and ALL): 1 % and 2 %.** The decision is a RANGE over [1 %, 2 %], with the value picked on calibration seeds at S7. Given TURN, that range is provisional until the extension.

| claim | ρ(60) light / mod / strong | own-bound danger W 20/50/100/200 % | fair ratio vs weakest-ratio competitor, W 100 / 200 | SAFE | SHIPPED | HONEST | ALL |
|---|---|---|---|---|---|---|---|
| 1 % | 0.46 / 0.59 / 0.78 | 7.0 / 6.1 / 10.4 / 8.7 | **1.53 [1.44, 1.63] / 1.82 [1.68, 1.97]** | yes | no (10.4 % at W 100) | no (under-confident) | yes |
| 2 % | 0.56 / 0.80 / 1.16 | 8.7 / 13.0 / 13.9 / 13.9 | 1.16 [1.11, 1.22] / 1.43 [1.34, 1.51] | yes | no | yes | yes |
| 4 % | 1.00 / 1.15 / 1.84 | 13.0 / 16.5 / 22.6 / 28.7 | 0.79 / 0.98 | yes | no | yes | no |
| 8 % | 2.81 / 2.67 / 5.55 | 27.8 / 41.7 / 45.2 / 50.4 | 0.66 / 0.79 | yes | no | no | no |
| own | 0.65 / 1.29 / 2.72 | 13.9 / 23.5 / 27.8 / 30.4 | 0.78 / 0.99 | yes | no | no | no |

## e2k1 (1 %) against every competitor (logged, LH's evaluator; 115 segments)

| W | median L\* [m] | fair stop, smallest ratio | own bound, smallest ratio | own-bound danger: ours vs competitors |
|---|---|---|---|---|
| 20 | 90 | 0.95 [0.91, 0.99] (VB(s)) | 1.05 [1.00, 1.10] | 7.0 % vs 4.3–65.2 % |
| 50 | 236 | 1.35 [1.27, 1.43] | 1.46 [1.34, 1.60] | 6.1 % vs 19.1–81.7 % |
| 100 | 433 | **1.53 [1.44, 1.63]** | **1.85 [1.61, 2.17]** | 10.4 % vs 35.7–85.2 % |
| 200 | 768 | **1.82 [1.68, 1.97]** | **2.17 [1.85, 2.64]** | 8.7 % vs 48.7–86.1 % |

- LH labels: beats ALL at W 50, 100, 200. Safer as shipped than all at W 50 and 200. Not "decisive" (needs ≥ 2 with CI lower > 1.5).
- Against E0 (PX4-style): fair 3.26–4.09×, own 2.58–7.60×.
- **Not a result yet:** dev data, 2D; the value is not picked (S7).

## Anomaly (hypotheses only, no fix)

A Schmidt consider filter whose claimed variance covers the true error should become *more* conservative as the claim grows. Here the opposite happens: ρ(60) rises from 0.78 (1 %) to 5.55 (8 %) in strong wind, and the own-bound danger rises from 8.7 % to 50.4 % (W 200). The true drag error is 6–10 % (YD). So at the 8 % claim the claim covers it, and the filter is still 5× over-confident.

- **H-lin:** EKF linearisation. The drag measurement and the velocity dynamics are products of the drag scale and the air velocity (`wps_ekf_step_aug`: Phi(3:4, 22:23), H(1:2, 22:23)). With a large P on the scale, the neglected second-order terms (δkd·δv) dominate and the covariance under-states the error.
- **H-imp:** an implementation effect in how the consider rows interact with the noise adaptation or the E2 wind law, not seen yet.

A diagnostic separates these: the truth-drag oracle (O-drag) flown with claims 1 % and 8 %.
- If ρ still rises sharply with the claim at zero drag error, the effect belongs to the filter's handling of the claimed variance (H-lin / H-imp), not to the drag error.
- Either way, the paper must state the mechanism by what this diagnostic shows. "Honest uncertainty costs" is not established.

## What AI #1 could add (logged)

Ceiling of a perfect per-flight chooser among the five claims, against fixed 1 %:
- mean L\*: +6.9 % (W 100) and +5.7 % (W 200);
- median: +0 %;
- 1 % is the best claim on 96 / 94 of 150 segments.

So a per-flight choice within this grid can add at most about 6 %. AI #1 as designed cannot be an indispensable part. Its value, if any, depends on the region below 1 %.

## Next

1. **KS2** (pre-registered, required by TURN): claims 0.5 %, 0.25 % and 0 (drag treated as exact).
2. **Diagnostic in the same run:** O-drag with claims 1 % and 8 %.
3. Then fix the range, revisit AI #1 with the full grid, and freeze.
