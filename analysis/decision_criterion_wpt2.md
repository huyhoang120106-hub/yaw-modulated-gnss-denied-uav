# WP-T2 decision criterion (fixed before any result)

Fixed on 2026-10-19, before any WP-T2 number was computed.

- **Builds on WP-T** (`analysis/decision_criterion_wpt.md`): the same H1 method, the
  same 9-cell grid and the same IMU-level definitions (G0, G1, G2). Its configuration
  and code are unchanged.
- **Not changed:** earlier results and reports (WP-T included), Gate 2 and
  `params_default.m`.
- **Results:** `analysis/wpt2.md`.

## Requests (user, verbatim)

1. Robust calibration: calibrate k(t) on 300 dev seeds (10001-10300) using a conservative
   quantile (one-sided 95% upper confidence bound of the 95% error quantile, order-statistic
   method), per cell. Validate on 200 NEW fresh seeds (50001-50200), never seen before.
   Pass = coverage >= 95% with CP lower bound >= 90% at +60 and +120 s.
   Same 9-cell grid as WP-T. Report T_safe (5/15/30/50 m) and false-confidence rate.

2. Yaw contribution: for each IMU level, same estimator, compare
   "yaw sweeps in GNSS phase" vs "fixed heading in GNSS phase" (state clearly what E0
   includes). Report the error difference at 60/120 s with bootstrap CI.

3. G2 diagnosis: why is H1 worse than E0 with thermal gyro drift? Test A1 tilt noise on/off,
   c states on/off, and yaw-in-GNSS-phase on/off at sigma_u = 1.5. Report which one causes it.

## Part 1: robust calibration (how it is read)

- **Cells:** the 9 WP-T cells. σ_u ∈ {0.5, 1.0, 1.5, 2.5} m/s × {G1, G0}, plus G2 at
  1.5 m/s. Scenario H1, estimator A1.
- **Development data: 300 seeds, 10001–10300.**
  - Seeds 10001–10050 are the existing WP-T development runs, the same code
    (`results/wpt_<cell>_dev.mat`; `results/wpc2_H1.mat` for G1 at 1.5 m/s).
  - Seeds 10051–10300 are new runs.
- **The conservative quantile is an order statistic.**
  - At each 1 s point τ ∈ [0, 120] s after t_loss, take the uninflated
    d²(τ) = eᵀP_pp⁻¹e of the 300 seeds, sorted.
  - The one-sided 95 % upper confidence bound of their 95 % quantile is the r-th
    smallest value. r is the smallest rank with P(Binomial(300, 0.95) ≤ r − 1) ≥ 0.95.
    This gives **r = 292**, with confidence 0.966 (rank 291 gives 0.935).
  - Distribution-free: X₍₂₉₂₎ ≥ q₀.₉₅ with probability ≥ 0.95.
- **k(τ).**
  - The per-point requirement is k_req(τ) = max(1, sqrt(d²₍₂₉₂₎(τ)/5.991)).
  - k(t) is piecewise linear with knots at 0, 30, 60, 90 and 120 s.
  - The knot values minimize their sum subject to k ≥ k_req at every 1 s point, on a
    0.001 grid (`wpc3_knots`). This is the WP-C3 procedure with only the rank
    changed.
- **Validation on 200 new fresh seeds, 50001–50200.**
  - They are disjoint from every seed used so far: 1–200, 10001–10050, 20001–20050,
    30001–30200 and 40001–40100. They are also disjoint from the new development
    seeds.
  - k(t) is fixed before any fresh run is looked at.
- **A cell passes** when, at both τ = 60 s and 120 s, coverage (d²/k² ≤ 5.991) is
  ≥ 0.95 and the two-sided 95 % Clopper–Pearson lower bound is ≥ 0.90.
  - With n = 200 that means at least 190 of 200 covered: 189/200 gives a lower bound
    of 0.904 but coverage 0.945.
  - At a true coverage of exactly 95 %, a cell shows ≥ 190/200 with probability 0.58.
  - **There is no recalibration in WP-T2.** A failing cell is reported as failing.
- **Reported per cell:**
  - the knot values;
  - development coverage at 60 and 120 s;
  - fresh coverage with its CP interval, and pass or fail;
  - T_safe for w ∈ {5, 15, 30, 50} m, as median, IQR and share censored;
  - the false-confidence rate per w (share of seeds, CP interval; share of continue
    points).
  - All definitions are as in WP-C3 and WP-T. The error is H1's with FTE = 0
    (ASSUMPTION).
- **Also reported:**
  - H1 against E0 at 60 and 120 s on the fresh seeds, as WP-T;
  - the figure T_safe(50 m) against σ_u (`figures/fig_wpt_tsafe.m` on the WP-T2
    summary).

## Part 2: yaw contribution (how it is read)

- **Scenarios, σ_u = 1.5 m/s, one per IMU level (G0, G1, G2).**
  - **Sweeps in the GNSS phase (H1):** alternating ±180° at 30 °/s from t_loss − 48 s,
    the H1 scenario of WP-C2.
  - **Fixed heading in the GNSS phase (F):** the heading is held at ψ₀ during the
    whole GNSS phase (`traj.yaw_amp = 0`). The position path is unchanged, including
    the figure-eight.
    - F differs from the WP-R base scenario, whose figure-eight has a ±90° heading
      manoeuvre.
  - After t_loss both scenarios fly the same alternating sweeps, starting at t_loss
    from ψ₀. Only the heading before t_loss differs.
- **Seeds:** 200, 10101–10300, the same in both scenarios. The H1 arm is part of the
  Part 1 development runs; the F arm is new runs.
- **"Same estimator."** The comparison is made with A1, H1's estimator, in both
  scenarios. It is also made with E0, reported separately.
- **What E0 includes.**
  - E0 is the in-loop 23-state EKF of every run. It estimates s, c (S_xz, S_yz) and
    kd, and has no added tilt noise.
  - E0 flies the vehicle, so it flies the same heading profile as the scenario: in H1
    runs it also has the GNSS-phase sweeps.
  - So WP-T's "H1 against E0" compared two estimators on the same sweep data. It did
    not measure the effect of the sweeps.
- **Reported per level and estimator:**
  - the median current horizontal error of each scenario at 60 and 120 s, with
    percentile-bootstrap 95 % CIs;
  - the paired difference med(F) − med(H1) [m];
  - the paired reduction 1 − med(H1)/med(F).
  - Each with its paired bootstrap 95 % CI: 2000 resamples of the seeds, seed 1.
- **Reading.** The sweeps help when the reduction's CI lies above 0, hurt when it
  lies below 0, and are inconclusive otherwise.

## Part 3: G2 diagnosis (how it is read)

- **Data:** G2, σ_u = 1.5 m/s, seeds 10101–10300, both scenarios of Part 2.
- **Factorial 2 × 2 × 2.**
  - **c states:**
    - on: c estimated with its ICM prior, as in E0;
    - off: c held at 0 with zero covariance, as in A1.
  - **A1 tilt noise q_c·r²:**
    - on: as in A1;
    - off: none.
  - **Yaw in the GNSS phase:** on is scenario H1, off is scenario F.
- **The four estimators per scenario:**

  | estimator | c states | tilt noise |
  |---|---|---|
  | E0 (in-loop) | on | off |
  | A1 | off | on |
  | H4a (WP-C2 name) | off | off |
  | Ct (new) | on | on |

  - Ct adds the tilt noise to E0. It is implemented as an option of `wpc_step` that
    leaves every earlier estimator unchanged.
- **The gap** is G = 1 − med(E0)/med(A1) in scenario H1, at 60 and 120 s, with its
  paired bootstrap CI. It is positive when H1 is worse than E0.
- **Single switches, from H1 (A1 in scenario H1) toward E0:**
  - **tilt noise off:** H4a in scenario H1, against E0 in scenario H1;
  - **c states on:** Ct in scenario H1, against E0 in scenario H1;
  - **yaw in the GNSS phase off:** A1 in scenario F, against E0 in scenario F.
- **A factor "causes it"** when its single switch removes the gap.
  - Removing the gap means the residual gap's CI includes 0 or lies below 0 at both
    60 s and 120 s, where the original gap's CI lies above 0 at that time.
  - If no single switch removes it, the cause is reported as an interaction, with
    the full factorial.
  - If the gap itself is not significant on these seeds (its CI includes 0 at both
    times), that is reported and there is nothing to attribute.
- **Reported:**
  - the median error of all 8 combinations at 60 and 120 s, with CIs;
  - the gap and the three residual gaps, with CIs;
  - the conclusion by the rule above.
  - Context, not part of the rule: the same factorial on G1 with the same seeds, where
    WP-T found H1 better than E0. Its runs come at the cost of two extra estimator
    passes.

## Cost

- **Runs:**
  - Part 1: 9 × 250 new development runs and 9 × 200 fresh runs.
  - Part 2: 3 × 200 F runs.
  - Part 3 adds two estimator passes to the G1 and G2 runs at σ_u = 1.5 m/s.
- **Total:** about 4650 runs, roughly 37 h on 4 Octave processes.

## Not changed

Earlier WPs and their results, Gate 2, `params_default.m`, the H1 configuration. No
tag. The values above are not tuned after seeing results; a change would be a new,
separately committed criterion.
