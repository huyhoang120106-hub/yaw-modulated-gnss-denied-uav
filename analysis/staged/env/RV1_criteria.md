# RV1 criteria: is the simulated vibration level that of real Pixhawk 4 vehicles? (consistency check 4)

Committed with the scripts before any RV1 log is downloaded. The user asked for this step on 2026-11-14 ("điểm 4 luôn đi"). It is consistency check 4 of `PLAN_v4.md` Section 4c. It uses real data only; nothing is flown.

## Question

E1g estimates its accelerometer white-noise level in flight (`e1g_pre`: the per-sample variance (a_k − a_k−1)²/2). In simulation, the post-filter vibration is set at 0.15, 0.85 (core) and 2.8 m/s² (outlier), taken from B2a's drag-fit residual. That residual is an upper bound, because it includes unmodelled effects. **What does the same statistic read on real Pixhawk 4 quadrotors?**

## Data (`rv1_measure.py`; PX4 Flight Review, CC-BY)

- **Candidates:**
  - mav_type Quadrotor, sys_hw **PX4_FMU_V5** (Pixhawk 4: the platform's ICM-20689);
  - not SITL or HIL;
  - duration ≥ 180 s, a GNSS flight mode, a vehicle UUID;
  - **not a B2a vehicle**, so the check is independent of the source of the simulated levels.
- **One log per vehicle** (its earliest), vehicles in `random.Random(92183)` order.
- Stop at 40 eligible logs or 150 downloads. Each log is parsed, summarised and deleted.
- **Eligible:**
  - sensor_combined at 180–260 Hz (the simulated filter runs at 200 Hz);
  - at least one in-air steady segment as in P1 (GNSS fix ≥ 3, eph ≤ 5 m, |v_z| < 1 m/s, ≥ 60 s).
- The log IDs used are printed and recorded. P5a excludes them from its test list.

## Statistic (per log, over its steady segments)

- Per horizontal body axis, mean((a_k − a_k−1)²)/2 over consecutive sample pairs, skipping gaps longer than 1.5× the median interval. This is E1g's statistic.
- σ = sqrt of the mean over the two axes.
- Also reported:
  - the moving / hover split (median ground speed ≥ 2 m/s);
  - the lag-1 correlation of the first differences (−0.5 for white noise; PX4's accelerometer low-pass makes it less negative).

## Decision (fixed now; `rv1_summary.py`)

| result | verdict | consequence |
|---|---|---|
| fewer than 30 eligible logs | **INSUFFICIENT** | report; the next step goes to the user |
| p10 ≥ 0.15 and p90 ≤ 0.85 m/s² (the simulated range covers the central 80 % of real vehicles) | **CONSISTENT** | the simulated levels stand |
| otherwise | **REVISE** | in G5, the 3D stages and the safety map, the simulated vibration is drawn per seed from the measured per-log distribution (empirical, with the log IDs recorded), instead of fixed levels |

Also reported: the shares below 0.15, inside [0.15, 0.85], above 0.85 and above 2.8 m/s².

## Limits

- Flight Review is a self-selected sample of uploaded logs.
- The airframes are mostly "Generic Quadcopter", so mass and size are unknown.
- The statistic includes any real high-frequency motion, not only vibration. Over 5 ms that motion is small.
- PX4's accelerometer filter (IMU_ACCEL_CUTOFF) correlates neighbouring samples, so the per-sample white variance reads below the total high-frequency variance. That is also what E1g would read on that vehicle, which is the point of the check.

## Revision 1 (code only, before any log was downloaded)

`rv1_measure.py` stopped while reading the Flight Review index, which is served gzip-compressed. It now reads the index as P1 and B2a do. No log had been downloaded, no number had been printed, and no rule changed.
