# AP criteria: how much can a learned safe-distance predictor buy? (development; no flight)

Written 2026-11-30, before the data are exported or read. The user agreed ("làm đi") to put AI where it can
solve a real limitation: **predicting how far the UAV can still fly safely**, strategy A (the navigation
filter stays the core; `decisions.md` 2026-11-30). Learning in Python (pinned in
`experiments/ml/requirements.txt`); the simulation and the filters stay in MATLAB.

## The question

On S3's 150 measured segments (final pass, NM mission), three things:
1. Does a learned predictor, using only what the flyer knows at the loss, fly ours **farther at the same safety** than ours' own bound and than one fixed distance?
2. Is the edge **ours**, i.e. larger than what the same predictor buys each competitor on its own features?
3. How far is it from the **perfect predictor** (D_pred = L\*, the ceiling of any predictor)?

## Data (`ap_export`, MATLAB, no flight → `results/env/ap_features.csv`)

**Rows.** One row per (segment, flyer), for E2 v2 (ours), the competitors E0 (PX4), IAE-R, IAE-R(s), VB, VB(s), and E2 (logged), from S3's and S3b's files.

**Features: only what that flyer knows at the final pass's loss** (its own estimates; no truth):
- its 95 % position bound at the entry;
- its drag-scale estimates;
- its drag calibration after the return (coefficients, relative uncertainty, fit residual) and its mean wind estimate over the calibration window, along / across the course;
- its accelerometer noise estimate and R, and its gust model (at the first loss);
- IAE / VB: their adapted noise (at the first loss);
- E2 / E2 v2: the wind law (σ, T, q, s_n) at the final entry.

Columns that are empty or constant for a flyer are dropped for that flyer. **The wind class, the vibration group and anything from the truth are never features** (class: reporting only).

**Labels:**
- L\*_W (W = 20, 50 m), as S3b;
- censored flag;
- each flyer's own-bound stop distance and danger with its bound scaled by c = 0.5:0.1:4 (SD's rule).

## Methods, per flyer and W

| method | what it is |
|---|---|
| **fixed** | one distance for all flights: the lower conformal 5 % quantile of the training L\* |
| **bound** | the flyer's own 95 % bound × c, c chosen on the training flights (largest mean safe distance with training danger ≤ 5 %): the calibrated own-bound stop |
| **ai_lgbm** (primary, fixed now) | LightGBM quantile regression (α = 0.05) of log L\* on the flyer's own features, **cross-conformalised** on the training flights (5 inner folds, the ⌈(n+1)(1−α)⌉-th out-of-fold score). Settings fixed in `ap_predict.py`, not tuned on the data |
| ai_linq, ai_gbr, ai_xgb, ai_gp (logged) | linear quantile regression, sklearn gradient boosting, XGBoost (quantile), Gaussian process (mean − 1.645 σ); the same conformal step |
| **perfect** | D_pred = L\*: the ceiling, not a method |

## Splits (no leakage)

- **By segment:** one segment = one measured wind record and one seed, and all flyers of a segment are in the same fold. **Never by time sample.**
- 5 folds, stratified by class; **10 repeats** with different shuffles. Each flight's result is the mean over repeats.

## Measures (per method)

With D_pred the stop distance (the prediction, or the own-bound stop):
- S = D_pred if D_pred < L\*, else 0 (danger); censored L\*: S = min(D_pred, L\*), no danger;
- mean safe distance;
- danger rate (= 1 − coverage);
- E_cal = mean |D_pred − L\*|, split into the over-optimistic part (D_pred > L\*) and the conservative part.

**Ratios.** Paired bootstrap over segments (2000, seed fixed) for the ratio of mean S:
- **help** = ours + AI / ours' better plain method (bound or fixed);
- **edge** = ours + AI / the best competitor's best method among fixed, bound and its own AI (the largest mean S of 15; this favours the competitors);
- perfect / ours + AI.

## Rules (fixed now)

- **R-safe:** ours + AI danger ≤ 8 % at both W (5 % plus the one-sided 95 % binomial allowance at n = 150).
- **R-help:** help ≥ 1.15 with the CI lower bound > 1, at both W.
- **R-edge:**
  - **decisive:** ≥ 2 with the CI lower bound > 1.5, at both W;
  - **clear:** ≥ 1.25 with the CI lower bound > 1, at both W.

- **R-edge-pub** (added 2026-11-30 before any data, after the user's question "the competitors do not use AI"): the same labels against the best competitor **as published**, i.e. without AI (best of fixed and own bound, 10 choices). Reported with R-edge.
  - It answers "our system against the competitors as they are".
  - R-edge (competitors also given the same AI) stays the strict test: it shows whether the gain is our method's or only the AI's, the first question a reviewer will ask. The decision below uses R-edge.

**Decision:**

| condition | decision |
|---|---|
| R-safe FAIL | STOP (hypotheses only) |
| R-help PASS and decisive | AI predictor with a decisive edge → S4 with it, on calibration / test segments |
| R-help PASS and clear | AI predictor with a clear edge → S4 with it |
| R-help PASS only | AI helps ours, no edge over the competitors' best |
| otherwise | AI does not add over the own bound / fixed distance → S4 with the own bound |

## What AP does not claim

- **Development segments** (seen in S3; ours chosen by S3b). Claims come from the calibration / test sets (S7, S8).
- **The E2 law features are what E2 adds.** Giving them to the competitors' predictor would be giving them our method. That the predictor gains from them is the point tested by R-edge.
- **One prediction at the loss.** An online predictor, updated during the pass, is a later step.

## Tests (before the data)

- `experiments/ml/test_ap_predict.py`, on a planted table where ours' L\* follows one feature: ours + AI safe and far ahead of its fixed distance, a competitor's AI not; R-safe and R-help PASS. **Passed** (2 repeats, LightGBM + linear).
- All five models also ran once on the planted table.
- `ap_export` ran in Octave on pilot files (S3b's pilot E2 / E2 v2, the speed pilot's VB(s)): rows and columns as defined.
