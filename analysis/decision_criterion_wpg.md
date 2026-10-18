# WP-G decision criterion (fixed before any result)

Fixed on 2026-10-18, before any WP-G number was computed. Goal: a gust-consistent
drag-aided estimator that fixes the inconsistency found in WP-R (biased b_a at
t_loss, drifting kd). Same setup, seeds and PCRB as WP-R
(`analysis/decision_criterion_wpr.md`). Nothing here changes Gate 2, WP1, WP1b or
WP-R. The results will be in `analysis/gust_consistent_wpg.md`.

## Criterion (user, verbatim)

success = NEES inside the 95% band >= 90% of time AND gap to position PCRB <= 30%
at t_loss + 60/120 s AND current position error >= 20% lower than E0 (median, N = 50).

## How it is read (fixed with the criterion)

- Each of G1, G2, G3 is judged on its own. **WP-G succeeds** if at least one of
  them meets all three conditions.
- **NEES condition.** NEES of the current horizontal position (2 dof). For each
  time, take the mean over the N = 50 seeds and test it against the 95 % band of
  that mean: [χ²₀.₀₂₅(100), χ²₀.₉₇₅(100)]/50 = [1.48, 2.59] (as WP-R). Count the
  1 s grid points in (t_loss, t_loss + 120 s] (120 points) that fall inside the
  band. The condition holds if the share is ≥ 90 %.
- **Gap condition.**
  - Gap = (RMS error − PCRB)/PCRB, computed at t_loss + 60 s and + 120 s.
  - RMS error = sqrt(mean over seeds of |p̂ − p|²).
  - PCRB = the WP-R position PCRB: the same 23-state model linearized along each
    seed's truth, sqrt(mean over seeds of P_NN + P_EE). It is recomputed for the
    same seeds and is identical to WP-R.
  - The condition holds if gap ≤ 30 % at both times. A negative gap counts as
    satisfied and is flagged in the report: it means the estimator beats that
    model's bound.
- **Error condition.** 1 − median(G)/median(E0) ≥ 0.20 at t_loss + 60 s **and**
  + 120 s. The median is the current horizontal position error |p̂ − p| over the
  same 50 seeds, as in WP-R "useful".
- **Also reported per estimator:**
  - residual b_a at t_loss, |b̂_a − b_a| / sqrt(tr P_ba): median, and the share of
    seeds below 2;
  - kd error, max over the axes, at t_loss and at the end: median;
  - mean NEES at 60 / 120 s;
  - current-position error, median and RMS;
  - gap;
  - filter runtime (Octave).
- **Gusts-off check (required).** Switch the gust off in both the truth and the
  estimator model (σ_u → 0). G1 must then equal E0 to rounding. This is a test in
  `tests/test_wpg.m`, and the WP-G report also prints the largest difference.

## Setup

WP-R unchanged:
- truth, path, IMU level G1, seeds 10001–10050;
- E0 in the loop, all other estimators on the recorded data;
- PCRB along the truth.

E0 is the WP-R E0 and E4 the WP-R E4 (2D IEKF, B3 analogue), recomputed on the same
data. All G estimators keep E0's 23 states and noise model except where stated.

## Estimators

- **G1: expected drag under gusts.**
  - The accelerometer model uses the gust-averaged drag E[f_d(v_r)]/m + b_a. Here
    v_r ~ N(v̂_r, Σ_gust), with Σ_gust = Rᵀ P_wg R: the filter's predicted gust
    covariance, rotated into the body frame.
  - The mean is taken by an unscented transform over v_r: 5 points, κ = 1, so
    n + κ = 3.
  - State-dependent measurement noise: the gust-induced drag covariance from the
    same transform, minus its linear part A Σ_gust Aᵀ (already in H P Hᵀ), kept
    positive semidefinite, divided by m², and added to the accelerometer noise.
  - The Jacobian is E0's, at v̂_r. With Σ_gust = 0, G1 is E0.
- **G2 = G1 + mean wind as OU after t_loss.**
  - At t_loss an anchor state a (2) is added: a = ŵ_bar, carrying ŵ_bar's
    covariance and cross-covariances (a is constant; its uncertainty is the
    GNSS-phase wind uncertainty).
  - After t_loss the mean wind reverts to the anchor: ẇ_bar = −(w_bar − a)/τ_w +
    noise, with the same driving intensity as E0's random walk (q_wbar).
  - τ_w = 600 s (ASSUMPTION: a 10-minute mean-wind averaging period); the
    deviation has stationary std q_wbar·sqrt(τ_w/2) = 0.17 m/s.
  - Before t_loss the mean wind is a random walk, as E0. State count 25 after t_loss.
- **G3 = G2 + kd with a calibration prior.**
  - kd is a consider (Schmidt) parameter from t = 0: the estimate stays at the
    calibrated value 1, its prior uncertainty (σ = 0.15/√3, as E0) and
    cross-covariances stay in P, and the gain on kd is zero. It cannot drift.
- **Logged only (no decision): G3c = G3 + the gyro cross-axis states c (S_xz, S_yz)
  as consider parameters** (prior as E0, gain zero).
  - A pre-criterion diagnostic on 5 seeds, GNSS phase only, found that with gusts
    c drifts to about 6σ and biases b_a (5–6σ). This happens even when the truth c
    is zero and the drag and gust models are exact. With c fixed, b_a is
    consistent (1.5σ).
  - This corrects the WP-R report, which named the gust–drag rectification alone.
  - G3c tests that channel. It does not enter the success decision.

## Not changed

Gate 2 and its thresholds, WP1/WP1b/WP-R results and classes, `params_default.m`,
the WP-R estimators. No tag. The values above are not tuned after seeing results;
a change would be a new, separately committed criterion.
