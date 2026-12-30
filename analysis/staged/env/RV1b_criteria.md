# RV1b criteria: which of the RV1 vehicles are healthy, by PX4's own criteria, and their noise level

Committed with the scripts before any RV1b download. This is step 1 of the user's order of 2026-11-14 ("làm 1 rồi đến 2"). Following the user decision of 2026-11-14 (`decisions.md`, vibration scope = healthy vehicles), the simulated vibration is drawn from **healthy** vehicles only. "Healthy" is defined here from the PX4 documentation, not from a threshold chosen after seeing the RV1 numbers.

## Sources (read 2026-11-14)

- [PX4-FR] PX4 User Guide, "Flight Review", section "Raw Acceleration" (docs.px4.io/main/en/log/flight_review.html): *"As a rule of thumb if the z-axis graph is touching the x/y-axis graph during hover or slow flight, the vibration levels are too high."* The page shows an S500 whose z trace is "fairly close" to the x/y traces as "at the limit where it starts to negatively affect flight performance". It gives no numeric threshold.
- [PX4-VI] PX4 User Guide, "Vibration Isolation": high vibration "may lead to sensor clipping/failures".

## Data

The same 40 eligible RV1 logs, with the IDs read from `RV1.md`, downloaded again. The plot that [PX4-FR] describes is drawn from `sensor_combined`, the data RV1 used.

## Health (`rv1b_health.py`; fixed now)

**H1, [PX4-FR] rule.**
- Samples: the in-air steady samples of RV1 with ground speed < 2 m/s ("hover or slow flight").
- **TOUCH** if the 99.9th percentile of max(|a_x|, |a_y|) ≥ the 0.1th percentile of |a_z|. Reading "touching" as the 99.9 % / 0.1 % envelopes ignores single spikes.
- Not evaluable with fewer than 30 s of such samples.

**H2, [PX4-VI] clipping.** Accelerometer clipping counted in `vehicle_imu_status` (accel_clipping) while in air. Not evaluable if the topic is absent (older PX4 versions).

**Healthy** = H1 evaluable and not TOUCH, and H2 no clipping (or not evaluable).

## Decision (`rv1b_summary.py`)

| result | decision |
|---|---|
| fewer than 15 healthy logs | **INSUFFICIENT**: report; more logs or another rule go to the user |
| otherwise | **USE**: the per-log σ of the healthy logs is the empirical distribution of the simulated vibration (resampled per seed) in step 2 (the improved gust measurement), G5, the 3D stages and the safety map |

Also printed:
- the H1 and H2 counts;
- the σ of the healthy subset (p10–p90) and of the rest.

## Limits

- [PX4-FR] gives a visual rule. The percentile reading is ours, fixed before any RV1b number.
- 40 logs; Flight Review is a self-selected sample.
- H2 depends on the PX4 version.
- A vehicle can pass H1 / H2 and still have a mechanical issue the logs do not show.
