# Stage A1d criteria: the A1c linear filter (d) as a shadow estimator in the nonlinear simulator

Committed before any A1d code or run. Dev seeds of P2 (92101–92150), S0 branch only (straight
from t_loss), both classes, v = 5 m/s, W ∈ {20, 50} m. The flight is E0-std's (it controls);
the shadow only estimates, so E0's and the shadow's errors are paired on the same truth.

## Shadow filter (d) (as in A1c, now on the simulator's sensor readings)

- Linear deviation filter at 50 Hz (block means of 4 simulator steps of gyro and accelerometer),
  model `a1b_model` with: E0's nominal gust statistics (sigma 1.5 m/s, time scale L / 7 m/s),
  accelerometer scale / cross-axis and drag scale as consider states (gain rows zero),
  thermal ramp after t_loss, GNSS at 5 Hz before t_loss.
- Starts at **t_s = 60 s** (straight path at speed, heading held, after the take-off sweeps):
  linearisation point = the path velocity and **E0's wind estimate at t_s** (fixed);
  initial mean = E0's estimate at t_s mapped to the deviation states; initial covariance = the
  A1b broad prior (the shadow re-learns from 60 + (t_loss − 60) s of GNSS).
- Inputs: tilt rate = gyro (heading 0: [−ω_y; ω_x]); measurements: accelerometer (body = N-E at
  heading 0) minus the nominal specific force; GNSS minus the path position.
- Shadow position = path position + estimated deviation. Violation: |x_true − x_shadow| > W/2 at
  the same 1 Hz instants as E0; L*_lin = true depth at its first violation (horizon 300 s).

## Test and decision rule

| item | what | rule |
|---|---|---|
| **T9** (unit) | shadow on: E0's flight and results unchanged (bit-identical) on a short mission | must hold |
| **classification** (moderate, 46 feasible seeds; light reported the same way) | m = median L*_lin, e = median L*_E0 (S0), b = A1c bound (d) median (moderate: 90 / 188 m) | **H-E0** (the gap is E0's implementation / tuning) if m ≥ 0.8 b; **H-phys** (truth effects the linear model lacks) if m ≤ 1.2 e; otherwise **mixed**; per W |

Reported: paired ratio L*_lin / L*_E0 per seed (median, 95 % bootstrap CI), the shadow's
pre-loss duration, failures (NaN, divergence). A1d passes when T9 passes and the classification
is computed (diagnostic stage).
