# KS criteria: the claimed drag uncertainty, swept

Written 2026-12-01, after YD (`YD.md`) and before any KS flight beyond a mechanics pilot. The user: "làm đi".

## Why

YD's verdict was SIG, and its truth check found:
- with a claimed 2 % (e2cf), E2 YC flies as far as the truth-drag oracle, although its drag is off by 6–10 % (median) in strong wind;
- the gain follows the **claimed** uncertainty (Spearman 0.51), not the true drag error (0.20).

**H-con:** the drag scale is a consider state, never updated, with its variance `sig_rel²` carried in P. That variance, more than the drag's actual error, is what costs.

The 2 % is a single unsourced value chosen after seeing YD. CLAUDE.md requires a sourced value, a state, or a reported range. This sweep tests H-con and gives the range.

## Flyers

All use the same calibrated drag (E2 YC's whole-series fit, YC mission). Only the claimed relative uncertainty differs.

| flyer | claimed sig_rel | status |
|---|---|---|
| e2k1 | 1 % | new (`cal_sig_set` 0.01) |
| e2cf | 2 % | flown in YD |
| e2k4 | 4 % | new |
| e2k8 | 8 % | new |
| e2c | the calibration's own (median 2.0 / 3.6 / 5.8 % light / moderate / strong) | flown in YC |

- `s3_cells('ks')`, `ks_jobs`; `env_matlab_run('ks')`: S3's 150 dev segments × 3 = **450 flights**, about 11 h.
- Then `env_matlab_run('summaryks')`: it re-exports `lh_features.csv` with the new `nees60` column, for all flyers.
- Evaluator: `python experiments/ml/ks_eval.py`.

## Rules (fixed now)

| label | condition |
|---|---|
| **H-con** | strong wind, W 100 **and** 200: e2k4 / e2k8 and e2cf / e2k4 (paired HL of L\*) both with CI lower > 1. The gain rises as the claim falls 8 → 4 → 2 %, with the same drag. |
| **TURN** | strong wind, e2k1 / e2cf at W 100 and 200. CI upper < 1 at both: "turns above 1 %". CI lower > 1 at both: "still rising at 1 %". Otherwise: "plateau 1–2 %". |
| **SAFE(claim)** | fair-stop danger ≤ 8 % at every W (LH's "safe") |
| **SHIPPED(claim)** | own-bound danger ≤ 10 % and below every competitor's, at every W (LH's "safer as shipped") |
| **HONEST(claim)** | ρ(60) in [0.67, 1.5] in ≥ 2 of the 3 classes (V3's G-honest) |
| **ALL(claim)** | beats every competitor at W 100 and 200 (LH: fair ratio CI lower > 1) |

**Admissible** = SAFE and ALL.

**Decision:**
1. H-con and at least one admissible claim:
   - the claim becomes a `RANGE:` parameter over the admissible grid values;
   - the frozen method's value is picked on **calibration seeds** (94001–94600) at S7: the largest fair safe distance at W 200 among the SAFE claims;
   - dev and test are never used to pick it;
   - SHIPPED and HONEST are reported per claim.
2. H-con false: STOP. The claimed variance does not explain YD. Hypotheses only, to the user.
3. No admissible claim: STOP, to the user.

**TURN** is reported. "Still rising at 1 %" means the grid must extend below 1 % before S7. That would be a new pre-registered sweep, not a change to this one.

**Logged:**
- every paired ratio per class and W;
- ρ(60) and danger per claim;
- the competitor with the smallest ratio.

## Not claimed from KS

- No value is chosen here.
- KS is dev data and a diagnosis plus sensitivity range, not a result.

## Pilot

One Octave flight of e2k1 (seed 92781), mechanics only:
- the claim is applied (`e1cal.sig_rel` = 0.01);
- the export writes `nees60`.

The evaluator was dry-run on a planted file: e2cf rows copied as the three claims, with L\* scaled 1.0 / 0.9 / 0.8. It returned H-con true and TURN "plateau", as planted.

## Pilot result (Octave, 2026-12-01; seed 92781; mechanics only)

- e2k1 entered the final pass; whole-series fit, form M, three holdout RMSEs; `sig_rel` = [0.01 0.01] (the claim applied).
- `ap_export` wrote 327 columns, header and row matching, with `nees60` last (8.23 on this flight).
- Run time 867 s. No errors.
