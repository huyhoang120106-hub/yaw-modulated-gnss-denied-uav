# Stage B3a report: 3D controller, mission and plant — PASS (7 / 7)

Criteria: `analysis/staged/B3a_criteria.md` (feea7b3, amendment on A4 before any run).
Truth-state feedback; SK8-X; RK4 2.5 ms; controller 200 Hz.

| check | result | |
|---|---|---|
| A1 hover 0 / 7 / 14 m/s × 4 directions | max \|e_p\| 0.000 m, attitude vs trim 0.000° | PASS |
| A2 straight flight 5 m/s, wind 3 / 8 / 14 m/s × 4 (feasible) | max \|e_p\| 0.000 m, attitude vs trim 0.000° | PASS |
| A3 Dryden σ_u 1.5, 300 s, 5 seeds (worst) | horizontal RMS 0.93 m, altitude RMS 0.16 m, tilt limit 0 %, rotor clamp 0 % | PASS |
| A4 tan(3D tilt) vs 2D tilt | max relative difference 0.6 % (largest at high cross-wind airspeed: body-z airspeed component) | PASS |
| A5 90° heading step / 2 m climb | 0.05 m horizontal, 0.16 m altitude / 0.01 m horizontal | PASS |
| A6 h 2.5 ms vs 1 ms (gust held per 5 ms step) | max position difference < 0.1 mm | PASS |
| A7 full mission, seed 92101 (t_loss 595 s, 895 s) | finite; horizontal tracking RMS 1.01 m; 0.63 × real time | PASS |

## Fixes made during B3a (logged as required by the B3 plan)

1. **Speed** (no result change): Octave's `interp1` and `cross` dominated the run time (22× real
   time); the rotor table lookup and the cross products are written out (`p3_rotor`,
   `p3_speed`, `p3_deriv`, controller). The rotor values equal `interp1` to 2e-16; P3D Step 1
   tests still pass.
2. **Heading convention** (A2 failed at 3.2° in cross-wind): the controller built R_des with the
   body-z / projected-x construction, whose yaw differs from the ZYX yaw of the trim under
   combined roll and pitch. R_des is now the ZYX attitude with yaw ψ and the commanded body z.
3. **Yaw priority** (A5 failed: 3.7 m altitude loss in a 90° heading step): the yaw torque
   saturated the rotors and the clamp cut the total thrust. Now, as PX4: yaw rate limited to
   45°/s (MPC_YAWRAUTO_MAX) and the yaw torque reduced first in the mixer. A1–A7 re-run after
   the fixes (all PASS, numbers above).
4. **Gust stepping**: one Dryden step per controller step (held over the RK4 sub-steps), so the
   gust sequence does not depend on h (needed for A6).

## Also found (fixed in B3b, logged there)

The P3D Step 1 sensor values were not the consolidated SK8 + Pixhawk 4 platform of the 2D
stages (G1 gyro drift 'WORST'); `p3_sk8px4` now applies it. With it the PCRB-3D reduces to the
2D bound (B3b check R).
