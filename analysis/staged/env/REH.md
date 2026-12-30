# REH stage 1: rehearsed outages set the stop. **STOP** (G = 1.076, 1.15 needed)
Rules: `REH_criteria.md` (commit 93be5d7, evaluator 560957b, both before the run; check C1 amended at e774ea8 after it failed and before any G was computed, Section 9 there). Run 52752362097 (commit 3d10053), 2026-12-30, 42 of 42 jobs ended well. Table: `REH_rows.csv.gz` (12,978 rows: 1885 rehearsal cuts x 6 filters, the 13 targets of the first 5 logs x 6 once more, and the cuts of targets outside the 287).

## 1. Evaluator, first run (verbatim)
```
C1 FAIL: 78 rows of 5 logs replayed again, NOT equal to the RF table
C2 PASS: no GNSS sample reached a filter after a cut
C3 PASS: 1885 of 1885 rehearsal cuts hold each of the 6 filters once; usable rehearsals per target 1 to 8, median 8, at least 3 in 100 %
C4 PASS: control, rehearsals of other vehicles: G = 0.939
CHECK FAIL: nothing judged
```
At this point the gain G had not been computed or looked at by anyone.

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

## 4. Status at that point
STOP. Proposed, for the user to decide (a change after seeing C1 fail, before seeing any G):
- C1 asks that everything the evaluator judges with (`g20`, `g50`, `tout20`, `tout50`, `pre95`, `mag_sd`) is **identical**, and `e20`, `e40` within **0.05 m** (0.5 % of the 10 m tolerance);
- planted tests: 0.02 m passes, 0.10 m fails, one stop time moved by one epoch fails;
- the same table is then judged once. No new run; GO and STOP stay as written.

## 5. Second evaluation, same table, C1 as amended (user: "Sửa C1 rồi chấm"; commit e774ea8; verbatim)
```
C1 PASS: 78 rows of 5 logs replayed again: g20, g50, tout20, tout50, pre95, mag_sd identical, position error within 0.017 m
C2 PASS: no GNSS sample reached a filter after a cut
C3 PASS: 1885 of 1885 rehearsal cuts hold each of the 6 filters once; usable rehearsals per target 1 to 8, median 8, at least 3 in 100 %
C4 PASS: control, rehearsals of other vehicles: G = 0.939
MEASURE E2, +-10 m, 287 outages, 103 vehicles: mean safe time 11.2 s with one scale, 12.1 s with rehearsals, G = 1.076 [1.019, 1.152]
SAFETY out of sample (3 % allowed): one scale 2.6 % lost, 10.9 s; rehearsals 2.8 % lost, 11.8 s
READING (REH_criteria.md Section 6): STOP: rehearsals are no main contribution
-- beside it, no reading --
+-10 m E2          : G = 1.076 [1.019, 1.152]; 12.1 s; out of sample 2.8 % lost, 11.8 s (one scale 2.6 %, 10.9 s); rank correlation 0.43; really inside 25.8 s
+-10 m constant law: G = 1.125 [1.031, 1.192]; 12.1 s; out of sample 3.0 % lost, 12.0 s (one scale 2.8 %, 10.7 s); rank correlation 0.50; really inside 25.6 s
+-10 m IAE         : G = 1.114 [1.069, 1.169]; 11.3 s; out of sample 3.0 % lost, 11.0 s (one scale 2.6 %, 10.0 s); rank correlation 0.44; really inside 21.4 s
+-10 m VB          : G = 1.141 [1.094, 1.194]; 11.6 s; out of sample 3.0 % lost, 11.5 s (one scale 3.0 %, 9.9 s); rank correlation 0.50; really inside 22.4 s
+-10 m PX4         : G = 1.213 [1.128, 1.305]; 10.8 s; out of sample 2.9 % lost, 10.7 s (one scale 3.1 %, 8.8 s); rank correlation 0.62; really inside 21.3 s
+-10 m Crocoll     : G = 1.108 [1.036, 1.163]; 11.4 s; out of sample 3.0 % lost, 11.2 s (one scale 2.8 %, 10.2 s); rank correlation 0.49; really inside 23.8 s
+-10 m E2 / constant law, both with rehearsals: 0.996 [0.935, 1.072]
+-10 m E2 / IAE, both with rehearsals: 1.074 [1.000, 1.145]
+-10 m E2 / VB, both with rehearsals: 1.044 [0.969, 1.127]
+-10 m E2 / PX4, both with rehearsals: 1.114 [1.015, 1.230]
+-10 m E2 / Crocoll, both with rehearsals: 1.061 [0.995, 1.150]
+-10 m E2, only the last 1: G = 1.093 [1.034, 1.149]
+-10 m E2, only the last 2: G = 1.085 [1.023, 1.165]
+-10 m E2, only the last 4: G = 1.073 [1.016, 1.147]
+-10 m E2, other flight of the vehicle (83 targets): G = 1.025 [0.931, 1.082]
+-10 m E2, own flight, same targets (83 targets): G = 1.048 [0.923, 1.181]
+-10 m E2, stop after a time from the rehearsals, no covariance: / one scale 0.995 [0.936, 1.088]
+-25 m E2          : G = 1.023 [0.926, 1.124]; 18.5 s; out of sample 3.0 % lost, 18.1 s (one scale 2.8 %, 17.9 s); rank correlation 0.34; really inside 41.2 s
+-25 m constant law: G = 1.135 [1.028, 1.231]; 19.5 s; out of sample 2.9 % lost, 18.8 s (one scale 2.8 %, 17.0 s); rank correlation 0.52; really inside 40.7 s
+-25 m IAE         : G = 1.091 [1.048, 1.154]; 16.9 s; out of sample 2.9 % lost, 16.6 s (one scale 2.9 %, 15.3 s); rank correlation 0.41; really inside 32.9 s
+-25 m VB          : G = 1.113 [1.058, 1.178]; 17.4 s; out of sample 3.0 % lost, 17.1 s (one scale 3.0 %, 15.4 s); rank correlation 0.42; really inside 34.3 s
+-25 m PX4         : G = 1.182 [1.107, 1.268]; 16.3 s; out of sample 2.9 % lost, 16.2 s (one scale 2.5 %, 13.4 s); rank correlation 0.61; really inside 30.8 s
+-25 m Crocoll     : G = 1.084 [0.989, 1.195]; 17.0 s; out of sample 3.2 % lost, 16.8 s (one scale 3.0 %, 15.1 s); rank correlation 0.43; really inside 36.8 s
+-25 m E2 / constant law, both with rehearsals: 0.948 [0.865, 1.066]
+-25 m E2 / IAE, both with rehearsals: 1.092 [0.996, 1.188]
+-25 m E2 / VB, both with rehearsals: 1.060 [0.968, 1.157]
+-25 m E2 / PX4, both with rehearsals: 1.135 [0.995, 1.272]
+-25 m E2 / Crocoll, both with rehearsals: 1.089 [1.000, 1.201]
+-25 m E2, only the last 1: G = 1.048 [0.966, 1.136]
+-25 m E2, only the last 2: G = 1.062 [0.964, 1.140]
+-25 m E2, only the last 4: G = 1.036 [0.941, 1.129]
+-25 m E2, other flight of the vehicle (83 targets): G = 0.809 [0.644, 1.062]
+-25 m E2, own flight, same targets (83 targets): G = 0.951 [0.753, 1.244]
+-25 m E2, stop after a time from the rehearsals, no covariance: / one scale 1.108 [1.039, 1.168]
```

## 6. Reading
| | needed | found | |
|---|---|---|---|
| G, E2, +-10 m | >= 1.15 | 1.076 | **not met** |
| lower bound of G | > 1.00 | 1.019 | met |
| lost out of sample | <= 5 % | 2.8 % | met |

**STOP.** Rehearsals lengthen the safe time of E2 from 11.2 s to 12.1 s. That is a real but small gain on the development half; a blind test with about 100 vehicles could not show it. By Section 6 of the rules: no stage 2, no new log, rehearsals are no main contribution, the paper is written with what there is.

## 7. Checked separately
G recomputed with other code (plain loops, nothing imported from the evaluator): all 12 values (6 filters, +-10 m and +-25 m) agree to three decimals.

## 8. Result debate
- **For:** at +-10 m all six filters gain (1.076 to 1.213, every lower bound above 1), at no higher loss out of sample. The control with other vehicles' rehearsals gives 0.939, so the information is the flight's own.
- **Against:** E2, the filter of the paper, gains least; PX4, whose own bound is the worst, gains most. Rehearsals mainly repair a poor self-report. The exploration had promised 1.12 with 1 or 2 rehearsals (80 vehicles); with up to 8 it is 1.08 on 103 vehicles, and one rehearsal does as well as eight (1.093, intervals overlap). More practice does not bring more.
- **Method:** rehearsals of one flight overlap in time and share the tilt and wind of the moment; that the correlation stays at 0.43 with up to eight of them suggests that much of the rest is luck of the single outage and cannot be learned beforehand. (Reading, not a test.)
- **Use:** may be reported as a side result on the development half, marked as such. Not in the title, not among the contributions.

