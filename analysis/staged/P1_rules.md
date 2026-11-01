# Stage P1 rules (committed before any classification, split or log survey)

Plan: `analysis/PLAN_v3.md`, section 4, P1. No flight, no simulation.

## R1. Wind classes (Beaufort scale)

Beaufort bands are 10-minute mean speeds at the standard height of 10 m over flat open land
[MeteoSwiss, "Table of medium wind speeds according to Beaufort Wind Scale", Nov 2023,
source WMO Manual on Codes; RMetS, "The Beaufort Wind Scale": 10-minute means at 10 m].

| class | Beaufort force | 10-min mean at 10 m [m/s] | at 20 m (R2) [m/s] |
|---|---|---|---|
| light | 0–3 (calm … gentle breeze) | < 5.5 | < 6.32 |
| moderate | 4–5 (moderate, fresh breeze) | 5.5 – < 10.8 | 6.32 – < 12.41 |
| strong | >= 6 (strong breeze and above) | >= 10.8 | >= 12.41 |

Band edges use the lower bound of the next force (the published bands are rounded: 5.4 / 5.5,
10.7 / 10.8).

## R2. Height conversion to the 20 m flight altitude

- Law: power law U(z2) = U(z1) (z2/z1)^alpha with alpha = 0.2 [IEC 61400-1 ed. 3, 6.3.1.2,
  normal wind profile]. The law is sourced for flat terrain; its use at an urban site (MoTUS) is
  **DESIGN**, reported with the sensitivity alpha = 0 (no conversion).
- 10 m -> 20 m factor: 2^0.2 = 1.1487 (the R1 column "at 20 m").
- MoTUS anemometer 7: height **27 m, ASSUMPTION**. Source: Mauree et al., BSA 2017: "a 27m
  mast", "Seven 3D sonic anemometers have been placed along the vertical axis every 4m"; the
  repo's earlier finding is that anem7 is the top one (speed rises from anem1 to anem7). The
  paper does not give the height of each sonic; 27 m assumes the top one is at the mast top.
  Factor 27 m -> 20 m: (20/27)^0.2 = 0.9417.
- NREL M5: use the sonic closest to 20 m (expected 15 m; confirm from the instrument list the
  user downloads, `data/README_wind.md`), same law.
- The existing simulator input (`wpn_wind_data`, used by Stages 0–5) feeds MoTUS anem7 as the
  20 m wind without conversion. P1 does not change it; any change is a later-stage decision.

## R3. Day classification

- 10-minute segments: consecutive, non-overlapping, 12 000 samples at 20 Hz; a segment counts
  if >= 90 % of its samples are valid.
- Per segment: mean horizontal speed, converted to 20 m (R2).
- **Day class = class (R1, 20 m column) of the day's median 10-min mean.** Also reported: the
  fraction of segments in each class, and the class at alpha = 0.
- A day with < 72 valid segments (12 h) is reported but not classified ("short").

## R4. Calibration / test split (wind statistics only)

- MoTUS: the 6 test days of 069bf6c and the 3 calibration (v1) days stay as frozen. The other
  days of a class that already has frozen test days (light) go to **calibration/dev**. For a
  class with no frozen MoTUS test day: sort that class's days by median 10-min mean (ties: by
  date) and alternate, rank 1, 3, 5, … calibration/dev; rank 2, 4, 6, … test.
- NREL M5 (and any other new source): per class, the same alternating rule.
- The resulting lists are committed before any use of the days.

## R5. PX4 Flight Review survey (<= 200 logs)

Candidates from the public index (`https://review.px4.io/dbinfo`, the API of
`download_logs.py`):
- `mav_type == "Quadrotor"`;
- `sys_hw` not a simulator (does not contain "SITL");
- `duration_s >= 180`;
- flight modes include at least one GNSS-dependent mode (nav_state 2 POSCTL, 3 AUTO_MISSION,
  4 AUTO_LOITER, 5 AUTO_RTL): a proxy for "outdoor, GPS present", checked in the log (R6).

Sample, `random.Random(92101)`: **150 with `sys_hw == "PX4_FMU_V5"`** (Pixhawk 4, the
platform's sensor suite) and **50 from the other boards**. A log larger than 300 MB is skipped
and counted. Logs are deleted after parsing; only the per-log summary is kept
(`results/p1_px4/`, not in git). These 200 logs are survey logs: P5a must keep them out of its
test list.

## R6. Per-log metrics (pyulog)

- IMU logging rate: median rate of `sensor_combined`; raw `sensor_accel` / `sensor_gyro` rate if
  logged.
- GNSS: topic `vehicle_gps_position` or `sensor_gps`; median rate; fraction of samples with
  fix_type >= 3; fraction with RTK (fix_type 5 float, 6 fixed). "GPS present" = >= 50 % of
  in-air samples with fix_type >= 3.
- In-air time: `vehicle_land_detected.landed == 0`.
- **Steady segment:** contiguous in-air time with fix_type >= 3, eph <= 5 m, and |v_down| < 1 m/s
  (`vehicle_local_position`); gaps < 1 s are bridged. Reported: count of segments >= 60 s,
  their total, the longest; median horizontal ground speed and heading span within them.
- Also: airframe name / type, board, motor outputs logged (`actuator_outputs` or
  `actuator_motors`), wind estimate logged (`wind` or `wind_estimate`), reported wind_speed.

## R7. WFIP2 replaces NREL M5 (user, 2026-11-01; before any WFIP2 classification)

NREL M5 is no longer available. Moderate/strong source: **WFIP2 sonic data, Wind Data Hub,
CC-BY 4.0: `met.z21` (sonics 3 / 10 / 21 m, 20 Hz)**, alternative `met.z19` (3 / 10 / 17 m).
- Sonic: **21 m (or 17 m), no height conversion** (user). Classes: R1, 20 m column.
- Format seen in the user's sample (`data/wfip2/sample/`, 2016-02-15 … 18): level **b0 holds
  EddyPro outputs, one 15-min record per row** (`full_output.csv`: `wind_speed`,
  `used_records` = 18 000 = 15 min at 20 Hz; missing = -9999); site metadata: R.M. Young
  81000 at 21 m, 20 Hz, north offset -90 deg, 45.638 N 120.651 W, roughness length 0.015 m.
  The 20 Hz series is level **00**, files `met.z21.00.<yyyymmdd>.<hhmmss>.son21m.dat`
  (named in the b0 metadata), columns u, v, w, T, qc, 99.99 = bad (user); not seen yet.
- Day classification from b0 (`experiments/p1/wfip2_b0_days.py`): segments are the **15-min**
  EddyPro means (deviation from the 10-min Beaufort convention: the b0 data have no 10-min
  means; the 10-min statistics are recomputed from level 00 when it is available). A segment
  counts if `wind_speed` is valid and `used_records` >= 90 %. Day class = class of the median
  15-min mean; >= 48 valid segments (12 h) to classify, else "short".
- Split: R4 alternating rule per class. The list is committed before any use of the days.
- Duplicated files named "… - Copy …" and biomet files are ignored.

## R8. WFIP2 frozen-sonic records (added before the WFIP2 list is committed or used)

A first pass of R7 on the 328 b0 days (2016-02-15 … 2017-01-28) showed days whose 15-min
means barely change (e.g. 2017-01-11: 8.5487 m/s all day) with horizontal variance
u_var + v_var ~ 1e-8 m²/s²: a frozen sonic (winter; likely icing). Rule: a 15-min record is
**invalid if u_var + v_var < 1e-4 m²/s²** (horizontal std below 0.01 m/s). **CHECK value**:
the variances have a gap, 973 of 30 974 records are below 1e-5 and 974 below 1e-3, so any
threshold in [1e-5, 1e-3] gives the same result. The rest of R7 is unchanged. The list is
produced by the script with R8 and committed before use.

## R9. WFIP2 level-00 format and the days fetched before P6 (added before any 00 download)

- **Format correction.** The Wind Data Hub metadata of `wfip2/met.z21.00` and its example file
  (`met.z18.00.20160424.093000.son03m.dat`) show 12 comma-separated columns, no header:
  year, month, day, hour, minute, second, ms, record number, **u (col 9), v (col 10)**, w, T [degC];
  18 000 rows per 15 min; "+u = wind from the east, +v = wind from the north". There is no
  qc column; the earlier description (u, v, w, T, qc in columns 1–5) does not match the
  Hub's own description. `wfip2_convert.py` follows the Hub; ±99.99 is still treated as bad.
- **Days fetched before P6** (calibration/dev only; no test day before P6):
  2016-02-23 (format check, a calibration moderate day), **10 calibration moderate days**
  at evenly spaced ranks of their median 15-min mean (`wfip2_fetch.py plan`), and **all 5
  calibration strong days**.
