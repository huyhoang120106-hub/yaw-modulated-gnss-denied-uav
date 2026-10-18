# WP-C3 decision criterion (fixed before any result)

Fixed on 2026-10-18, before any WP-C3 number was computed.

- **Method configuration H1:** A1 (WP-C) in the H1 scenario of WP-C2, i.e. yaw
  sweeps ±180° at 30 °/s also during the GNSS phase, from t_loss − 48 s.
- **Seeds:** calibration on the development seeds 10001–10050 (the WP-C2 H1 runs,
  `results/wpc2_H1.mat`); validation on 200 fresh seeds 30001–30200, disjoint from
  every seed used so far.
- Nothing here changes Gate 2 or earlier WPs. The results will be in
  `analysis/overbound_wpc3.md`.

## Criterion (user, verbatim)

Coverage of the 95% position ellipse >= 95% at +60 and +120 s on 200 FRESH seeds
(30001-30200), with the lower 95% Clopper-Pearson bound >= 90%.

## How it is read (fixed with the criterion)

- **The 95 % position ellipse at τ = t − t_loss.**
  - It is d²(τ) = eᵀ (k(τ)² P_pp(τ))⁻¹ e ≤ χ²₂(0.95) = 5.991.
  - e is H1's horizontal position error and P_pp its horizontal position covariance.
  - k(τ) multiplies the standard deviations.
- **Coverage.** The share of the 200 fresh seeds with d² ≤ 5.991, at τ = 60 s and
  τ = 120 s.
- **Clopper–Pearson interval.** Two-sided 95 % (α = 0.05); the lower bound is the
  2.5 % beta quantile.
- **Success.** At both times, coverage ≥ 0.95 (at least 190 of 200) and the lower
  CP bound ≥ 0.90.

## 1. Calibration of k(τ) on the development seeds

- **Form.** Piecewise linear in τ, knots at τ = 0, 30, 60, 90, 120 s, each knot
  value ≥ 1 (inflation only).
- **Required value at each 1 s point.** For τ ∈ [0, 120] (121 points), k_req(τ) is
  the smallest k giving ≥ 95 % coverage of the 50 development seeds at that τ
  (at least 48 of 50): k_req(τ) = max(1, sqrt(d²₍₄₈₎(τ)/5.991)). Here d²₍₄₈₎ is
  the 48th smallest uninflated NEES-type statistic eᵀP_pp⁻¹e.
- **"Smallest k(τ)".** The knot values minimize their sum subject to k(τ) ≥ k_req(τ)
  at all 121 points.
  - This is a linear program in 5 variables. It is solved exactly on a 0.001 grid
    of knot values by dynamic programming over the knots, with values rounded up.
    No toolbox is needed.
- **Reported.** The knot values, k_req(τ), and the development coverage at 60 and
  120 s.

## 2. Validation on the 200 fresh seeds (k(τ) fixed)

- **Coverage and CP interval** at 60 s and 120 s; success as above.
- **T_safe** for corridor half-widths w ∈ {5, 15, 30, 50} m, per seed, from the
  inflated covariance. This is the onboard bound, read from the estimator only.
  - Bound: r95(τ) = k(τ) · sqrt(5.991 · λ_max(P_pp(τ))), the major semi-axis of
    the inflated 95 % ellipse (2.45 σ_max, as in WP1b).
  - T_safe(w) = the first 1 s point τ ∈ [0, 120] with r95(τ) ≥ w. If there is none,
    it is censored at > 120 s.
  - Reported: median and 10th / 90th percentiles over the seeds, and the share
    censored.
- **Continue/return rule and false confidence.**
  - The rule says "continue" while r95(τ) < w and "return" from T_safe(w) on.
  - False confidence: the true horizontal error |p̂ − p| exceeds w at some point
    with τ < T_safe(w) (the rule still says continue).
  - Reported per w:
    - the share of seeds with at least one such point (primary), with a CP
      interval;
    - the share of all continue points (seed × τ) that are such points.
  - The error is H1's navigation error, as if H1 flew the vehicle with perfect
    tracking (FTE = 0; ASSUMPTION). In all runs E0 flies and H1 replays the data.
  - "Outside the corridor" uses the full horizontal error against the half-width,
    as T_safe in WP1b does. This is conservative for a corridor that limits only
    the cross-track error.

## 3. H1 against E0 on the 200 fresh seeds

- Median current horizontal error of H1 and of E0 (the in-loop EKF of the same
  runs) at 60 s and 120 s, with percentile bootstrap 95 % intervals (2000
  resamples of the seeds, seed 1).
- The paired reduction 1 − median(H1)/median(E0), with its paired bootstrap
  interval.

## Not changed

Gate 2, earlier WPs and their results, `params_default.m`, the H1 configuration
(no retuning). No tag. The values above are not tuned after seeing results; a change
would be a new, separately committed criterion.
