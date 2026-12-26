# HOP0 — does a short inertial-only hop after a rest beat the wind? (criteria, written before any log is read)

Date 2026-12-13. Exploratory feasibility for a new direction ("hop navigation"); changes no method or plan.
Real Pixhawk 4 flights only, no simulation.

## Idea under test

After GNSS loss a flying drone's position error is set by the unknown future wind (OB). A drone resting on the
ground cannot be moved by the wind, its velocity is exactly zero and its gyro and gravity reading are clean, so
the IMU errors can be re-measured there. If the drone then flies a short hop with the IMU alone (strapdown,
no drag model, no wind), its error depends only on the IMU, not on the wind. HOP0 asks: on real Pixhawk 4
flights, how far does a pure-IMU solution, started from a rest just before liftoff, drift in the first
10 / 20 / 30 s of flight?

Reference for "how far the wind lets you go": the 2D dev interim set (RN, W 20, i.e. ±10 m): median 75–88 m at
5 m/s for every flyer, about 15–18 s (`decisions.md` 2026-12-09). Not a real-flight number; quoted for scale only.

## Data

- PX4 Flight Review public index; eligible: Quadrotor, `sys_hw` PX4_FMU_V5, duration 120–3600 s.
- Sample: 80 logs, `random.Random(92953)` over the eligible ids sorted (seed block 92951–92960, MG only). Logs over
  150 MB or that do not parse are skipped and counted; logs deleted after parsing.
- Per log: the first liftoff (`vehicle_land_detected.landed` 1 → 0) with at least 4 s landed and armed before it
  and valid GNSS-aided local position.

## Method (script `experiments/mag/hop0_px4logs.py`)

- Rest window: [t_lift − 4.0 s, t_lift − 0.5 s]. Gyro bias = mean gyro − Earth rate (latitude from the log,
  yaw from `vehicle_attitude`). Roll / pitch from the mean specific force (leveling); yaw from `vehicle_attitude`.
  Horizontal accelerometer bias is not separable from tilt at rest and is absorbed by the leveling (standard);
  vertical: none.
- Strapdown from t_lift − 0.5 s with v = 0, from `sensor_combined` (gyro_rad, accelerometer_m_s2, dt),
  NED, gravity 9.80665 m/s², Earth rate in the gyro. No other sensor after the rest.
- Error: horizontal distance between the strapdown position and `vehicle_local_position` (GNSS-aided EKF, the
  reference) at 10, 20, 30 s after liftoff; also the reference's horizontal distance travelled.

## Decision (fixed now)

- **GO** if the median horizontal error at 20 s is ≤ 5 m and its 80th percentile ≤ 10 m (a hop of 20 s stays within
  the ±10 m tolerance in most flights). **WEAK** if the median at 20 s is ≤ 10 m. **NO-GO** otherwise.
- Reported too: medians and 80th percentiles at 10 / 20 / 30 s, the median distance travelled, the number of logs
  used. On WEAK / NO-GO: hypotheses only, no change of threshold.
