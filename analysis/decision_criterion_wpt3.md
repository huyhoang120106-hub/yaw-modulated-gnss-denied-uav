# WP-T3 decision criterion (fixed before any result)

Fixed on 2026-10-21, before any WP-T3 number was computed.

- **Builds on WP-T2** (`analysis/decision_criterion_wpt2.md`): the same 9-cell grid,
  IMU levels, H1 scenario and code.
- **Not changed:** earlier results and reports, Gate 2 and `params_default.m`.
- **Results:** `analysis/wpt3.md`.

## Requests (user, verbatim)

1. Hybrid estimator A1h: A1 with the added tilt noise OFF before t_loss and ON after.
   Compare A1h vs E0 vs A1, all with GNSS-phase sweeps, at sigma_u = 1.5 for G0/G1/G2
   (200 paired seeds 10101-10300). Expected: A1h >= best of E0 and A1 at 60 and 120 s.

2. Tail-robust overbound (using A1h if it wins, else H1):
   calibrate k(t) per cell on 300 dev seeds with a margin for heavy tails: rank-based
   upper confidence bound of the 97.5% quantile (instead of 95%). Validate on 200 NEW
   fresh seeds (60001-60200), never used before. Same pass rule as WP-T2.
   Report coverage, T_safe (5/15/30/50 m), false-confidence rate per cell.

## Part 1: hybrid estimator A1h (how it is read)

- **A1h** is A1 (c held at 0 with zero covariance) whose added tilt noise q_c·r² is
  switched on only after t_loss.
  - The noise is zero for the filter steps up to and including the step that ends at
    t_loss (k ≤ k_loss), and A1's value for the steps after.
  - Before t_loss, A1h is therefore H4a of WP-C2 / WP-T2 (c held, no tilt noise).
  - Everything else is A1's.
  - It is implemented as an option of `wpc2_estimators` that leaves every earlier
    variant unchanged.
- **Data:** scenario H1 (GNSS-phase sweeps), σ_u = 1.5 m/s, seeds 10101–10300.
  E0 is the in-loop EKF of the same runs.
- **G0.** In G0 the tilt noise is zero by construction (q_c = σ_c²·T_leg with σ_c = 0),
  so A1h, A1 and E0 coincide exactly.
  - G0 is not rerun. Its numbers are those of the WP-T2 runs on these seeds, and the
    identity is checked in `tests/test_wpt3.m`.
- **G1 and G2 are rerun** on these seeds with A1 and A1h, so all three estimators
  come from the same runs. A1 is reproduced bit for bit, which is checked.
- **Reported per level, at 60 and 120 s:**
  - the median current horizontal error of E0, A1 and A1h, with percentile-bootstrap
    95 % CIs;
  - the paired reductions 1 − med(A1h)/med(E0) and 1 − med(A1h)/med(A1), with paired
    bootstrap 95 % CIs (2000 resamples, seed 1).
- **"A1h ≥ best of E0 and A1".**
  - At a given level and time, it holds when A1h is not significantly worse than
    either. Both upper CI bounds of 1 − med(A1h)/med(X) must be ≥ 0, for X = E0 and
    X = A1.
  - Where an interval lies entirely above 0, A1h is reported as significantly
    better.
- **A1h "wins"** when "A1h ≥ best" holds at both 60 s and 120 s in G1 and in G2. G0
  is a tie by construction.
  - If A1h wins, Part 2 uses A1h; otherwise it uses H1 (A1), as in WP-T2.

## Part 2: tail-robust overbound (how it is read)

- **Estimator:** A1h if it wins Part 1, else A1. Scenario H1. Same 9 cells.
- **Development data: 300 seeds, 10001–10300.**
  - With A1, these are the existing WP-T / WP-T2 development runs.
  - With A1h, the G1 and G2 cells are rerun with A1h. The G1 and G2 σ_u = 1.5 m/s
    cells reuse the Part 1 runs for seeds 10101–10300.
  - G0 needs no rerun, since A1h = A1 there.
- **The conservative quantile is an order statistic.**
  - It is the one-sided 95 % upper confidence bound of the **97.5 %** quantile of the
    uninflated d²(τ): the r-th smallest of the 300 values.
  - r is the smallest rank with P(Binomial(300, 0.975) ≤ r − 1) ≥ 0.95. This gives
    **r = 298**, with confidence 0.981 (rank 297 gives 0.943).
  - It is the WP-T2 procedure with only the quantile changed.
  - Per point: k_req(τ) = max(1, sqrt(d²₍₂₉₈₎(τ)/5.991)).
  - k(t) is piecewise linear with knots at 0, 30, 60, 90 and 120 s. The knot values
    minimize their sum subject to k ≥ k_req, on a 0.001 grid (`wpc3_knots`).
- **Validation on 200 new fresh seeds, 60001–60200.**
  - They are disjoint from every seed used so far (up to 50200).
  - k(t) is fixed before any fresh run is looked at.
- **Pass rule, as in WP-T2.** At both 60 s and 120 s, coverage ≥ 0.95 (at least
  190/200) and the lower CP bound ≥ 0.90. There is no recalibration.
- **Reported per cell:**
  - the knot values;
  - development and fresh coverage, with CP intervals, and pass or fail;
  - T_safe for w ∈ {5, 15, 30, 50} m, as median, IQR and share censored;
  - the false-confidence rate per w (share of seeds with a CP interval; share of
    continue points);
  - the estimator against E0 on the fresh seeds;
  - the figure T_safe(50 m) against σ_u.
  - All definitions are as in WP-T2. The error is the estimator's with FTE = 0
    (ASSUMPTION).

## Cost

- **Part 1:** 2 × 200 runs (G1, G2), with A1 and A1h.
- **Part 2:** 9 × 200 fresh runs, plus, if A1h wins, 5 × 300 − 2 × 200 = 1100
  development reruns (G1 × 4 and G2).
- **About 13 h** (A1) or **22 h** (A1h) more on 4 Octave processes.

## Not changed

Earlier WPs and their results, Gate 2, `params_default.m`, the H1 scenario. No tag. The
values above are not tuned after seeing results; a change would be a new, separately
committed criterion.
