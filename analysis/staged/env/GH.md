# Stage GH — result (criteria: `GH_criteria.md`, committed before the run)

Date 2026-12-05. Run: https://github.com/huyhoang120106-hub/yaw-modulated-gnss-denied-uav/actions/runs/47549788985
(`env_matlab_run('rnpre', part, 20)` on 20 jobs, then `env_matlab_run('summaryrnpre')`; MATLAB R2022b).
Tables fetched with `ci/gh_sim.sh fetch 47549788985 <dir>`; compared with the user's MATLAB tables
(`results/env/pre/`, sent by the user) by `python3 experiments/ml/csv_compare.py <runner dir> <user dir>`.

## Verdict: GH-ID FAIL (5 of 6 tables PASS)

| table | runner rows | user rows | result |
|---|---|---|---|
| lh_features_rn.csv | 150 | 780 | FAIL: rows differ (0 only in runner, 630 only in user) |
| lh_features_rnw.csv | 90 | 90 | PASS, 324 numeric columns, max relative difference 0 |
| lh_features_rnt05.csv | 60 | 60 | PASS, max relative difference 0 |
| lh_features_rnt2.csv | 60 | 60 | PASS, max relative difference 0 |
| lh_features_rnq.csv | 90 | 90 | PASS, max relative difference 0 |
| lh_features_rnqw.csv | 75 | 75 | PASS, max relative difference 0 |

By the rule, the runner's files are not mixed with the user's. STOP.

## Side facts (no verdict)

- All 20 fly jobs succeeded at the first attempt; no resume. 525 flight files (35 (table, flyer) cells x 15 seeds, 92651-92800; 10 flyer names); recomputed independently by Kiểm định (nv-kiem-so), all numbers match.
- Wall time per flight (`ci_flights.csv`): median 75 s, mean 84 s, max 168 s; total 12.2 h of flying.
- On the 150 rows the two rn tables share: 324 numeric columns, same NaN pattern, max relative difference 0;
  text columns cls, vib identical.
- The user's rn table has more seeds for 5 flyers: e0p 150, iaer 147, iaert 150, vb 149, vbt 109 (15 for the
  other 5 flyers, as on the runner).

## Hypotheses (not tested, nothing fixed)

1. The user's `results/env/` held extra `r4*` flight files from the full RN run (started on their machine before
   it was put on hold). `summaryrnpre` calls `ap_export([], ..., 'entry', 'r4')`, which loops over all 150 seeds
   of `s3_cells` and reads every `r4_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat` present (`experiments/p2/ap_export.m`
   lines 64-70, "read where present"), so the user's interim rn table took in those flights; the runner had only
   the 525 interim flights. The seed counts above (up to 150 = all seeds, for some flyers) fit this.
2. Less likely: a different `rn_pre_seeds` on the user's side. Against it: the other 5 tables agree row for row.

## What would settle it (user's decision; not done)

- The user lists the `r4*` files in their `results/env/` (or reruns `summaryrnpre` in a folder holding only the
  525 interim flights) and sends the new rn table; the same committed rule is then applied to it, unchanged.
