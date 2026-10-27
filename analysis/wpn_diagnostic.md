# WP-N diagnostic: GNSS-free network inputs, measured wind, control-only NN

User request, 2026-10-28 (verbatim):

> WP-N diagnostic, do not change criterion file.
> 1) List every NN input feature; flag any derived from GNSS/true position/position-PID
> integrator. Remove them, retrain, rerun.
> 2) Confirm which wind source the test uses (real measured dataset vs Dryden); print file
> path. If Dryden, switch test to real dataset.
> 3) Ablation N4b: NN output used ONLY as control feedforward, NOT injected into
> navigation/wind state. Report TSE/NSE/FTE at 30/60/120 s, same 50 seeds, 3 drag cases.
> 4) Rerun decision_criterion_wpn.md unchanged; write analysis/wpn_diagnostic.md.

- `analysis/decision_criterion_wpn.md` is not changed. Its decision rule (N4 against
  N0–N3, main case, 60 and 120 s) is applied as it stands.
- The test wind and the network inputs differ from the criterion's test, as requested.
  This is therefore a diagnostic, not a replacement of `analysis/wpn.md`.

## 1. Network inputs

The 11 features of each 0.2 s sample are built in `experiments/wpn/wpn_simulate.m`, line
`f = [S.acc_sum/C.n_s; S.gyro_sum/C.n_s; Rt*S.x(5:6); Rt*S.x(3:4); Rt*thm]`. The window is
10 samples (2 s); `Rt` rotates by the EKF heading ψ̂.

| # | feature | origin | GNSS / true position / position-controller derived? |
|---|---|---|---|
| 1–2 | accelerometer x, y (mean over 0.2 s, body frame) | IMU (`p2d_imu`) | **no** (raw sensor) |
| 3–5 | gyro x, y, z (mean over 0.2 s, body frame) | IMU | **no** (raw sensor) |
| 6–7 | E0 tilt estimate θ̂, heading frame | EKF state | **yes, indirectly.** The GNSS position updates correct θ̂ through the velocity–tilt coupling of the EKF |
| 8–9 | E0 velocity estimate v̂, heading frame | EKF state | **yes, directly.** It is GNSS-aided until t_loss, then propagated from the GNSS-phase state |
| 10–11 | commanded tilt θ_cmd (mean over 0.2 s), heading frame | controller | **yes.** It contains the position PD term −k_p(p̂ − p_ref) − k_d(v̂ − v_ref) on the GNSS-aided estimate |

**Not used anywhere:** the true position or velocity.
- No feature reads the truth; the truth only enters through the sensors.

**No integrator:** the position controller is PD.
- `control/wpn_controller.m`: a_des = a_ref − k_p(p̂ − p_ref) − k_d(v̂ − v_ref).
- So no feature carries an integral state.

**Also outside the network:**
- The heading-frame rotation (ψ̂, EKF heading from gyro and magnetometer) rotates the
  output and the target. With raw-IMU inputs it does not touch the inputs, which are
  already in the body frame.
- The N4 wind estimate converts the network output with v̂ and the estimator drag model,
  also outside the network.

**Removed:** features 6–11. The retrained network uses **features 1–5 only (accelerometer
and gyro)**: 50 inputs, 1874 parameters (`results/wpn_net_imu.mat`, `wpn_train(1:5,
'wpn_net_imu')`). Training data, target, training rule and seeds are unchanged.

| network | inputs | parameters | best epoch | validation RMS [rad] (R²) | after t_loss (R²) | validation wind RMS after t_loss |
|---|---|---|---|---|---|---|
| original (`wpn_net`) | 1–11 | 3314 | 12 | 0.077 (0.915) | 0.106 (0.909) | 3.72 m/s |
| IMU + attitude (`wpn_net_imuatt`, offline only) | 1–7 | 2354 | 12 | 0.082 (0.904) | 0.109 (0.904) | 3.80 m/s |
| **IMU only (`wpn_net_imu`, tested)** | 1–5 | 1874 | 3 | 0.129 (0.762) | 0.153 (0.811) | 3.98 m/s |

- **Velocity and commanded tilt add little offline.** IMU + attitude is almost as good as
  all 11.
- **Removing the attitude estimate costs most** (R² 0.90 → 0.76).
- **The IMU-only network cannot separate wind.** The target needs the vehicle's own
  ground velocity: y = −[f_d(v − w) − f_d(v)]/(m g) in the ideal case, and the
  accelerometer only gives f_d(v − w).
- The output bound stays 1.10 rad (the same training targets).

## 2. Wind source

**Before this diagnostic: Dryden only, generated in code, no data file.**
- `wind/wpn_dryden2.m` (horizontal Dryden, spatial form), stepped in
  `model/wpn_truth_step.m` from `experiments/wpn/wpn_simulate.m`.
- Mean 7 m/s at 30°, σ_u 1.5 m/s, altitude 20 m (`wpn_params`: `test_speed`, `test_dir`,
  `test_sigma`, `test_alt`).
- The criterion planned "real measured wind dataset later".

**Now: measured wind.** MoTUS, *Measurement of Turbulence in an Urban Setup*, EPFL.
- **Source:** Zenodo [doi:10.5281/zenodo.1033386](https://zenodo.org/records/1033386),
  CC BY 4.0.
- **Instrument:** Gill WindMaster sonic anemometer **anem7** (the top of the mast:
  anemometers 1–7 increase in speed with height), 20 Hz.
- **Days:** the three windiest of five sampled days (2018-11-01, 11-15, 11-25, 12-10,
  12-20).
  - **2018-12-20:** mean |w| 2.72 m/s, std 1.33.
  - **2018-11-15:** 2.12 m/s.
  - **2018-11-25:** 2.00 m/s.
- **Conversion:** `experiments/wpn/wpn_motus_convert.py` (standard library), from
  direction and speed to the N-E velocity of the air.
  - The anemometer's north mark is not referenced to true North in the record.
  - 0.03–0.09 % unparsable samples are linearly interpolated.
- **Files** (in `results/`, not in git):
  - `results/wpn_motus/motus_2018-12-20_anem7.csv`
  - `results/wpn_motus/motus_2018-11-15_anem7.csv`
  - `results/wpn_motus/motus_2018-11-25_anem7.csv`
  - `.mat` caches next to them.
- **Use** (`opt.wind_data`, `wpn_wind_data.m`):
  - Each test seed takes a 720 s segment of one day; its start is drawn from the seed's
    stream (`u_wind(3)`).
  - The truth wind is the series linearly interpolated at the 1 ms sub-steps; there is no
    Dryden gust.
  - It is the wind at a fixed point (no frozen-turbulence transport with the vehicle).
- **Unchanged:** the estimator's nominal gust model (σ 1.5 m/s, τ = L_u/7 m/s) and
  everything else in the test.
- **Not reachable:** NREL NWTC tower data (`wind.nrel.gov`), denied by the session's
  network policy.

**This measured wind is much weaker than the Dryden test** (2–2.7 m/s mean against 7 m/s),
and it is urban rooftop turbulence. The network was trained on Dryden flights only, with
mean wind 0–8 m/s.

## 3. N4b (control only)

N4b is N4's control: N0's feed-forward (no wind) plus the bounded network term. The
network's wind is **not** fused into E0, and E0 runs as in N0 and N2. This is the same
code path as the exploratory N4c in `analysis/wpn.md`, now with the IMU-only network,
measured wind and all three drag cases.

## Results

Running (6 branches, 3 drag cases, 50 seeds); results follow in the next commit.
