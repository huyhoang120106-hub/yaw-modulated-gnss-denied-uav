# YD result: why E2 YC gained little in strong wind (diagnosis)

Run: the user's MATLAB, 2026-12-01, `env_matlab_run('yd')` + `summaryyd` (150 dev segments × e2cf, e2oy). Evaluator
`experiments/ml/yd_eval.py`, rules in `YD_criteria.md` (fixed before the run). Output `YD_output.txt`.

## Verdict by the fixed rule: **SIG**

Strong wind, paired HL of L\* with 95 % CIs:

| | W 100 | W 200 | rule |
|---|---|---|---|
| e2cf / e2c | 1.35 [1.19, 1.58] | 1.34 [1.16, 1.56] | ≥ 1.10, CI lower > 1: met |
| e2cf / E2 v2 | 1.55 [1.30, 1.85] | 1.48 [1.27, 1.73] | ≥ 1.15, CI lower > 1: met |
| e2oy / E2 v2 | 1.18 [1.05, 1.42] | 1.24 [1.10, 1.41] | MISSION-HARM needs CI upper < 1: not met |
| O-drag / E2 v2 (reference) | 1.58 [1.29, 1.90] | 1.44 [1.22, 1.73] | |

Setting the calibrated drag's uncertainty to the 2 % floor (e2cf) brings E2 YC to the truth-drag oracle's level in
strong wind (and to or above it in light / moderate: W 200 1.27 / 1.20 vs O-drag 1.16 / 1.18).

## Truth check of the mechanism (after the verdict; not part of the rule)

YD_criteria's H-sig read "the calibration's own uncertainty (5.8 %) costs, against O-drag's 2 % floor". Its implied
cause, an **overstated** uncertainty, is **false** (`dc_drag_e2c.csv`, the same calibrations):

| class | claimed sig_rel (median) | true drag error, median \|e\| at 3 / 5 / 8 / 12 m/s | \|e\| ≤ claimed sig |
|---|---|---|---|
| light | 2.0 % | 2.3 / 2.4 / 1.9 / 2.4 % | 60 % |
| moderate | 3.6 % | 7.2 / 6.3 / 4.9 / 3.7 % | 33 % |
| strong | 5.8 % | 9.8 / 8.5 / 6.8 / 6.1 % | 47 % |

- The claim is, if anything, too small (a true 1-σ would cover 68 %). e2cf claims 2 % while its drag is off by 6–10 %
  (median) in strong wind, and still flies as far as the truth drag.
- e2cf's gain over e2c follows the **claimed** uncertainty (Spearman 0.51, p 2e-11), much less the true drag error
  (0.20, p 0.016).
- e2cf's own-bound danger is **lower**, not higher: 8.7–13.9 % against e2c's 13.9–30.4 % (W 20–200). The smaller
  claim makes the real error fall more than the bound.

**Reading (hypothesis H-con, untested):** the drag scale is a consider state (`keep = 0`: never updated, its variance
`sig_rel²` carried in P). Its variance, not the drag's actual error, is what costs: a larger consider variance makes the
filter discount the drag-aided information about the air-relative velocity, and that loss outweighs the actual drag
error of a few per cent. So in strong wind the drag error is no longer the limit; **how much uncertainty the filter is
told the drag has** is.

Side result: the YC mission does not harm the law in strong wind; with the old calibration it helps (e2oy / E2 v2
1.10–1.24 at W 50–200, CI lower > 1). H-mis rejected.

## Against all competitors (logged with LH's evaluator; not a decision)

`YD_lh_logged_output.txt` (115 segments common to all flyers). Smallest ratio over the five competitors:

| flyer | fair stop, W 100 | fair stop, W 200 | own bound (as shipped), W 100 | W 200 | own-bound danger W 100 / 200 (competitors) |
|---|---|---|---|---|---|
| E2 v2 | 0.94 [0.89, 1.00] | 1.12 [1.03, 1.20] | 1.39 [1.14, 1.70] | 1.69 [1.40, 2.08] | 35.7 / 30.4 % |
| E2 YC (e2c) | 0.78 [0.73, 0.84] | 0.99 [0.93, 1.05] | 1.44 [1.21, 1.72] | 1.58 [1.28, 1.99] | 27.8 / 30.4 % |
| **e2cf** | **1.16 [1.11, 1.22]** | **1.43 [1.34, 1.51]** | **1.78 [1.55, 2.08]** | **2.03 [1.71, 2.47]** | **13.9 / 13.9 %** (35.7–86.1 %) |
| O-drag (oracle) | 1.10 [1.06, 1.15] | 1.36 [1.29, 1.44] | 1.73 [1.48, 2.06] | 1.93 [1.62, 2.35] | 18.3 / 20.0 % |

- e2cf is the first variant to beat **every** competitor at W 100 and 200 by LH's rule (CI lower > 1), growing with the
  horizon; "decisive" (≥ 2, CI lower > 1.5) is not met under the fair stop. As shipped (own bound) it is ≥ 2.03× at
  W 200 with less than half the competitors' danger.
- **Not a result yet:** the 2 % floor is a single unsourced value (`NUMERIC:` in `e1g_params.m`), and e2cf was chosen
  after seeing YD. By CLAUDE.md it must become a sourced value, a state, or a reported range chosen on the calibration
  data, under criteria written before any run.

## Next (per YD_criteria: SIG → how the uncertainty enters; then phase-1 rules)

A pre-registered sweep of the drag-scale consider variance, σ_kd ∈ {1, 2, 4, 8 %, and the calibration's own}, on dev
segments: maps L\*, own-bound danger and NEES against σ_kd; tests H-con; gives the sensitivity range CLAUDE.md requires.
The value used for the frozen method is then chosen on calibration seeds (94001–94600), never on dev or test.
