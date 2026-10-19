# WP-T decision criterion (fixed before any result)

Fixed on 2026-10-18, before any WP-T number was computed.

- **Question.** The T_safe regime map: how T_safe of the validated method changes
  with the gust intensity and the IMU level.
- **Method:** H1 with the k(t) overbound of WP-C3 (`analysis/decision_criterion_wpc3.md`).
  - H1 is A1 (WP-C) in the H1 scenario of WP-C2: yaw sweeps ±180° at 30 °/s also
    during the GNSS phase, from t_loss − 48 s.
  - The k(t) procedure is the WP-C3 one, unchanged, applied cell by cell.
- **Not changed:** Gate 2, earlier WPs and their results, `params_default.m`, and the
  H1 configuration (no retuning). The results will be in `analysis/regime_map_wpt.md`.

## Criterion (user, verbatim)

coverage >= 95% with CP lower bound >= 90% in every cell (if a cell fails, recalibrate
k(t) for that cell on dev seeds and report it).

## How it is read (fixed with the criterion)

- **Coverage and the CP interval are as in WP-C3.**
  - Coverage is the share of the cell's fresh seeds whose true horizontal error lies
    inside the inflated 95 % ellipse: d²(τ) = eᵀ(k(τ)²P_pp(τ))⁻¹e ≤ 5.991.
  - It is read at τ = t − t_loss = 60 s and 120 s.
  - The CP interval is the two-sided 95 % Clopper–Pearson interval.
- **A cell passes** when, at both times, coverage ≥ 0.95 and the lower CP bound
  ≥ 0.90.
  - With n = 100 fresh seeds, a lower CP bound ≥ 0.90 needs at least 96 of 100
    covered: 95/100 gives 0.887 and 96/100 gives 0.901.
  - So the CP condition is the binding one. At a true coverage of exactly 95 %, a
    cell shows ≥ 96/100 only about 44 % of the time (binomial).
- **The criterion is met** when all 9 cells pass with their first calibration.

## Grid (9 cells)

The gust intensity σ_u ∈ {0.5, 1.0, 1.5, 2.5} m/s is crossed with the IMU levels G1
and G0, plus one cell at level G2 with σ_u = 1.5 m/s.

- **σ_u.** It sets the truth gust std, `p.proto2d.gust.sigma`.
  - The truth gust τ = L_u/V = 16.6 s is unchanged.
  - The filter's gust model follows the cell, as before: its σ and τ are the
    truth's × (1 + 0.2u), with u drawn per run (`p2d_ekf_model`). σ_u = 1.5 m/s is
    the value of all earlier WPs.
- **Seeds.** All cells use the same seeds (common random numbers).
  - Development: 10001–10050 (N = 50).
  - Validation: 100 fresh seeds 40001–40100, disjoint from every seed used so far
    (1–200, 10001–10050, 20001–20050 and 30001–30200).
- **G1, σ_u = 1.5 m/s** is exactly the WP-C2 / WP-C3 configuration.
  - Its development runs are `results/wpc2_H1.mat`, if they reproduce bit for bit
    (checked on one seed); otherwise they are rerun.
  - Its k(t) is then the WP-C3 k(t).

### IMU levels

Each level takes all its values from one source (WP1b-sourced rule,
`analysis/wp1bs_params.m`). The estimator's sensor model follows the level: white
noise densities, bias random walks and bias priors are the level's. Everything else
in H1 is unchanged.

- **G1, the level of WP-R … WP-C3 (unchanged).**
  - Turn-on biases, scale factors, cross-axis terms and the accelerometer thermal
    drift are drawn uniformly within the ICM-20689 bounds.
  - The gyro has no thermal drift, and carries a Gauss–Markov bias with
    σ = 0.002449 °/s and τ = 100 s, stationary from t = 0 [Rudyk].
  - The estimator gyro-bias random walk is sqrt(2σ²/τ).
- **G0: the RotorS / PX4-SITL ADIS16448 defaults** ([RS], as WP1b-sourced G0).
  - White noise:
    - gyro 2·35/3600 °/s/√Hz;
    - accelerometer 4·10⁻³ m/s²/√Hz.
  - Turn-on biases, Gaussian:
    - gyro σ = 0.5 °/s;
    - accelerometer σ = 0.196 m/s².
    - They are drawn from the same uniform numbers as G1, mapped through
      z = √2·erfinv(u), so the random-number stream is unchanged.
  - Gauss–Markov biases, starting at 0 at t = 0:
    - gyro: driving PSD (2·4/3600 °/s/√s)², τ = 1000 s;
    - accelerometer: driving PSD (6·10⁻³ m/s²/√s)², τ = 300 s.
    - The accelerometer process needs new draws, which are appended after all
      existing draws (2 initial values, 2 × n_k increments), so the earlier
      draws of every seed are the same as in G1.
  - No scale factor, no cross-axis term and no thermal drift: the plugin has none.
    So the true s and c are 0.
  - Estimator:
    - white noise densities as above;
    - gyro and accelerometer bias random walks equal to the square roots of the
      driving PSDs;
    - bias priors 0.5 °/s and 0.196 m/s²;
    - s and c priors 0, which makes A1's tilt noise q_c = σ_c²·T_leg zero;
    - kd and everything else unchanged.
- **G2: the ICM-20689 datasheet thermal worst case** (WP1b-sourced G2, the "WORST"
  level).
  - As G1, but the gyro bias drifts by the datasheet temperature coefficient × ΔT
    over the outage, with no Gauss–Markov bias.
  - The coefficient is drawn uniformly within ±0.05 °/s/°C, ΔT = 2 °C, as in
    Phase 2.
  - Estimator: gyro-bias random walk `p.proto2d.est.q_bg`, the Phase 2 value for
    that drift.
  - "Worst case" names the level; the coefficient is drawn within its bound, not
    pinned at it.
- **The in-loop PCRB of `wpr_simulate`** is not needed for WP-T and is skipped (an
  option). The truth, sensors, E0 and H1 are unaffected.

## Per cell

1. **Calibration** on the 50 development seeds: the WP-C3 procedure.
   - At each 1 s point τ ∈ [0, 120], k_req(τ) = max(1, sqrt(d²₍₄₈₎(τ)/5.991)),
     the smallest k covering 48 of 50 seeds.
   - Piecewise-linear k(τ), knots at 0, 30, 60, 90 and 120 s.
   - The knot values minimize their sum subject to k(τ) ≥ k_req(τ). This is solved
     exactly on a 0.001 grid (`wpc3_knots`).
2. **Validation** on the 100 fresh seeds, with k(t) fixed:
   - coverage and CP interval at 60 s and 120 s; pass or fail as above.
3. **Recalibration if the cell fails** (user: "recalibrate k(t) for that cell on dev
   seeds and report it").
   - Done once, with the same procedure and the 50th (largest) order statistic:
     k_req(τ) = max(1, sqrt(d²₍₅₀₎(τ)/5.991)), covering every development seed.
   - It is then evaluated on the same 100 fresh seeds.
   - Reported for that cell, next to the first calibration:
     - both k(t);
     - both validation results;
     - whether the recalibrated cell passes.
   - The recalibrated result is marked as such. The fresh seeds were looked at
     before the recalibration, so it is not an independent validation. No further
     recalibration is done.
4. **Reported per cell,** on the fresh seeds, with the k(t) the cell ends with (and
   also with the first k(t) for a recalibrated cell):
   - **T_safe** for the half-widths w ∈ {5, 15, 30, 50} m.
     - It is the first 1 s point with r95(τ) = k(τ)·sqrt(5.991·λ_max(P_pp(τ))) ≥ w,
       censored at > 120 s.
     - Reported as the median and the IQR (25th / 75th percentiles), and the share
       censored.
   - **The false-confidence rate** for each w.
     - It is the share of seeds whose true horizontal error exceeds w at some 1 s
       point before T_safe(w) (while the rule says continue), with its CP
       interval.
     - Also reported: the share of continue points.
     - As in WP-C3, this is H1's navigation error with perfect tracking (FTE = 0;
       ASSUMPTION); E0 flies the vehicle.
   - **Coverage and CP** at 60 s and 120 s.
   - **H1 against E0** at 60 s and 120 s: median current horizontal error of each,
     with percentile-bootstrap 95 % intervals, and the paired reduction
     1 − median(H1)/median(E0) with its interval (2000 resamples, seed 1).
   - **The development k(t)** (knot values) and the development coverage.

## Figure

One figure: T_safe(50 m) against σ_u, one line per IMU level (G1, G0).

- Each point is the median over the 100 fresh seeds, with its IQR as an error bar.
- The G2 cell is one extra marked point at σ_u = 1.5 m/s.
- A recalibrated cell is drawn with its final k(t) and marked.
- It is drawn only from files in `results/` (`figures/fig_wpt_tsafe.m`).

## Not changed

Gate 2, earlier WPs and their results, `params_default.m`, the H1 configuration. No
tag. The values above are not tuned after seeing results; a change would be a new,
separately committed criterion.
