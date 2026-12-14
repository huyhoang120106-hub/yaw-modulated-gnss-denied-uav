# Stage A1 criteria: wind-prediction floor (C1), tightness (C4), speed-law prediction (C2)

Committed before any A1 computation. Dev data only (P2 dev runs 92101–92150, MoTUS and WFIP2
calibration/dev days). No new flight. Claims: `analysis/staged/A0.md`.

## 1. The floor (C1)

After the loss the vehicle measures airspeed; ground velocity = airspeed + wind. With a
perfect IMU, a perfect drag model and the wind state at the loss known exactly (infinite
noiseless past), the position error is the integral of the **unpredictable part** of the wind:

  e(t) = ∫0^t (w(s) − E[w(s) | past]) ds,   floor F(t) = Cov[e(t)].

No estimator using only onboard IMU + drag can have a smaller MSE (Gaussian wind: the
conditional mean is optimal; non-Gaussian measured wind: the linear-predictor floor below is
an upper estimate of the true floor, stated as such).

- **Dryden (moderate class, the simulator's own model `wpn_dryden2`):** the gust is a linear
  state-space process in the spatial variable; at airspeed V it is a time process with
  scale L/V. F(t) = covariance of the integral of the gust started from a **zero** gust state
  (the predictable part E[w | x0] removed), by an augmented Lyapunov / Van Loan computation
  (`bound/a1_floor_dryden.m`). Along-wind closed form (Ornstein–Uhlenbeck, tau = L/V):
  F_u(t) = sigma² [2 tau t − tau² (3 − 4 e^(−t/tau) + e^(−2t/tau))]   (t³ at short times,
  2 sigma² tau t at long times).
- **MoTUS (light class, measured):** the best **linear** predictor of the 2D integral
  Y(t) = ∫0^t w given the past 60 s of 1 Hz means, fitted per horizon t = 1 … 300 s on half of
  the calibration/dev days (odd ranks of the median 10-min mean), evaluated on the other half
  (`experiments/a1/empirical_floor.py`).

**Floor escape distance:** first time |e(t)| > W/2 (first passage, 2D), times the ground
speed v = 5 m/s; W ∈ {20, 50} m. Dryden: Monte Carlo of the error path (200 paths per seed,
the seed's own sigma_u, mean wind and airspeed |v x̂ − w̄|, L from MIL-F-8785C at 20 m,
step 0.1 s, `rand_stream(seed)`). MoTUS: the held-out error paths.

## 2. Tests

| test | what | pass |
|---|---|---|
| **T1** (unit) | OU closed form = augmented Lyapunov; short-time t³ and long-time 2 sigma² tau t asymptotes | rel. error < 1e-6; asymptote ratios within 1 % at t/tau = 1e-3 and 1e3 |
| **T2** (unit) | Dryden floor (2D, `wpn_dryden2` matrices) vs Monte Carlo of the discrete model from a zero state, 2000 paths, t = 10, 30, 60 s | per-axis sample variance inside its 99 % chi-square interval at all 6 points |
| **T3** (tightness, light) | median L*_cross of oracle O3 (P2 dev, light, T_cal 40 s) vs the MoTUS floor median escape distance | **0.6 ≤ O3 / floor ≤ 1.1** for W = 20 and 50 m |
| **T4** (tightness, moderate) | per seed L*_cross(O3) / (floor median escape distance of that seed), median over the 46 feasible seeds | **0.6 ≤ median ratio ≤ 1.1** for W = 20 and 50 m |

T3, T4: a ratio > 1.1 means an estimator beat the "floor" (floor wrong: FAIL); < 0.6 means the
floor is far from what perfect states achieve (bound not tight: FAIL).
**A1 PASS = T1–T4 all pass.** FAIL: cause hypotheses only.

## 3. Reported (not gating)

- **C4:** S0, S1, S2 median L*_cross as a fraction of the floor, per class and W.
- **Value of prediction:** floor vs the "hold the last wind" predictor (P2_diagnosis numbers).
- **C2 prediction (to be tested in A2 with the speed sweep, not here):** L*(v) = v T(v) on
  v = 2 … 14.7 m/s for the median moderate record and the median light day (Dryden with the
  day's sigma and mean wind), with T(v) the time at which the median of the 2D error radius
  reaches W/2, using per-axis variance = wind floor (airspeed-dependent scale L/V_air) +
  drag-scale term (sigma_eps v_air / 2)² t², sigma_eps = 0.15/√3 (E0's draw) + tilt / b_a term
  (m sigma_b / (2 D2 v_air))² t² with **sigma_b ∈ {0.02, 0.05, 0.1} m/s² (RANGE)**. Reported:
  the curve and v* = argmax L*(v) per W and sigma_b. A2 will compare it with the simulator.

## 4. Files

`bound/a1_floor_ou.m`, `bound/a1_floor_dryden.m`, `bound/a1_speed_law.m`, `tests/test_a1.m`
(T1, T2), `experiments/a1/empirical_floor.py`, `checks/check_a1.m` (T3, T4, reported),
`analysis/staged/A1.md` (report).
