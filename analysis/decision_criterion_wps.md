# WP-S decision criterion (fixed before any result)

Fixed on 2026-10-22, before any WP-S number was computed.

- **Builds on WP-T3** (`analysis/decision_criterion_wpt3.md`): the same 2D model,
  estimators (E0 in the loop, A1 in replay), IMU levels and overbound procedure.
- **Not changed:** earlier results, Gate 2, `params_default.m`, the estimators' models.
  Earlier reports only get the correction note below.
- **Results:** `analysis/wps.md`.

## Request (user, verbatim)

> WP-S: remove the hidden "known GNSS-loss time" assumption.
>
> Problem: in H1 (WP-C2, WP-C3, WP-T, WP-T2, WP-T3) the GNSS-phase yaw sweeps start at
> t_loss - 48 s, i.e. the vehicle "knows" when GNSS will be lost. In reality t_loss is
> random and unknown. Treat all H1 results as a BEST-CASE upper bound. Do not edit earlier
> reports; add a short correction note to each saying this.
>
> Commit analysis/decision_criterion_wps.md BEFORE any computation.
>
> Common setup: 2D model, sigma_u = 1.5 m/s, IMU levels G1 and G2, 200 paired seeds
> (70001-70200). t_loss is drawn uniformly in [120, 600] s of flight, independent of any
> sweep schedule. Sweeps after loss are triggered by detecting the loss (allowed).
>
> Part A - realistic sweep policies (estimators A1 and E0):
>   P0 no sweeps at all
>   P1 sweeps only after loss
>   P2 periodic sweeps in normal flight: one +/-180 deg, 30 deg/s cycle every
>      T in {60, 120, 300} s, plus sweeps after loss
>   P3 continuous slow alternating heading rotation in normal flight (10 deg/s), plus after loss
>   P4 sweeps triggered by a GNSS-degradation warning L in {5, 15, 30} s before loss,
>      plus after loss
>   H1 (old, known t_loss) as the best-case reference
> Report per policy: median error at 60/120 s after loss (bootstrap CI), gain vs P0 and
> vs E0-fixed-heading, fraction of the H1 gain retained, energy/heading cost, and error
> versus time since the last sweep.
>
> Part B - magnetometer: rerun P1 and the best of P2-P4 with the full 3-axis magnetometer
> in the estimator ON vs OFF (disturbance 0.5 and 2 deg). First state exactly what the
> current estimator uses from the magnetometer.
>
> Part C - redo the safety results with the best REALISTIC policy from Part A
> (by 120 s error, ties -> lower cost): repeat the WP-T3 procedure unchanged
> (rank-298-of-300 k(t), 300 dev seeds 70201-70500, 200 new fresh seeds 70501-70700,
> same 9-cell grid, same pass rule). Report coverage, T_safe (5/15/30/50 m),
> false-confidence rate.
>
> Part D - one summary table replacing the old headline numbers: error at 120 s for
> E0-fixed-heading vs the chosen realistic policy (+ best estimator per IMU level),
> next to the old H1 best case.

## Correction note on the earlier reports

The note below is added at the top of each earlier H1 report. Nothing else in those
files changes.
- `analysis/consistency_wpc2.md` (WP-C2)
- `analysis/overbound_wpc3.md` (WP-C3)
- `analysis/regime_map_wpt.md` (WP-T)
- `analysis/wpt2.md` (WP-T2)
- `analysis/wpt3.md` (WP-T3)

> **Correction (WP-S, 2026-10-22).** In H1 the GNSS-phase yaw sweeps start at
> t_loss − 48 s, so the vehicle "knows" when GNSS will be lost. In practice t_loss is
> random and unknown. Every H1 result in this report is therefore a best-case upper
> bound, not a realistic result. Results without this assumption: `analysis/wps.md`.

## Common setup (how it is read)

- **Model.** The 2D model of WP-R … WP-T3.
  - Truth `P2D_TRUTH_STEP`; E0 is in the loop and flies the vehicle; A1 runs in
    replay on the recorded data.
  - IMU levels G1 and G2 as in WP-T (`WPT_LEVEL`). σ_u = 1.5 m/s.
  - Estimator parameters are unchanged.
- **Path.** The WP-R path:
  - hover;
  - the figure-eight from 5 to 50 s;
  - a minimum-jerk speed-up to 5 m/s over 50–55 s;
  - straight North until the end of the flight.
  - **Change from the earlier base scenario:** the heading is held at ψ₀ through the
    figure-eight (its ±90° heading manoeuvre is removed, as in scenario F of WP-T2).
    So P0 has no heading change at all, and every policy adds its own heading
    schedule to the same base.
- **Loss time.**
  - Per seed, t_loss = 120 s + 480 s · u, with u ~ U(0, 1), rounded to the 5 ms filter
    step.
  - u is drawn from the run's `RAND_STREAM(seed)` after every other draw.
  - The noise sequences are drawn for the longest flight (600 + 120 s), so all draws
    are the same whatever t_loss is.
  - All policies share the seed, hence the same t_loss and the same noise: the runs
    are paired.
  - The flight ends at t_loss + 120 s.
- **Detection.**
  - The loss is detected at the first GNSS epoch without a fix: t_det = the first
    multiple of 0.2 s at or after t_loss (latency ≤ 0.2 s). Sweeps after the loss
    start at t_det.
  - The heading schedule before t_det of P0–P3 does not depend on t_loss. This is
    checked in the tests: the same reference for two different t_loss.
- **Sweeps after the loss.**
  - Alternating ±180° at 30°/s (`YAW_POLICY('alternating')`, period 24 s), as in
    every earlier WP.
  - A policy already rotating at t_det continues from its current heading and
    direction (phase-continuous, no heading jump), at 30°/s from t_det.
  - P0 holds ψ₀ after the loss too.
- **Unchanged models.**
  - The G2 temperature ramp starts at t_loss, as before (model unchanged).
  - In Part A and Part C the magnetometer is as in every earlier WP: heading only,
    disturbance 0.

## Part A: sweep policies

Each policy is the heading reference before and after the loss.

| policy | before t_det (normal flight) | from t_det |
|---|---|---|
| P0 | ψ₀ | ψ₀ (no sweeps at all) |
| P1 | ψ₀ | sweeps |
| P2(T), T ∈ {60, 120, 300} s | ψ₀, plus one cycle ψ₀ → +180° → −180° → ψ₀ at 30°/s (24 s) starting at flight time nT, n = 1, 2, … | sweeps (a cycle in progress continues) |
| P3 | alternating ±180° at 10°/s from t = 0 (period 72 s) | sweeps at 30°/s, from the current heading and direction |
| P4(L), L ∈ {5, 15, 30} s | ψ₀ until the warning at t_loss − L, then sweeps at 30°/s | sweeps continue |
| H1 (old) | ψ₀ until t_loss − 48 s, then sweeps (= P4 with L = 48 s, known t_loss) | sweeps continue |

- **P4's warning is perfect**: it always comes exactly L s before the loss, with no
  false alarms and no misses. Its cost below ignores false alarms. This is a best case
  for P4.
- **Definitions that coincide.** If t_loss < T, P2(T) has no cycle before the loss
  and coincides with P1. H1 coincides with P4(48 s). Both identities are tested.
- **Estimators.**
  - A1: c held, tilt noise q_c·r², WP-C … WP-T3.
  - E0: in the loop; flies every run.
- **Error.** e(τ) = |p̂ − p|, the current horizontal position error at τ = 60 s and
  120 s after t_loss (not after t_det).

**Reported per policy, level and estimator:**
- **Median e(60), e(120)** with percentile-bootstrap 95 % CIs: 2000 resamples of the
  seeds, seed 1, as in WP-T3.
- **Gain vs P0:** 1 − med(X, P)/med(X, P0), the same estimator X, with a paired
  bootstrap CI.
- **Gain vs E0-fixed-heading.**
  - E0-fixed-heading is defined as E0 under P0: heading ψ₀ for the whole flight and
    the outage.
  - Gain = 1 − med(X, P)/med(E0, P0), with a paired CI.
- **Fraction of the H1 gain retained:**
  ρ = (med(X, P0) − med(X, P)) / (med(X, P0) − med(X, H1)), with a paired bootstrap
  CI.
  - It is reported only where H1's gain vs P0 is significant (its CI excludes 0);
    otherwise "n/a".
- **Cost.** Computed from the heading reference over the flight before t_det, per
  seed, then averaged over the seeds:
  - **duty:** the share of the time with ψ̇_ref ≠ 0;
  - **rotation:** ∫|ψ̇_ref| dt per hour of flight [rev/h];
  - **heading deviation:** the RMS of wrap(ψ_ref − ψ₀) [deg], a pointing cost for
    a payload;
  - **yaw energy proxy:** Σ ½ J_zz |Δ(ψ̇_ref²)| per hour [J/h], the kinetic energy to
    start and stop the rotations, with J_zz = `p.uav.J(3,3)` (ASSUMPTION, frame
    geometry).
    - It leaves out the rotor-drag torque during steady rotation, which is not in
      the 2D model (NO_SOURCE).
  - The cost after the loss (the first 120 s) is reported separately. It is the same
    for P1–P4 and H1, and zero for P0.
- **Error vs time since the last sweep.**
  - s = t_loss − t_last, where t_last = the last time ≤ t_loss with ψ̇_ref ≠ 0. s = 0
    when rotating at t_loss, and "none" without any rotation before t_loss.
  - Reported for P2 (pooled over T, and per T), in bins s ∈ [0, 30), [30, 60),
    [60, 120), [120, 300] s and "none". For each bin:
    - the number of seeds;
    - med e(60), e(120) of P2;
    - med of P1 on the same seeds;
    - the paired reduction 1 − P2/P1, with a CI.
  - Also a figure: per-seed e(120) of P2 / P1 against s.
  - P3, P4 and H1 have s = 0 by construction; P0 and P1 have none.

**Choice of the best realistic policy** (used by Parts B and C):
- **Candidates:** P0, P1, P2(60/120/300), P3, P4(5/15/30). H1 is excluded.
- **Score:** A1's median e(120). A1 is used because Part C repeats the WP-T3
  procedure, whose estimator is A1.
  - Combined over the levels as the geometric mean over {G1, G2} of
    med(A1, P, 120 s)/med(A1, P0, 120 s). The best policy B has the lowest score.
- **Tie.** Policy P ties with B if, in both G1 and G2, the paired 95 % CI of
  1 − med(A1, B)/med(A1, P) at 120 s has a lower bound ≤ 0 (B is not significantly
  better).
- **Lower cost** among B and its ties:
  1. the smallest mean rotation before t_det [rev/h];
  2. then the smallest rotation after the loss;
  3. then the smallest RMS heading deviation.
- **Part B's "best of P2–P4"** uses the same rule restricted to P2(60/120/300), P3
  and P4(5/15/30).

## Part B: magnetometer

**What the current estimator uses** (E0 and A1, every WP so far; `WPR_MEAS`, `P2D_EKF_MODEL`):
- **One scalar heading pseudo-measurement:** z = ψ + δ_ψ + n, with h(x) = ψ,
  H = e_ψ and σ = 0.5° (`p.mag.heading_noise`), white.
  - It is applied at every filter step (200 Hz), stacked with the two accelerometer
    rows.
  - The initial heading also comes from the first such sample (`WPR_INIT`).
- **Disturbance:** δ_ψ = `p.mag.disturbance` = 0 in every run so far.
- **Nothing else.** The field inclination and vector (`p.mag.B_ned`) are not used, so
  the magnetometer gives no tilt information.

**Truth for Part B:**
- **Disturbance.** The measured field direction is the true unit field B_n
  (inclination 30°, `p.mag.B_ned`) rotated by a constant angle δ ∈ {0.5°, 2°}.
  - The rotation axis is perpendicular to B_n, at an azimuth α ~ U[0, 2π) per seed,
    drawn after every other draw.
  - So δ is exactly the angle between the disturbed and the true field (ASSUMPTION,
    constant over the run).
- **3-axis reading.** m = R_nbᵀ B̃_n + n_m, with n_m white per axis and
  σ_m = 0.5°·cos 30° (unit field).
  - This makes the heading noise of the horizontal field equal to the current 0.5°
    (ASSUMPTION).
  - R_nb is the exact attitude of the 2D truth: body z = (−θ_N, −θ_E, 1)/√(1 + |θ|²);
    body x = (cos ψ, sin ψ, 0) made orthogonal to body z.
- **Heading channel** (used by OFF): z = ψ + δ_ψ + n, as now. Here δ_ψ is the heading
  of the horizontal part of B̃_n, so OFF sees the same disturbance through its
  heading.

**Estimators:**
- **OFF:** the current estimator, unchanged.
- **ON:** the heading row is replaced by the 3 rows h(x) = R_nb(θ, ψ)ᵀ B_n (the
  undisturbed field), with R = σ_m² I₃, at the same rate. Everything else is
  unchanged.
  - Neither ON nor OFF models δ; the current heading channel does not either.
  - An estimator with a magnetic-disturbance state is not part of WP-S.

**Runs:**
- Policies P1 and the best of P2–P4 (rule above). G1 and G2, σ_u = 1.5 m/s, seeds
  70001–70200 (the Part A seeds), δ ∈ {0.5°, 2°}.
- The vehicle is flown by the in-loop E0 with OFF in every run. ON and OFF are
  compared in replay on the same recorded data:
  - E0-OFF (= the in-loop E0);
  - E0-ON;
  - A1-OFF;
  - A1-ON.

**Reported:**
- med e(60), e(120) with CIs;
- the paired 1 − ON/OFF with CIs, per estimator, policy, level and δ;
- the median heading and tilt errors at t_loss.

## Part C: safety results with the chosen policy

- **The WP-T3 procedure, unchanged.**
  - Estimator A1.
  - The same 9 cells: G1 and G0 × σ_u ∈ {0.5, 1.0, 1.5, 2.5} m/s, plus G2 at 1.5 m/s.
  - k(t) piecewise linear with knots at 0/30/60/90/120 s after t_loss, from the
    rank-298-of-300 order statistic of d²(τ) on the 300 development seeds
    70201–70500 (`wpt2_rank(300, 0.975, 0.95)`).
  - Validation on the 200 fresh seeds 70501–70700, disjoint from every earlier seed.
  - **Pass rule:** ≥ 190/200 covered and a CP lower bound ≥ 0.90 at both 60 s and
    120 s. There is no recalibration.
- **What differs from WP-T3:**
  - the heading policy (the chosen one instead of H1);
  - the random t_loss of the common setup;
  - the base path without the figure-eight heading manoeuvre.
  - Times are measured from each run's t_loss. `wpc3_summary` reads the runs on a
    time axis relative to t_loss.
- **Reported, as in WP-T3:**
  - the knots;
  - development and fresh coverage, with CP intervals, and pass or fail;
  - T_safe (5/15/30/50 m), as median, IQR and share censored;
  - the false-confidence rate (seeds with a CP interval; continue points);
  - A1 vs E0 on the fresh seeds;
  - the T_safe(50 m) figure.

## Part D: summary table

Per IMU level (G1 and G2, σ_u = 1.5 m/s, Part A seeds), the median e(120) with a CI
and 1 − X/(E0-fixed-heading) with a paired CI, for:
- E0-fixed-heading (E0, P0);
- the chosen realistic policy with A1, and with E0;
- the best estimator for the chosen policy at that level: the lower median e(120). It
  is stated if the two are not significantly different (paired CI of their ratio
  includes 0);
- the old H1 best case under the WP-S setup (random t_loss), with A1 and with E0;
- for reference, the old headline numbers from the earlier reports (t_loss = 60 s, H1).

## Not changed

- Earlier WPs and their results, apart from the correction note.
- Gate 2, `params_default.m`, the estimator models, `YAW_POLICY`.
- The k(t) procedure and the pass rule.
- No tag.
- The values above are not tuned after seeing results. A change would be a new,
  separately committed criterion.

## Cost

The runs are paired, so policies that share the flight up to some time are simulated
once up to that time and branched there. The result is identical to separate runs,
which is tested.
- **Part A:** 10 policies × 2 levels × 200 seeds.
- **Part B:** 2 policies × 2 levels × 2 δ × 200 seeds, with 3 replay estimators.
- **Part C:** 9 cells × 500 seeds.

The flights are longer than before (240–720 s instead of 180 s). The run time is
estimated from a timing run and reported in `analysis/wps.md`.
