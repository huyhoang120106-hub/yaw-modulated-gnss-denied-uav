# Stage A1b criteria: posterior Cramér–Rao bound of the fused INS + drag + wind model

Committed before any A1b computation. Follows the A1 FAIL (`A1.md`: the wind-only floor
ignored inertial integration). Dev data only, no new flight.

## 1. Model (linearised truth of the 2D simulator, straight flight at ground speed v, heading 0)

States: position p (2), ground velocity v (2), tilt theta (2), accelerometer bias b_a (2), its
thermal rate c (2), tilt-axis gyro bias b_g (2), Dryden gust x_g (3, `wpn_dryden2` shaping
filters, convection = air speed), mean wind w̄ (2), drag scale eps (2), GNSS error beta (2).

- p' = v; **v' = g theta + (A_d (v − w̄ − R_w C x_g) + F_eps eps)/m** (deviation of the
  truth equation; A_d = ∂f/∂v_air of the CB quadratic drag at the nominal air speed,
  F_eps = ∂f/∂eps); no other force (as the simulator's truth).
- theta' = −b_g − n_gyro (the gyro reading is the known input); b_g' = n_bg (random walk,
  E0-matched q_bg = 9.2e-5 rad/s/√s, the G1 drift); b_a' = c after t_loss (thermal ramp,
  prior std of c = 0.75 mg/°C / √3 × 2 °C / 120 s), 0 before; x_g' Dryden; w̄', eps' = 0;
  beta Gauss–Markov (sigma_h, tau = 60 s).
- Measurements: **accelerometer y_a = (A_d (v − w̄ − R_w C x_g) + F_eps eps)/m + b_a + n_a**
  every step (the gust reaches the specific force through the drag); GNSS p + beta + n_w at
  5 Hz before t_loss only.
- Noise and priors: ICM-20689 densities (acc 150 µg/√Hz, gyro 0.006 °/s/√Hz), NEO-M8 GNSS
  split (`sk8_px4_params`), eps prior 0.15/√3 (E0's draw), broad priors for the rest.
- Omitted truth errors (scale / cross-axis, heading error): omitting unknowns can only lower
  the bound, so it stays a valid lower bound on the MSE.
- Discretisation dt = 0.02 s (Van Loan); pre-loss: 300 s of straight flight with GNSS from the
  broad prior (steady state), then GNSS off.

**Bound:** the Kalman covariance of this linear-Gaussian model = the PCRB (no estimator using
the same sensors has a smaller MSE). **Escape distance of the optimal filter:** Monte Carlo of
its error recursion (deterministic gains), 200 paths per seed (`rand_stream(seed)`), the
first 1 Hz sample with |e| > W/2 (same 1 Hz check as P2), times v = 5 m/s; median per seed.

## 2. Two bound versions, matching what each P2 estimator knows at the entry

- **B_E0:** initial covariance = the pre-loss steady state (the information a real vehicle
  has). Compared with E0-std S0.
- **B_O3:** the same, with the states that O3 sets to truth (wind w̄ and gust, tilt, b_a,
  velocity) given zero initial covariance. Compared with oracle O3 (P2, T_cal 40 s).

## 3. Tests

| test | what | pass |
|---|---|---|
| **T5** (unit) | (a) post-loss position variance grows faster with a larger gust sigma and with a larger accelerometer noise; (b) with the gust and all IMU noises off and B_O3's zero initial covariance, the position variance after 60 s < 0.01 m² | (a) monotone at 3 settings each; (b) holds |
| **T6** (gating, moderate class, 46 feasible P2 seeds, the seed's sigma_u, w̄, air speed) | median over seeds of S0 / B_E0 and of O3 / B_O3 (escape distance ratios) | **both ≤ 1.1 for W = 20 and 50 m** (no estimator beats the bound) |

**A1b PASS = T5 and T6.** FAIL: cause hypotheses only.

## 4. Reported (not gating)

- Tightness (C4): S0 / B_E0, S1, S2 / B_E0, O3 / B_O3 per W.
- Which term binds (C3 preview): B_E0 recomputed with the gust off (IMU-limited) and with the
  IMU noises and drifts off (wind-limited).
- Light class (MoTUS) with a Dryden fitted per seed (sigma = the day's median 10-min std,
  w̄ = the segment mean): reported only (model mismatch with measured wind).
