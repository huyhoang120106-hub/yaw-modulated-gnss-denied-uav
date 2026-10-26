# Lessons from the 2D prototype (WP-R … WP-S), for Phase 3D

Source: the WP-S pilot (`analysis/wps_pilot.md`).
- 50 paired seeds; σ_u = 1.5 m/s; IMU levels G1 and G2.
- t_loss uniform in [120, 600] s and unknown to the vehicle.
- Pilot numbers, not reported results. The full WP-S runs were stopped by the user.
- Earlier H1 results (WP-C2 … WP-T3) assumed a known t_loss and are best-case
  upper bounds (correction notes in those reports).

## 1. Realistic periodic sweeps help G1, not G2

These are sweeps in normal flight, without knowledge of t_loss.
- **G1, A1, error at 120 s against no sweeps (P0):** −24 % with
  P2 (T = 120 s) or P3.
- **G1, E0:** −40 % with P3, −20 to −23 % with P2 (T = 60 or 120 s).
- **G2:** no policy beats P0 significantly.
- The old H1 best case (sweeps from t_loss − 48 s) gives only −22 % (G1, A1) under
  random t_loss.
- **The cost is heading:** P3 rotates continuously (RMS heading deviation 104°);
  P2 with T = 120 s sweeps 15 % of the time (41°).
- **The rule chose P4_15** (sweeps 15 s before the loss on a perfect degradation
  warning). Without such a warning, P2 (T = 120 s) and P3 are the realistic choices.
  Phase 3D uses P2 (T = 120 s) or P3.

## 2. Post-loss-only sweeps hurt: × 2.5–3

- Sweeping only after the loss is detected (P1) multiplies E0's 120 s error by about
  2.5–3: G1 455 m and G2 434 m, against P0 163 m and 136 m.
- A1 also gets worse: +25 % in G1, +39 % in G2.
- P4 with a 5 s warning behaves the same way.
- **Reading (interpretation):** the gyro cross-axis terms c couple the yaw rate into
  the tilt rates. They are only calibrated by rotations while GNSS is available. A
  30°/s rotation with an uncalibrated c injects tilt error, hence velocity and
  position drift.
- **Lesson:** never start excitation that the filter has not seen with GNSS. In 3D,
  either calibrate the gyro cross-axis before the loss, or carry it as consider
  noise (A1 style).

## 3. A 3-axis magnetometer needs a disturbance model

- **Current 2D estimators:** use only a heading pseudo-measurement at 200 Hz, with
  the disturbance set to 0 in every earlier WP. So the magnetometer gives no tilt
  information.
- **The full 3-axis vector without a disturbance state** (truth: field rotated by
  0.5° or 2°):
  - makes the error 1.3–5× worse at 0.5° and 7–15× worse at 2°;
  - e.g. A1 under P4_15 in G1: 135 m → 644 m (0.5°), 137 m → 2105 m (2°).
- The tilt error at t_loss drops (10° → 2° with P1), but the unmodelled disturbance
  biases the tilt by about δ. That is ~0.34 m/s² at 2°, integrated over the outage.
- **Lesson:** in 3D, the magnetometer disturbance (hard and soft iron,
  motor-current field) must be a state or a consider parameter, with a bounded
  prior. Its effect on position must be reported as "bounded only".

## 4. Landing helps, but breaks the overbound

- **Error at 120 s:** 10 s on the ground (zero-velocity update + leveling, no
  position reset) lowers it by 43–48 % when landing at t_loss + 20 s, and by
  20–35 % at t_loss + 40 s.
- **Most of the gain is standing still.** About 20 s without flight drift, and the
  velocity error reset to zero. The accelerometer bias and tilt hardly change
  (b_a 0.26 → 0.26 m/s²), because on level ground only the combination b_a − g θ is
  observed.
- **T_safe(50 m)** is unchanged (12 s): it is reached before the landing.
- **Coverage after landing.** The k(t) calibrated without landing covers only
  84–94 % at 60 s after landing; the zero-velocity update makes the filter
  over-confident.
- **Lesson:** a landing or hover mode needs its own overbound calibration. Hovering
  is not a zero-velocity reference.

## Also carried over

- **E0 vs A1.** Neither dominates.
  - Under realistic policies A1 is better at 120 s: by 30–43 % in the Part C
    pilot, G1 and G2.
  - E0 is better at 60 s in some cells, and in G1 under P3.
- **T_safe(50 m)** with a k(t) overbound and realistic sweeps (P4_15, pilot):
  G1 13 s, G2 12 s, G0 37 s. The old H1 values were 18 / 18 / 39 s.
- **Simulation.** The 2D runs at 200 Hz cost about 0.3 s per simulated second in
  Octave. Branching shared prefixes halves Monte Carlo cost; reuse it in 3D.
