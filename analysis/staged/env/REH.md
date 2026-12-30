# REH stage 1: rehearsed outages set the stop. CHECK C1 FAIL, nothing judged yet
Rules: `REH_criteria.md` (commit 93be5d7, evaluator 560957b, both before the run). Run 52752362097 (commit 3d10053), 2026-12-30, 42 of 42 jobs ended well. Table: `REH_rows.csv.gz` (12,978 rows: 1885 rehearsal cuts x 6 filters, the 13 targets of the first 5 logs x 6 once more, and the cuts of targets outside the 287).

## 1. Evaluator, first run (verbatim)
```
C1 FAIL: 78 rows of 5 logs replayed again, NOT equal to the RF table
C2 PASS: no GNSS sample reached a filter after a cut
C3 PASS: 1885 of 1885 rehearsal cuts hold each of the 6 filters once; usable rehearsals per target 1 to 8, median 8, at least 3 in 100 %
C4 PASS: control, rehearsals of other vehicles: G = 0.939
CHECK FAIL: nothing judged
```
The gain G has not been computed or looked at by anyone.

## 2. How large the mismatch is
| column | rows that differ (of 78) | largest difference |
|---|---|---|
| `g20`, `g50` (stop times), `tout20`, `tout50` (exit times), `pre95`, `mag_sd`: **all the evaluator uses to judge** | **0** | 0 |
| `e20` | 15 | 0.012 m |
| `e40` | 32 | 0.017 m |
| `law_sig`, `law_T` (Crocoll only) | 3 / 1 | 3.3 m/s, 1.7 s in one row whose fit is flat (e40 differs by 2 mm) |

By filter: PX4 0 of 13 rows; the other five 7 to 10 of 13 each.

## 3. Cause
1. **Another processor type on the GitHub machine: reproduced.** Log 03a12fcc, cut 300.74 s, replayed here three times (Octave):
   the same processor kernel twice (OpenBLAS SkylakeX): every column identical; another kernel (Haswell): E2 off by 1 to 2 mm, IAE in the last digit of `nees40`, PX4 identical. This is the pattern of the GitHub table.
   Likely path: the drag fit (`e3_dragfit_sm.m`) stops when its cost changes by less than 1e-8, so round-off moves its answer slightly; every filter but PX4 uses that drag. The path itself was not isolated.
2. Rounded cut times: **ruled out.** Both runs read the same cuts, rounded to 0.01 s, from `RF_count.csv`.
3. Changed code: ruled out by the freeze check in every job.

The mistake is in C1, not in the flights: it asks for equality to 1e-9 m between runs on different machines. The same mistake was made and recorded on 2026-12-22 (C0, check M5) and was repeated here.

## 4. Status
STOP. Proposed, for the user to decide (a change after seeing C1 fail, before seeing any G):
- C1 asks that everything the evaluator judges with (`g20`, `g50`, `tout20`, `tout50`, `pre95`, `mag_sd`) is **identical**, and `e20`, `e40` within **0.05 m** (0.5 % of the 10 m tolerance);
- planted tests: 0.02 m passes, 0.10 m fails, one stop time moved by one epoch fails;
- the same table is then judged once. No new run; GO and STOP stay as written.
