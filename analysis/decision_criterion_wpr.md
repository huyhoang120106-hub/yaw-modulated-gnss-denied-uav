# WP-R decision criterion (fixed before any result)

Fixed on 2026-10-18, before any WP-R number was computed. Question: **does online
retrodiction improve the CURRENT position estimate, or only the past path?**
It is a go/no-go for C3 (PLAN.md H3), evaluated by Monte Carlo. Nothing here
changes Gate 2, WP1 or WP1b. The results will be in `analysis/retrodiction_wpr.md`.

## Criterion (user, verbatim)

- "useful" = current horizontal position error >= 20% lower than EKF (median, N = 50
  dev seeds) at t_loss + 60 s and + 120 s.
- gap to bound = (RMS error - position PCRB) / PCRB. If the best model-based
  estimator has gap <= 20%: no learning component. No NN in this session.

## How it is read (fixed with the criterion)

- **Current horizontal position error** of estimator Ei at time t: |p̂_Ei(t) − p(t)|,
  the estimate the vehicle would act on at t (after any retrodiction run at t).
  It is the estimation error (NSE), not the tracking error.
- **Useful.** For each seed take the current error at t_loss + 60 s and + 120 s.
  Ei is useful if 1 − median(Ei)/median(E0) ≥ 0.20 at **both** times (median over
  the same N = 50 seeds). The paired per-seed ratio, with a bootstrap 95 % interval,
  is reported next to it and does not change the class.
- **Past-path RMS** at t: RMS over [t_loss, t] (1 s grid) of the horizontal error of
  the estimator's best estimate of the past at t: the smoothed path for E1, E2, E3,
  E5 (after the run at t), the filtered path for E0, E4, E6. Median over seeds.
- **Position PCRB** at t: sqrt(mean over seeds of P_NN + P_EE), P the posterior
  CRB of the WP-R estimator state model (below) linearized along each seed's true
  trajectory with the true drag and gust parameters (as WP1/WP1b: Riccati
  recursion of the linearized consistent filter). **RMS error** = sqrt(mean over
  seeds of |p̂ − p|²). Gap = (RMS − PCRB)/PCRB, at 60 s and 120 s.
- **Learning component.** The best model-based estimator at a time is the one of
  E0–E6 with the lowest RMS current error. If its gap is ≤ 20 % at **both** times:
  no learning component. Otherwise: a learning component is not excluded (decided
  later; no neural network in this session).
- **Conclusion (one line).**
  - "Retrodiction helps the current position" if at least one of E1, E2, E3, E5 is
    useful.
  - Otherwise "retrodiction helps only the past path" if the best of E1, E2, E3, E5
    has a median past-path RMS ≥ 20 % below E0's at both times.
  - Otherwise "retrodiction helps neither".
  - E4 and E6 are not retrodiction. Their useful flag is reported; they enter only
    the choice of the best model-based estimator.
- **Also reported per estimator:** RMS current error, NEES of the current horizontal
  position (2 dof; mean over seeds, 95 % band of the mean for N = 50:
  [χ²₀.₀₂₅(100), χ²₀.₉₇₅(100)]/50 = [1.48, 2.59]), runtime (filter ms per step,
  seconds per smoother run, total per run; GNU Octave 8.4 on this machine, so
  relative values only), trigger rate and median trigger time for E2/E3.

## Setup (fixed with the criterion)

All values with their source tags in `experiments/wpr/wpr_params.m`.

- **Truth.** Phase 2 2D model (`p2d_truth_step`): CB quadratic drag, mean wind 7 m/s,
  OU gust (σ_u = 1.5 m/s, τ = 16.6 s), linearized attitude, IMU scale factors and
  cross-axis drawn per run within the ICM-20689 datasheet (as Phase 2).
- **IMU level G1** (Rudyk et al. 2020, as WP1b-sourced): gyro turn-on bias drawn
  uniform within the ICM-20689 tolerance (±5 °/s), plus a first-order Gauss–Markov
  bias per axis, σ = 0.002449 °/s, τ = 100 s, stationary from t = 0; no gyro
  thermal drift. Accelerometer: turn-on bias uniform within ±80 mg, thermal drift =
  datasheet coefficient × ΔT (ΔT = 2 °C, linear over the outage), as Phase 2 and G1.
  White noise: ICM-20689 datasheet.
- **Path.** Before t_loss = 60 s: the Phase 2 figure-eight with its ±90° heading
  manoeuvre (5–50 s, GNSS on), then straight North: minimum-jerk speed-up from rest
  to 5 m/s over 50–55 s, then 5 m/s. After t_loss: the same straight line, with
  alternating yaw sweeps ±180° at 30 °/s (period 24 s) from t_loss. No GNSS after
  t_loss. Run length t_loss + 120 s.
- **Closed loop.** The Phase 2 controller flies on the E0 estimate. Every other
  estimator runs on the same recorded sensor data (gyro, accelerometer,
  magnetometer, GNSS before t_loss), so all of them see the same truth and noise
  (common random numbers; CLAUDE.md rule 4). No estimator reads the truth (rule 5).
- **Seeds.** Development seeds p.proto2d.mc.dev_seed0 + 0..49 (10001–10050).

## Estimator state model (shared by E0–E6 and the PCRB)

The Phase 2 EKF state (18: p, v, tilt, heading, b_a x/y, b_g x/y/z, mean wind,
gust, GNSS error) plus five constant states that the truth draws per run and that
matter on this path:
- gyro z scale factor S_zz and the x, y response to the yaw rate S_xz, S_yz (the D3
  states of the Gate 2 diagnostics; under ±180° sweeps they set the tilt leak);
- drag scale k_x, k_y on the estimator's D2 (the truth D2 differs by up to ±15 %).
Total 23 states. The drag-model error therefore enters through k, not as extra white
accelerometer noise. Remaining unmodelled truth terms: the other gyro and
accelerometer scale/cross-axis entries (covered by the Phase 2 accelerometer model
noise), the gust-model mismatch (±20 %), the gyro Gauss–Markov bias (a random walk
of the same intensity 2σ²/τ in the estimator). This is a WP-R choice (ASSUMPTION),
made so that the "best model-based estimator" models every constant the truth
draws; the Phase 2 18-state EKF is run as an extra logged row (E0-P2) and does not
enter any decision.

## Estimators

- **E0 EKF.** The 23-state EKF (Phase 2 equations plus the five states).
- **E1 EKF + RTS on [t_loss, t_now].** Rauch–Tung–Striebel smoother on the stored
  E0 quantities (Φ, P⁻, P⁺, x⁻, x⁺) at each evaluation time. Sanity: its current
  estimate equals E0 (the smoother end point is the filtered estimate); checked to
  rounding.
- **E2 iterated smoother.** E0 plus a Gauss–Newton (iterated Kalman) smoother on
  [t_loss, t_now]: prior at t_loss = E0's filtered state and covariance; first pass
  linearized along the filtered path, then 2 re-linearizations along the smoothed
  past (3 passes). Triggered at the first check (every 1 s from t_loss) at which
  sqrt(tr P_ba) ≤ γ_off, γ_off = √2 × 0.05 m/s² (PLAN.md residual accelerometer
  bias 1σ = 0.05 m/s², two axes). After the trigger it runs again at each
  evaluation time. Each run replaces the filter's current state and covariance by
  the smoother's end values, and the EKF continues from them. No forced trigger:
  a run that never triggers stays E0.
- **E3 = E2, but the EKF does not estimate the accelerometer bias before the
  trigger** (Schmidt consider filter on b_a from t = 0: the covariance carries b_a
  and its cross-covariances, the gain on b_a is zero). The gyro bias is estimated
  as in E0. The trigger reads a shadow covariance that starts at t_loss from E3's
  covariance and does update b_a. At the trigger the smoother (as E2, prior at
  t_loss from E3) estimates b_a from the post-loss data only; afterwards the EKF
  estimates b_a.
- **E4 IEKF (Chen & Bai style) = baseline B3.** 2D right-invariant "imperfect"
  IEKF: heading and the world-frame vectors (v, p, tilt, mean wind, gust) on
  SE_5(2), the other states Euclidean; error ξ_u = û − R(δψ)u; covariance in ξ;
  correction through the group exponential. GNSS dropped after t_loss. CB's filter
  is 3D (SE(3)-type) with its own state; this is its 2D analogue on the Phase 2
  model, not a re-implementation of CB.
- **E5 sliding-window MAP over [t_loss, t_now].** Gauss–Newton on the MAP cost of
  the same model (prior at t_loss from E0, process and measurement residuals),
  step halving when the cost rises, to a relative cost change < 1e-6 or 10
  iterations; run every 10 s from t_loss + 10 s (so at both evaluation times),
  without a trigger; each run replaces the filter's current state and covariance.
- **E6 UKF.** Unscented Kalman filter on the same 23-state model (scaled
  unscented transform, α = 1, β = 2, κ = 0; additive noise).

## Not changed

Gate 2 and its thresholds, WP1/WP1b classes, `params_default.m`. No tag. The
values above are not tuned after seeing results; a change would be a new,
separately committed criterion.
