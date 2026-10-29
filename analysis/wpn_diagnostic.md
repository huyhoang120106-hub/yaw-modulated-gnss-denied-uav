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

## Erratum (2026-10-29): Dryden scale length

`wpn_simulate` evaluated the MIL-F-8785C scale length L_u = h/(0.177 + 0.000823 h)^1.2
with h in metres. The formula takes feet.
- **At the 20 m test altitude:** L_u was 143.6 m instead of 116.1 m (+24 %), and the
  estimator's nominal gust τ = L_u/7 m/s was 20.5 s instead of 16.6 s.
- **Affected in WP-N:**
  - the Dryden truth gust of the training flights (altitude 10–50 m) and of the
    `analysis/wpn.md` test;
  - E0's gust model in every flight, including the measured-wind flights of this
    diagnostic, whose truth wind is unaffected.
- **Fixed** in `wind/mil_low_altitude.m`, tested in `tests/test_wind_mil.m`. See
  `analysis/platform_consolidation.md`.
- **WP-N is not rerun** (user, 2026-10-29). The numbers below are those of the code with
  the error.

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

**Run:** `wpn_run(case, i, 4, o)` with o.net = `wpn_net_imu`, o.wind = the three MoTUS files and
methods N0–N4 plus N4b; same test seeds 92101–92150 and all three drag cases.
- Summary: `results/wpn_diag_summary.md`.
- Runs: `results/wpn_diag_*.mat` (not in git).
- **No branch diverged.**

### Decision (criterion `analysis/decision_criterion_wpn.md`, unchanged)

**The NN is not useful and not robust.**
- In the main case N4's median TSE is 2–4.5 × worse than every N0–N3 at 30, 60 and 120 s.
- Every paired CI lies below 0, in all three drag cases.

### Medians at 30 / 60 / 120 s after t_loss [m], measured wind

| method | main TSE | main NSE | main FTE | D− TSE | D+ TSE |
|---|---|---|---|---|---|
| N0 no compensation | 9.9 / 31.5 / 92.9 | 9.0 / 29.6 / 96.4 | 2.4 / 24.0 / 86.3 | 9.9 / 35.2 / **82.6** | 9.3 / 35.7 / 118.4 |
| N1 DOB | 8.7 / 32.4 / 164.3 | 8.5 / 30.6 / 152.7 | 0.3 / 0.5 / 0.6 | 8.6 / 31.5 / 170.5 | 8.6 / 32.2 / 170.8 |
| N2 EKF + drag model | **8.6** / 35.4 / **88.0** | 8.4 / 30.0 / 96.4 | 0.4 / 22.4 / 93.6 | **8.5** / 34.1 / 95.0 | **8.5** / 30.5 / **94.8** |
| N3 Dryden–Kalman predictor | 9.5 / **31.4** / 160.5 | 9.1 / 27.1 / 197.6 | 0.3 / 11.7 / 138.8 | 9.3 / **30.2** / 165.1 | 9.2 / **30.0** / 165.7 |
| N4 NN (control + wind to E0) | 26.2 / 89.7 / 392.2 | 16.5 / 79.3 / 452.2 | 3.2 / 14.6 / 67.4 | 25.2 / 103.8 / 448.9 | 21.5 / 113.3 / 417.9 |
| **N4b NN control only** | 17.3 / 67.4 / 162.5 | 15.4 / 61.0 / 176.9 | 2.9 / 20.9 / 92.3 | 17.8 / 76.5 / 168.6 | 16.3 / 71.1 / 171.2 |

**Best by median TSE** (ties: paired CI includes 0):
- **30 s:** N2 in every case.
- **60 s:** N3, tied with N0–N2.
- **120 s:** N2 (main, D+) or N0 (D−), each tied with the other.

### N4b: paired 1 − med TSE(N4b)/med TSE(Nx) (95 % CI)

| case | against | 30 s | 60 s | 120 s |
|---|---|---|---|---|
| main | N0 | −73 % [−130, −32] | −114 % [−260, −51] | −75 % [−136, −34] |
| main | N1 | −99 % [−169, −44] | −108 % [−224, −53] | +1 % [−29, +22] |
| main | N2 | −102 % [−170, −46] | −90 % [−264, −37] | −85 % [−140, −37] |
| main | N3 | −81 % [−156, −40] | −115 % [−248, −45] | −1 % [−37, +24] |
| D− | N0 / N2 at 120 s | | | −104 % [−182, −39] / −77 % [−177, −25] |
| D+ | N0 / N2 at 120 s | | | −45 % [−111, −11] / −81 % [−141, −44] |

**N4b is worse than N0 and N2 at every time in every case.** It ties N1 and N3 only at
120 s, where those two are also bad.

**Wind-estimate RMS after t_det** (median over seeds, main): N0 1.74, N1 1.50,
N2 1.72, N3 1.34, **N4 4.62 m/s**.

## Findings

1. **Removing the GNSS-derived inputs does not rescue the network.**
   - The IMU-only network fits the training target worse (R² 0.76).
   - In closed loop it outputs large, wrong "wind" tilts in light wind: up to 0.69 rad
     on a 1.8 m/s seed. It never saw urban turbulence, and from the accelerometer alone
     it cannot separate the wind from the vehicle's own velocity.
2. **Not fusing the network wind (N4b) removes most of the damage.**
   - TSE at 120 s drops from 392 to 163 m.
   - It is still worse than doing nothing (N0, 93 m), because the control term itself
     is wrong: N4b's NSE 177 against N0's 96 m.
   - The NSE grows because the extra tilt changes the flight that the dead-reckoning
     filter must follow.
3. **On measured wind, the model-based E0 stack (N2) is still the best or tied best.**
   - The DOB again fuses a wind that hurts NSE (153 against 96 m) while it holds FTE
     near 0.
4. **A baseline problem appeared that the Dryden test did not show.**
   - In 3 of 50 test seeds (92121, 92148, 92149), all in headwind segments, the
     **shared** E0 stack fails before t_loss.
   - E0's wind estimate converges to a wrong value during the GNSS phase. In seed 92121
     it is −7 m/s against −2.5 m/s true.
   - The vehicle then crawls: it is 62–1063 m behind the reference at t_loss, while
     NSE stays 2–3 m.
   - This hits every method alike (they share the stack until t_det), so the paired
     comparisons hold. It produces the 95th-percentile TSE of about 1100 m at 30 s in
     every row.
   - The Dryden test's fixed 30° wind is never a headwind on this path, so it never
     showed this.
   - **This is an E0 issue to fix before any further WP-N work.**

## Limits

- **N = 50, development.**
- **Measured wind:** one urban site, light winds (2–2.7 m/s day means), a fixed-point
  series (no transport with the vehicle), and an unreferenced anemometer north.
- **Network:** trained on Dryden flights only.

## Next steps (the user's decision)

- **Fix E0's GNSS-phase wind/tilt convergence in headwind** first. It also limits every
  baseline.
- **If WP-N continues:** a target that does not need ground velocity (or an explicit v̂
  input, with the closed-loop leak removed), and training data that includes measured
  wind.

