# S7 / S8 wind inventory (S6_criteria.md section 5, item 1) - counting only

Date 2026-12-14. Nothing downloaded, no segment built, no raw wind sample opened (test days included). Every number
below comes from the three day lists and the file names on disk; the lists carry the class share per 10/15/20-min window
(`frac_light|moderate|strong`), not per 1600 s segment.
Script (scratch, not committed): the counting code is the ~40 lines in the Method section; rerun = `python3` over
`data/{motus,wfip2,asit}_days.csv` with the rule below.

## 1. Raw files on disk (a)

| source | raw 20 Hz on disk | note |
|---|---|---|
| MoTUS | none (`find` over the machine: no `motus*.csv`, no `*.mat` wind bank; `results/` absent) | fetched by `experiments/p1/motus_fetch.py` only when needed |
| WFIP2 | none (only `data/wfip2/sample/`: b0 EddyPro summaries of 4 days, 20160215-18, no `.dat`) | `README_wind.md` R9 plan = 16 calibration days (list printed by `wfip2_fetch.py plan`), none fetched here |
| ASIT | none (5.8 GB Zenodo tar not present) | |

Segments buildable from files on disk today: **0** for every source x class x split. (A data branch `data-wfip2` is named in
`README_wind.md`; not checked, no fetch allowed: **chưa kiểm**.)

## 2. Method

- Segments per day `k = floor(n_day / 32000)` (`wd_segments.py:64-72`, SEG_S 1600 s x 20 Hz, non-overlapping, random starts).
  Day length: WFIP2 `n_15min*900 s`, ASIT `n_20min*1200 s`, both from the day list; MoTUS has no length column
  (**chưa có số**): upper bound 54 (full day = 86400/1600). A full day gives 54.
- Segment class = `cls(u_mean_20m)` of the segment (P1 rule R1 at 20 m, `wind_classify.py`: edges 5.5 and 10.8 m/s at 10 m x 2^0.2).
  The true segment class needs the segment's wind: **chưa có số** for any day. GIẢ THUYẾT used for the table: segments of class c on a
  day ~ `k * frac_c` (day-list share of windows in class c; 1600 s means vs 10-20 min windows differ a little).
- The estimates are before the quality filter (`ok`: valid >= 99 %, gap <= 1 s), before WQC (`wind_qc.py`) and before the flyability
  rule of `s3_select.py` (|v_course - mean wind| <= 14.7 m/s, which removed strong segments at S3). Real counts are lower: **chưa có số**.
- Split = column `split` (`calibration/dev` = S7 pool; `test` = S8 pool). "short"/"unused" days dropped. MoTUS calibration = 53
  `calibration/dev` + 3 `calibration (frozen v1)` = 56 rows (S6 section 5 lists 53; the 3 frozen-v1 days are extra and may be excluded: Research decides).

## 3. Days (from the day lists)

| source | split | light | moderate | strong | total |
|---|---|---|---|---|---|
| MoTUS | cal | 56 (53+3) | 0 | 0 | 56 |
| MoTUS | test | 6 | 0 | 0 | 6 |
| WFIP2 | cal | 103 | 51 | 5 | 159 |
| WFIP2 | test | 103 | 50 | 4 | 157 |
| ASIT | cal | 19 | 33 | 8 | 60 |
| ASIT | test | 19 | 32 | 8 | 59 |

(day class = class of the day's median window.)

## 4. Segments (b): all days fetched

Upper bound `sum k` (class-free) and GIẢ THUYẾT estimate by segment class (`sum k*frac_c`, rounded). Test numbers use only the day list
(`frac`, `n_*` columns), no wind samples.

| source | split | k total | est light | est moderate | est strong |
|---|---|---|---|---|---|
| MoTUS | cal | 3024 | 2999 | 25 | 0 |
| MoTUS | test | 324 | 324 | 0 | 0 |
| WFIP2 | cal | 8427 | 5151 | 2722 | 549 |
| WFIP2 | test | 8334 | 5051 | 2813 | 469 |
| ASIT | cal | 3240 | 1158 | 1520 | 559 |
| ASIT | test | 3186 | 1127 | 1538 | 521 |
| all | cal | 14691 | 9308 | 4267 | 1108 |
| all | test | 11844 | 6502 | 4350 | 989 |

(a) from raw on disk: all cells 0 (section 1). Strong is the scarce class: strong test supply ~989 est (WFIP2 469 on 4 strong days, ASIT 521 on 8)
and only 17 ASIT + 15 WFIP2 test days with >= 10 est strong segments; MoTUS has no moderate or strong at all.

## 5. Days needed for 200 segments per class (S7 cal seeds 94001-94600, S8 test 93201-93800)

Formula: days >= 200 / (mean yield per day), yield per day = `k*frac_c`. Two readings:
- best case (take the highest-yield days of the class): cal light/moderate/strong 4/4/4, test 4/4/5 days;
- typical (mean yield over days of that day class, est): cal light 46.8 -> 5 days, moderate 35.0 -> 6, strong 37.2 -> 6;
  test light 43.5 -> 5, moderate 36.6 -> 6, strong 38.8 -> 6.
These are floors from supply only. The binding rule is the proposal Q3 (S6 section 5 item 5): >= 40 distinct days per set. With 600 segments
that is <= 15 segments per day on average, so ~40 days (more if a class is thin), and the supply table above is ample for it on light and
moderate (days with >= 10 est segments, cal / test: light WFIP2 133/132, ASIT 36/34, MoTUS 56/6; moderate WFIP2 99/96, ASIT 47/48). Strong: cal 21 WFIP2 + 18 ASIT = 39 days,
test 15 + 17 = 32 days with >= 10 est segments: **a 40-distinct-day rule is met for strong only by also taking days with < 10 strong segments**
(cal 51+28 = 79 days with >= 1 est; test 45+26 = 71). The real day count after QC and flyability: **chưa có số**.

Fetch order if building: S7 needs raw only for cal days (WFIP2 needs the user's WDH login; ASIT tar; MoTUS auto); S8 test raw only with `--test`, at S8.

## 6. Notes for the director

- No class falls short of 200 on the supply estimate (smallest: strong cal ~1108, test ~989 est before QC/flyability), but S3 lost strong segments to
  the flyability rule; if that rule is kept, strong could drop; measure on cal days first (cal wind is allowed to open).
- MoTUS adds only light; it gives no moderate/strong test days, so test-set diversity for those classes comes from WFIP2 and ASIT only.
- The estimate is a GIẢ THUYẾT based on window shares; replace by the true count once cal segments exist (cal) and at S8 (test).
