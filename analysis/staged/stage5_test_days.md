# Stage 5, T5.4: MoTUS test days (selected by wind statistics only, before any test run)

**Candidates:** the 11 MoTUS anemometer-7 days not used as v1 days. No flight on them has
been evaluated.
- The 46 superseded old-setup calibration flights of amendment 1 ran on all 14 days, but
  they were never evaluated and are not used.
- The v1 days 2018-11-15, 11-25 and 12-20 are the calibration days. They are excluded from
  the test.

**Statistics.** Computed from the wind data alone (no simulation): the measured horizontal
speed over each day (24 h of valid 20 Hz data per day), and over consecutive 10-minute
segments, which is the flight scale (a flight is ≤ 12 min).

| day | role | daily mean [m/s] | daily std | TI | 10-min segments: median mean | median std | 90th pct std |
|---|---|---|---|---|---|---|---|
| 2018-11-15 | v1 (calibration) | 2.12 | 1.13 | 0.53 | 2.07 | 0.55 | 0.89 |
| 2018-11-25 | v1 (calibration) | 2.00 | 1.19 | 0.59 | 1.78 | 0.50 | 0.83 |
| 2018-12-20 | v1 (calibration) | 2.72 | 1.33 | 0.49 | 2.77 | 0.88 | 1.23 |
| **2018-11-01** | **test** | 1.81 | 1.23 | 0.68 | 1.67 | 0.51 | 1.25 |
| 2018-11-05 | excluded (calm) | 1.67 | 0.77 | 0.46 | 1.54 | 0.46 | 0.64 |
| **2018-11-08** | **test** | 1.85 | 0.91 | 0.49 | 1.81 | 0.47 | 0.79 |
| 2018-11-10 | excluded (calm) | 1.45 | 0.62 | 0.43 | 1.42 | 0.39 | 0.61 |
| 2018-11-20 | excluded (windy) | 3.35 | 1.01 | 0.30 | 3.37 | 0.81 | 0.99 |
| **2018-11-28** | **test** | 1.85 | 0.78 | 0.42 | 1.81 | 0.47 | 0.61 |
| **2018-12-03** | **test** | 1.95 | 1.21 | 0.62 | 1.77 | 0.66 | 1.02 |
| **2018-12-06** | **test** | 1.77 | 0.92 | 0.52 | 1.64 | 0.54 | 0.87 |
| 2018-12-10 | excluded (calm) | 1.58 | 1.14 | 0.72 | 1.26 | 0.46 | 1.04 |
| 2018-12-14 | excluded (windy) | 3.49 | 0.88 | 0.25 | 3.54 | 0.75 | 0.91 |
| **2018-12-27** | **test** | 2.06 | 1.20 | 0.58 | 2.01 | 0.52 | 0.82 |

## Rule

The split-conformal guarantee needs the test conditions to be exchangeable with the
calibration conditions. So a candidate day is a **test day** if both its flight-scale
statistics lie within the range of the three calibration days, widened by ±10 %:
- the median 10-minute mean speed in [1.78/1.1, 2.77 × 1.1] = [1.62, 3.05] m/s;
- the median 10-minute speed std in [0.50/1.1, 0.88 × 1.1] = [0.45, 0.97] m/s.

## Test days (6)

**2018-11-01, 2018-11-08, 2018-11-28, 2018-12-03, 2018-12-06, 2018-12-27.**

## Excluded (5)

| days | reason |
|---|---|
| 2018-11-05, 2018-11-10, 2018-12-10 | calmer than every calibration day (median 10-minute mean 1.26–1.54 m/s) |
| 2018-11-20, 2018-12-14 | windier (3.37 and 3.54 m/s) |

They stay unused.

**Limit:** the test therefore does not cover the windiest measured days. A pass would hold
for winds like the calibration days' (median flight-scale mean 1.6–3.0 m/s), not beyond.
