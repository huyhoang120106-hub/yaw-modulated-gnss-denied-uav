# MG0 — is the magnetic field a usable map? (criteria, written before any log is read)

Date 2026-12-13. Exploratory feasibility check for a new direction (user: "tìm cái mang tính đột phá"); it
changes no method and no plan. Real flights only, no simulation.

## Question

After GNSS loss the future wind cannot be known (OB: ×4–5 if it were), so with IMU + drag + barometer no
estimator can go much farther. The one onboard sensor that sees the ground is the magnetometer: the local
field (buildings, pipes, soil) is fixed in space. If the field the drone measured with GNSS changes enough
over 10–30 m, compared with how well the same spot repeats, the drone can map its own path while GNSS works
and match on it after the loss (a return over its own track). MG0 asks only: is that contrast there in real
Pixhawk 4 flights at mission altitude?

## Data

- PX4 Flight Review public index (`https://review.px4.io/dbinfo`). Eligible: `mav_type` Quadrotor,
  `sys_hw` PX4_FMU_V5 (Pixhawk 4), duration 300–3600 s, at least 180 s in mission mode (nav_state 3).
- Sample: 60 logs, `random.Random(92951)` over the eligible ids sorted. Seed block 92951–92960 is for MG
  only. A log over 150 MB, or one that does not parse, is skipped and counted. Logs are deleted after
  parsing; only per-log numbers are kept (scratchpad, not git). These logs are public; no test seeds involved.

## Measure (script `experiments/mag/mg0_px4logs.py`)

- Field: total intensity F = |B| from `vehicle_magnetometer` (else `sensor_combined.magnetometer_ga`), in
  nT. |B| does not depend on attitude.
- Airborne only (`vehicle_land_detected.landed` false, else height above start ≥ 3 m); position from
  `vehicle_local_position` (GNSS-aided, xy and z valid). 1 s bins: mean F, mean position.
- Pairs of bins at the same height (|Δz| ≤ 1.5 m) and at least 30 s apart:
  - revisit: horizontal distance ≤ 1.5 m → sigma_rep = robust sd of the difference / √2 (sensor noise,
    motor and heading effects, time drift);
  - signal: horizontal distance 10–30 m → sigma_far; spatial signal S = sqrt(max(sigma_far² − sigma_rep², 0)).
  - robust sd = 1.4826 × median absolute deviation. At most 20 000 pairs per class (seeded 92952).
- Ratio R = S / sigma_rep. Eligible log: ≥ 50 revisit pairs and ≥ 200 signal pairs.

## Decision (fixed now)

- A log is **usable** if R ≥ 3 (one 1 s sample tells a 10–30 m offset at about 3 sigma).
- Share of usable among eligible logs: **GO ≥ 30 %** (worth a full simulation study), **WEAK 10–30 %**
  (only near structures), **NO-GO < 10 %**.
- Reported too: median sigma_rep and S (nT), median height above start, and the GO share for logs flown
  below 40 m. On FAIL / NO-GO: hypotheses only, no change of threshold.
