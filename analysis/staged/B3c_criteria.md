# Stage B3c criteria: Lg-3D smoke (gate before B3d)

Committed before any B3c run (the code was exercised on the B3b debugging seed 92104 only).

**Lg-3D** (`p3_lin3`): the B1g filter on the 3D linear model — mixed drag law with δD1, δD2
estimated (priors 0.25 D1n, 0.55 D2n; nominal = E0-3D's drag magnitude × the B2a share,
z share = y share), nominal gust statistics (σ_u 1.5 m/s, V 7 m/s, as the 2D Lg), 50 Hz blocks
(gyro and vertical specific force as inputs; accelerometer x, y, heading, barometer, GNSS as
measurements), linearised at t_s = 60 s at the reference velocity and E0-3D's wind, started
from E0-3D's state with the A3 prior. In the loop: the controller takes Lg's position, velocity
and wind; attitude, rates and drag feed-forward come from E0-3D for both filters (same inner
loop, so the comparison isolates navigation). No truth is read.

Smoke: seeds 92196–92200, moderate, T_med truth. **Gate (all):** every run finite; Lg pre-loss
horizontal error median ≤ 3 m; L*_Lg > 0 at both W. Fail → diagnose, fix, re-run the gate on
92191–92195.
