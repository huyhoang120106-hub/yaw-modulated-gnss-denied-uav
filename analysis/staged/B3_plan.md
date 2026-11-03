# Stage B3 plan: does Lg's advantage survive 6-DoF flight? (3D, dev)

User (2026-11-03): B3 runs autonomously through B3a–B3d; failures are fixed as they come ("chạy
đến đâu tự fix đến đó"), the user reviews afterwards. Rules kept: criteria committed before the
runs they govern; thresholds never loosened after a result; every fix is logged in the stage
report with its reason, and a fix is judged on seeds not used by the check that failed it. E0
and Lg keep their 2D architecture; only the dimension changes. Baseline decision: E0-3D is a
faithful port of E0-std first (B3b); a PX4 EKF2-class baseline follows before B4.

| sub-stage | content | gate |
|---|---|---|
| **B3a** | 3D controller (cascaded position → attitude → rate → mixer → rotor speeds), mission (pre-loss manoeuvres, straight North at 5 m/s, 20 m altitude, GNSS denied from t_loss), wind (mean + 3-axis Dryden), physics checks with truth-state feedback | `B3a_criteria.md` |
| **B3b** | 3D linear model (shared by PCRB-3D and Lg-3D), PCRB-3D, E0-3D (nonlinear error-state EKF, E0 design), bound consistency (PIT, as B1h) | `B3b_criteria.md` |
| **B3c** | Lg-3D: the B1g filter (mixed drag, D1 / D2 states) on the 3D linear model, in the loop | `B3c_criteria.md` |
| **B3d** | evaluation: nominal, vertical gust / altitude error, attitude coupling, drag mismatch, strong wind, bound consistency; results kept separate per group | `B3d_criteria.md` |

Model choices carried from 2D (and why):
- Horizontal velocity is propagated with the drag model and the tilt; the horizontal
  accelerometer is a measurement of drag / m + bias (E0's and A1b's structure). New in 3D: the
  vertical accelerometer gives the thrust (thrust / m = drag_z / m − f_z), so thrust variations
  and the trim tilt in wind couple into the horizontal acceleration, and the vertical channel is
  strapdown with the MS5611 barometer.
- Wind: horizontal mean (estimated) + 3-axis Dryden gust (MIL-F-8785C low altitude; σ_w from
  σ_u by the MIL ratio at 20 m: SOURCE MIL, `p3_wind_case`).
- Platform SK8-X (B3 main), Pixhawk 4 suite, as P3D Step 1.
