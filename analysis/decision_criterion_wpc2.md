# WP-C2 decision criterion (fixed before any result)

Fixed on 2026-10-18, before any WP-C2 number was computed. Base estimator: A1 of
WP-C (no c states, c·r as tilt noise; `analysis/decision_criterion_wpc.md`).
Development seeds 10001–10050 (N = 50). The setup is WP-R's unless a case changes
it. Nothing here changes Gate 2 or earlier WPs. The results will be in
`analysis/consistency_wpc2.md`.

## Criterion (user, verbatim)

Same three conditions as WP-C, gap vs the truth-model PCRB.

Per case:
1. NEES of the current horizontal position (2 dof, mean over N = 50) inside
   [1.48, 2.59] at ≥ 90 % of the 1 s points in (t_loss, t_loss + 120 s];
2. gap = (RMS error − truth-model PCRB)/truth-model PCRB ≤ 30 % at t_loss + 60 s
   and + 120 s;
3. median current position error ≥ 20 % below E0's at t_loss + 60 s and + 120 s.

These are read exactly as in WP-C. E0 and the truth-model PCRB are those of the
case's own scenario: same seeds, and the same truth path, which H1 and H3 change.

## Part 1: find the remaining b_a bias

One change at a time on A1, then the best combination. Reported per case:
- b_a residual at t_loss (m/s² and σ; medians);
- NEES in-band share;
- median position error at 60 / 120 s, and its reduction vs E0;
- gap to the truth-model PCRB;
- the three conditions.

- **A1.** The WP-C A1 on the WP-R data (reference).
- **H1: yaw sweeps also during the GNSS phase.**
  - Alternating ±180° at 30 °/s from t_loss − 2 sweep periods (12 s) onward,
    replacing the figure-eight's ±90° heading pattern. The position reference is
    unchanged.
  - The sweep phase at t_loss equals the baseline's, so the post-loss heading
    profile is unchanged. This is as in the Gate 2 diagnostic D2 (two periods
    before t_loss).
  - New truth data (new scenario); estimator A1.
- **H2: filter gust correlation time matched to Dryden.**
  - The filter's gust τ = L_u / max(V_air, V_min), evaluated each step from the
    estimated airspeed |v̂_r|, with L_u = 116 m and V_min = 2 m/s (PLAN.md and
    `params_default`). The filter's gust σ keeps its ±20 % draw.
  - Note: the truth gust is the Phase 2 OU with a fixed τ = L_u/7 m/s = 16.6 s. On
    the straight path (airspeed about 3.7 m/s) H2 therefore sets the filter's τ
    near 31 s, away from the truth. This is kept as specified.
- **H3: GNSS phase 2× longer.**
  - t_loss = 120 s instead of 60 s, with the same 120 s outage (run 240 s).
  - The straight line with GNSS lasts 70 s instead of 10 s; everything else is
    unchanged.
  - New truth data; estimator A1.
- **H4a: A1 without the added tilt noise** (q_c = 0; c held at 0 with zero
  covariance and no compensation).
- **H4b: A1 as an unscented filter.**
  - The E6 UKF (α = 1, β = 2, κ = 0, additive noise) on A1's model: c held at 0
    with zero covariance, and A1's tilt noise q_c r² added to the process noise,
    with r from the prior estimate.
- **H5: A1 with s, c and kd all held fixed.**
  - c as in A1. s and kd become consider parameters: the estimate is held at the
    nominal value (0 and 1), the prior covariance and cross-covariances are kept,
    and the gain is zero.
- **HC: the best combination.**
  - A change counts as helpful if, against A1 (same seeds), it:
    - lowers the median b_a residual at t_loss (m/s²) by ≥ 10 %, or raises the NEES
      share by ≥ 5 points; and
    - does not make the median current error worse than A1's by more than 10 % at
      either time.
  - HC = A1 with all helpful changes together. If both H4a and H4b are helpful,
    the one with the higher NEES share is used.
  - With fewer than two helpful changes, HC is not run, and the single helpful case
    (or A1) stands for it.

## Part 2: covariance overbounding

- **Best configuration.** Among A1, H1, H2, H3, H4a, H4b, H5 and HC, the one with
  the highest NEES share. Ties go to the lower median error at 60 s.
- **Inflation.** The horizontal position covariance is scaled by k² (k multiplies
  the standard deviations). The 95 % ellipse is d² = eᵀ(k²P)⁻¹e ≤ χ²₂(0.95) = 5.991.
- **Calibration on the development seeds.** k is the smallest value ≥ 1 for which
  ≥ 95 % of the 50 seeds are covered (at least 48 of 50) at both t_loss + 60 s and
  + 120 s:
  - k = max(1, sqrt(max over the two times of the 48th smallest NEES / 5.991));
  - the raw value (which may be below 1) is reported too.
- **Validation.** The best configuration is run on 50 fresh seeds (20001–20050),
  disjoint from the development seeds and the report seeds 1–200, with k fixed.
  - Reported: coverage at 60 s and 120 s, with Clopper–Pearson 95 % intervals.
  - Validated means coverage ≥ 95 % at both times.
  - Note: with a true coverage of exactly 95 %, 50 seeds show ≥ 48 only about half
    the time, so the interval is reported next to the point value.

## Not changed

Gate 2, earlier WPs and their results, `params_default.m`. No tag. The values above
are not tuned after seeing results; a change would be a new, separately committed
criterion.
