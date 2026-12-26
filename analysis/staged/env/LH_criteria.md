# LH criteria: does E2 v2 beat EVERY competitor on longer horizons? (development; no flight)

Written 2026-11-30 before the long-horizon numbers are exported or read.

**User:** "phải thắng các bộ điều khiển, ko phải 1 cái".

## Why

- **Honesty gap grows with time** (S3b): at 60 s, ρ is 1.06–1.24 for E2 v2 against 1.33–5.31 for the adaptive filters (light / moderate); at 120 s VB's ρ reaches 23.
- **L\* ratio over the best competitor grows from W 20 to W 50** (1.10–1.21 → 1.17–1.47).
- For a straight flight over an empty area, wider corridors and longer flights are the real case. W 20 and 50 have been read before; W 100 and 200 have not.

## Data

`ap_export(od, 'results/env/lh_features.csv', [20 50 100 200])`, i.e. `env_matlab_run('lhexport')`, on S3's and S3b's files. The logged pass is 300 s, and errors are logged to 1000 m.

## Methods per flyer and W (`experiments/ml/lh_eval.py`)

| method | what it is |
|---|---|
| **own** | its own 95 % bound as it comes (c = 1): the flyer as published |
| **cal** | its bound × c, with c chosen on training segments (largest mean safe distance at training danger ≤ 5 %) |
| **fixed** | the lower conformal 5 % quantile of the training L\* |

- **"Fair"** = the better of cal and fixed, per flyer and W.
- Splits by segment (5 folds stratified by class × 10 repeats), as AP.
- Ratios: E2 v2 / **each** competitor, paired bootstrap; the rules use the **smallest**.

## Rules (fixed now; every W reported, none chosen after the fact)

Labels per W:

| label | condition |
|---|---|
| **safe** | E2 v2's fair danger ≤ 8 % |
| **all** | the smallest fair ratio has its CI lower bound > 1 (beats every competitor) |
| **decisive** | the smallest fair ratio ≥ 2 with its CI lower bound > 1.5 |
| **safer as shipped** | E2 v2's own-bound danger ≤ 10 % and below every competitor's |

**grow:** the CI lower bound at W 200 is above the point ratio at W 20.

**Decision** (the first condition that holds):

| condition | decision |
|---|---|
| safe at every W, decisive at 200, all at 100, and grow | **DECISIVE on long horizons over every competitor** |
| safe at every W, all at 100 and 200, and grow | beats every competitor, growing with the horizon, not decisive |
| not safe at some W | STOP |
| otherwise | no long-horizon edge over every competitor |

## Not claimed

- Development segments only.
- E0 is PX4-style, not EKF2 (`EK_audit.md`).

## Tests

`lh_eval.py` was run on the planted table of `test_ap_predict.py` (W 100 / 200 added): it runs, and prints every W and the labels.
