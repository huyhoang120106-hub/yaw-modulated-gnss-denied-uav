# WP-N decision criterion: learned wind-induced control after GNSS loss (2D prototype)

Committed before any WP-N code result. Changing anything below needs a new, separately
committed criterion.

## User request (2026-10-27, verbatim)

> WP-N (2D prototype first; criterion file before results). Small NN (<5k params).
> Train: closed-loop flights on varied trajectories in Dryden wind with known wind;
> target = u_actual - u_nowind (wind-induced control). Inputs: IMU, attitude, motor
> commands, EKF velocity estimate (window <= 2 s). No true velocity as input.
> Use: on GNSS loss, NN output added to the controller (bounded) AND as a wind
> estimate fed to the navigation filter.
> Compare vs: no compensation, DOB/ESO, EKF+drag model, Dryden-Kalman wind predictor.
> Metric: true TSE (NSE+FTE) at 30/60/120 s after random GNSS loss, N = 50 seeds.
> Also report FTE and NSE separately, and drag-model error +/-15% case.
> Test wind: Dryden held-out seeds now; real measured wind dataset later.

## Question

After a random, unknown GNSS loss, does a small network that predicts the
wind-induced control reduce the true total system error? It is compared with no
compensation, a disturbance observer, the drag-model EKF, and a Dryden–Kalman wind
predictor.

## Truth (2D prototype)

- **Vehicle and sensors:** as WP-S (`wps_simulate`):
  - the 2D model `p2d_truth_step` (position, ground velocity, tilt, heading), with the
    CB quadratic drag of the truth;
  - IMU level G1 (WP-R), GNSS 5 Hz (Gauss–Markov + white), magnetometer heading;
  - 200 Hz filter, 1 kHz truth.
- **Heading:** held at ψ₀ (policy P0, no yaw sweeps), so WP-N isolates wind
  compensation from excitation.
- **Wind** (replaces the prototype's first-order OU gust): mean w̄ + horizontal
  Dryden gust, MIL-F-8785C low altitude.
  - Components: u along the mean wind (first order) and v across it (second order).
    These are the u and v blocks of `dryden3_disc`; w is not used in 2D.
  - σ_v = σ_u, L_u = L_v = h/(0.177 + 0.000823 h)^1.2 (as `p3_wind_case`).
  - Convection speed V = max(|v − w̄|, V_min) with V_min = 2 m/s (params_default),
    v being the true ground velocity.
  - The discretization (per 1 ms sub-step) is recomputed when V leaves a 2 % band
    (NUMERIC).
  - With w̄ = 0 the frame is North / East.
- **Loss:** t_loss ~ U[120, 600] s, unknown to the vehicle. Detection t_det is the
  first missing GNSS epoch (as WP-S). The flight ends at t_loss + 120 s.

## Shared stack (identical for all methods until t_det)

- **Navigation filter E0** (`wps_ekf_step`, 23 states): drag model, mean-wind and
  first-order gust states, GNSS, accelerometer through the drag model, magnetometer.
  - The estimator drag D2 is truth × (1 + 0.15 u), with u per case (below).
  - The estimator gust model: σ = σ_u, τ = L_u / max(|w̄|, V_min) of the flight's
    nominal wind, each × (1 + 0.2 u_g), u_g ~ U[−1, 1] per seed (as `p2d_ekf_model`).
- **Controller** `p2d_controller`: position PD, drag feed-forward
  θ_des = (a_des − R f_d(R'(v̂ − ŵ))/m)/g with E0's wind ŵ, tilt limit, yaw hold.
- **Control u:** the commanded tilt θ_cmd (N-E, after the tilt limit), the thrust
  direction. In 2D, the thrust magnitude and body rates follow from θ_cmd.

## Methods (each is a branch from t_det; before t_det every method flies the shared stack)

| id | method | control after t_det | navigation filter after t_det |
|---|---|---|---|
| N0 | no compensation | feed-forward with ŵ = 0: θ = (a_des − R f_d(R'v̂)/m)/g | E0 unchanged |
| N1 | DOB | θ = (a_des − d̂)/g; d̂ = first-order low-pass (bandwidth ω_d) of R(ψ̂)(acc_xy − b̂_a), the drag acceleration measured by the IMU | E0 + wind pseudo-measurement ŵ_D at 1 Hz |
| N2 | EKF + drag model | shared stack continued (feed-forward with E0's ŵ) | E0 unchanged |
| N3 | Dryden–Kalman wind predictor | feed-forward with the predicted wind | E0 with the wind states as consider states: no measurement updates them (gain rows zeroed, Joseph form), so the mean is held and the gust decays with the filter's first-order Dryden-u model; their covariance is propagated |
| N4 | NN | N0's control + Δθ_NN, bounded | E0 + wind pseudo-measurement ŵ_N at 1 Hz |

**Wind from a control-side estimate (N1, N4).**
- The wind-induced force gives the air-relative velocity through the estimator drag
  model (with E0's drag scale k̂_d):
  - N4: f_w = f_d(R'v̂) − m g R'Δθ_NN;
  - N1: f_w = m R'd̂.
- Then v_r = `p2d_drag_inverse`(f_w) and ŵ = v̂ − R v_r. The drag-model error
  therefore enters these wind estimates, but not N4's control term.
- The pseudo-measurement is h = w̄ + w_g. Its noise R is the per-axis variance of
  ŵ − w_true on the validation flights, at 1 Hz.

**DOB bandwidth.** ω_d ∈ {0.5, 1, 2, 5} rad/s, chosen on the training flights. The
criterion is the RMS of the DOB's wind-induced control d̂/g − R f_d(R'v̂)/(m g)
against the NN target. The DOB runs from t = 0 and acts only from t_det.

**ESO.** The ESO is not run separately. An ESO on the EKF velocity reproduces E0's own
drag acceleration after the loss, because v̂ is then propagated by the drag model. The
DOB uses the accelerometer, the only disturbance measurement independent of v̂.

## Network

- **Target** (user): y(t) = θ_cmd(t) − θ_cmd⁰(t), the wind-induced control.
  - θ_cmd⁰ comes from the same flight flown again with zero wind (w̄ = 0, gust 0):
    same seed, path, sensor noise, estimator and controller.
  - y is rotated into the heading frame.
- **Inputs:** the last 2 s at 5 Hz (10 samples), each in the heading frame (rotated
  by ψ̂). No true velocity.
  - accelerometer x, y (2);
  - gyro (3);
  - E0 tilt θ̂ (2);
  - E0 velocity v̂ (2);
  - the previous θ_cmd (2), the motor / thrust command.

  That is 110 inputs, standardized with the training means and std.
- **Network:** MLP 110 → 24 → 24 → 2, tanh, linear output: **3314 parameters**.
  - Plain MATLAB (no toolbox), forward and backward pass written out.
  - Training: mean-squared error, Adam (learning rate 1e-3, β = 0.9 / 0.999), batch
    256, at most 300 epochs.
  - Early stopping on the validation loss (patience 20), weights initialized from
    seed 1 (Xavier). All NUMERIC.
- **Use:** evaluated at 5 Hz and held in between.
- **Bound:** |Δθ_NN| ≤ b_N, the 99.9th percentile of |y| on the training set (radial
  clip), then the controller's tilt limit as before.

## Data

| set | seeds | flights | use |
|---|---|---|---|
| training | 91001–91100 | 100 × 300 s, each flown with and without wind | NN weights, input standardization, b_N, ω_d |
| validation | 91501–91520 | 20 × 300 s, the same | early stopping; R of the pseudo-measurements |
| test | 92101–92150 (amendment 1) | 50 | the results below; not used for anything else |

- **Training and validation flights:**
  - **Path:** random smooth paths. 10 s hover, then per axis a constant velocity
    plus three sinusoids, with random amplitude, frequency and phase.
    - Speed ≤ 8 m/s and acceleration ≤ 3 m/s² (scaled down when exceeded).
    - Heading ψ₀ ~ U[0, 2π), held.
  - **Wind:** mean speed U[0, 10] m/s, direction U[0, 2π), σ_u U[0.5, 3] m/s,
    altitude U[10, 50] m (covers the test wind).
  - **GNSS loss:** at U[150, 180] s, to the end of the flight. The network therefore
    also sees E0's velocity without GNSS.
  - **Estimator drag:** u ~ U[−1, 1] per flight.
- **Test flights:**
  - **Path:** the WP-S path (figure-eight with the heading held, then straight North
    at 5 m/s).
  - **Wind:** mean 7 m/s (CB Table III) in a direction U[0, 2π) per seed; σ_u =
    1.5 m/s, altitude 20 m (the params_default values).
- **Drag cases** (estimator D2 against truth), on the same test seeds:
  - **main:** u ~ U[−1, 1] per seed (CLAUDE.md, ±15 %);
  - **D−:** u = −1 (−15 %);
  - **D+:** u = +1 (+15 %).

  The network is trained once, in the main setting, and used unchanged in every case.

## Metrics (per test seed, at τ ∈ {30, 60, 120} s after t_loss; horizontal)

- **TSE** = |p − p_ref| (true position against the path).
- **NSE** = |p − p̂| (true against the method's estimate).
- **FTE** = |p̂ − p_ref|.
- TSE = NSE + FTE as vectors.
- **Per method and case:**
  - median and 95th percentile, with percentile-bootstrap 95 % CIs (2000 resamples,
    seed 1);
  - the paired reduction 1 − med(N4)/med(Nx), with a paired bootstrap CI.
- **Offline, on the validation and test flights:**
  - RMS error of Δθ_NN against the target and the share of variance explained;
  - RMS error of ŵ_N and ŵ_D against the true wind.
- **Logged per seed** (CLAUDE.md rule 7): t, x_true, x_hat, P_diag, events (t_loss,
  t_det, yaw triggers: none, retrodiction: none), params, seed.

## Decision (fixed now)

- **The NN is useful** if, in the main case, the paired 95 % CI of 1 − med TSE(N4) /
  med TSE(Nx) lies above 0 against every one of N0–N3, at both 60 s and 120 s.
- **It is robust to the drag-model error** if the same holds in D− and D+.
- **Otherwise** the report names the best method per time and case (lowest median
  TSE; ties when the CI includes 0), and whether the NN's gain is in NSE or FTE.
- **N = 50 is a development result** (CLAUDE.md). A reported result needs N = 200
  fresh seeds, and a real measured wind dataset later.

## Amendment 1 (2026-10-27, before any data generation or result)

**Trigger.** A development smoke test showed that a random mean-wind direction makes
the test path infeasible for part of the seeds.
- The test used seeds 92001 and 92002, with t_loss = 60 s, a 30 s outage, and N0, N2
  and N3 only (no network).
- With a 7 m/s headwind, the 5 m/s path needs more tilt than the 0.6 rad limit allows.
  The vehicle saturates, and FTE reached 80 m at 30 s.
- Training flights could likewise reach 18 m/s airspeed.

**Changes:**
- **Test wind direction:** p.wind.mean_dir = 30°, the direction of every earlier WP
  (WP-R … WP-S), instead of U[0, 2π).
- **Test seeds:** 92101–92150, instead of 92001–92050. 92001–92050 were touched by the
  smoke test and are not used.
- **Training and validation wind:** mean speed U[0, 8] m/s (was U[0, 10]).
- **Training and validation paths:** also scaled down until the mean airspeed
  |v_ref − w̄| ≤ 10 m/s on the check grid. The velocity is scaled about zero by
  bisection; with the wind cap, hover always satisfies it.
- **Clarification:** the pseudo-measurement noise R uses the validation samples after
  t_loss, where it is used.

Nothing else changes.

## Amendment 2 (2026-10-27, during the test run): diverged flights

**Trigger.** A test flight diverged at t = 548 s: one branch's estimate became NaN, and
the truth then ran away. The criterion had no rule for this.

**What had been seen.** Only one seed's numbers (92102, main case). No summary statistic
had been computed.

**Rule:**
- **Divergence.** A branch has diverged when its state is non-finite or the true ground
  speed exceeds 50 m/s. It stops there, and its TSE, NSE and FTE are infinite from then
  on. It takes the worst rank in the medians and percentiles, and in the paired
  bootstrap.
- **Counting.** Divergences are counted per method and case, and reported.
- **Non-finite wind estimates** of N1 and N4 are not fused; they are counted.
- **Training flights.** A divergence there is still an error (none occurred).

**Re-run.** The test runs restart from scratch with this rule. Nothing else changes.

## Not changed

Earlier WPs and their results. No tag; the MATLAB run is the user's.
