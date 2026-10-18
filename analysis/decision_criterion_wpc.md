# WP-C decision criterion (fixed before any result)

Fixed on 2026-10-18, before any WP-C number was computed. Two parts: (1) replace the
yardstick by a truth-model PCRB; (2) a consistency ablation. Setup, seeds and data
are those of WP-R / WP-G (`analysis/decision_criterion_wpr.md`,
`analysis/decision_criterion_wpg.md`). Nothing here changes Gate 2, WP1, WP1b,
WP-R or WP-G. The results will be in `analysis/consistency_wpc.md`.

## Criterion (user, verbatim)

Same three conditions as WP-G, but gap measured against the TRUTH-MODEL PCRB.

That is, for each estimator:
1. NEES of the current horizontal position (2 dof, mean over N = 50) inside its 95 %
   band [1.48, 2.59] at ≥ 90 % of the 1 s points in (t_loss, t_loss + 120 s];
2. gap = (RMS error − truth-model PCRB)/truth-model PCRB ≤ 30 % at t_loss + 60 s and
   + 120 s;
3. current horizontal position error ≥ 20 % below E0 (median over the same 50 seeds)
   at t_loss + 60 s and + 120 s.

These are read exactly as in the WP-G criterion file. An estimator that meets all
three is a success. A1–A4 are judged; E0, E4, G1, G3 get the new gap reported.

## 1. Truth-model PCRB (fixed with the criterion)

The posterior CRB of the truth's own model, linearized along each seed's true
trajectory and run on the WP-R time grid with GNSS before t_loss. It is a Riccati
recursion in Joseph form, as in WP-R; the Jacobians of the discrete step are taken by
complex step.

- **State (40).**
  - Dynamic and wind states: p, v, tilt, heading, mean wind, gust (OU), GNSS error.
  - Truth error sources as random constants, each with its truth distribution
    (uniform within the bound, variance bound²/3, independent):
    - accelerometer turn-on bias x, y (±80 mg);
    - accelerometer temperature coefficient x, y (±0.75 mg/°C), multiplied by the
      known ΔT(t);
    - the accelerometer scale/cross-axis rows x, y of S_a (6 entries; ±2 % each);
    - gyro turn-on bias (3; ±5 °/s);
    - the full gyro scale/cross-axis matrix S_g (9 entries; ±2 % each);
    - drag scale kd x, y: truth D2 = estimator D2 × kd, from the ±15 % draw;
      variance 0.15²/3.
  - Gyro Gauss–Markov bias (3; G1: σ = 0.002449 °/s, τ = 100 s, stationary).
- **Model.** The truth's equations (P2D_TRUTH_STEP, P2D_IMU) at the 5 ms step:
  - body rates ω = (I + S_g)⁻¹(gyro − b_g0 − b_gm);
  - accelerometer = rows x, y of (I + S_a) f_body + b_a0 + c_a ΔT;
  - drag with D2_est × kd;
  - truth gust and GNSS parameters (no ±20 % mismatch).
- **Noise.** The truth's own white noise only:
  - gyro density on tilt and heading;
  - accelerometer density²/dt per sample;
  - magnetometer heading noise;
  - GNSS white noise;
  - the gust, GNSS-error and gyro Gauss–Markov drivings.

  There is no velocity process noise and no accelerometer model noise: the truth has
  neither.
- **Prior of the non-error states.**
  - p, v, tilt, heading, mean wind, gust and GNSS error take E0's initial covariance
    block (the initialization's uncertainty, as WP-R).
  - The mean wind and the initial state are fixed in the simulation but unknown to
    any estimator, so they get the estimator's prior, not a point mass.
- **Gap.** The truth-model PCRB is sqrt(mean over seeds of P_NN + P_EE). Gap =
  (RMS − PCRB)/PCRB.
  - It is reported for E0, E4, G1 and G3 (from the WP-G runs on the same data), next
    to the WP-R PCRB, and for A1–A4.
  - A negative gap means the estimator beats the truth-model bound and is flagged as
    a check on the bound.

## 2. Consistency ablation (fixed with the criterion)

Same seeds and data (N = 50). E0 flies the vehicle; every variant replays the data.
For each variant the report gives:
- NEES (share in band, mean at 60 / 120 s);
- b_a residual at t_loss in σ (median, and share < 2σ);
- current-position error (median, RMS);
- gap to the truth-model PCRB;
- the three conditions.

- **A1: no c states.** The gyro cross-axis c (S_xz, S_yz) stays in the truth only.
  The estimator holds c = 0 with zero covariance and adds gyro x, y noise for the
  unmodelled c·r term:
  - tilt process noise PSD q_c = σ_c² r² T_leg per axis, r = the estimated yaw rate
    (gyro z − b̂_gz), σ_c = 0.02/√3 (ICM cross-axis, uniform);
  - T_leg = 2 Ψ/ω = 12 s, the length of one sweep leg at constant yaw rate
    (ASSUMPTION). The variance is matched to c·r·T_leg over one leg.
  - Everything else as E0 (s and kd estimated).
- **A2 = A1 + kd fixed with the calibration prior** (consider parameter, as G3).
- **A3 = A2 + the G1 drag model** (gust-averaged drag and gust-induced noise, as G1).
- **A4 = OC-EKF on the best of A1–A3.**
  - Best = the highest share of NEES in band; ties go to the lower median current
    error at 60 s.
  - From t_loss on, Φ_k and H_k are replaced by their minimum-norm corrections that
    keep the analytic null space N_k: Φ* N_k = N_{k+1} and H* N_k = 0.
  - N_k is the null space of the post-loss system with magnetometer and sweeps, from
    `analysis/tilt_wind_sep.md` (case T2 with magnetometer: "2 pos + 2 off"). It has
    4 columns:
    - 2 position translations, [p: e_i];
    - 2 velocity–wind offsets, [p: (t − t_loss) e_i, v: e_i, w̄: e_i].
  - The OC variant of all three of A1–A3 is computed; A4 is the one on the best. The
    size of the corrections is reported, e.g. max |Φ* − Φ| and max |H* − H|.
- **Which change removes the inconsistency.** Read along the chain E0 → A1 → A2 →
  A3 → A4.
  - The change that removes it is the first step that brings the NEES share to
    ≥ 90 % and the median b_a residual at t_loss to ≤ 2σ.
  - If no step does, the report names the step with the largest gain in NEES share
    and in b_a σ, and states that the inconsistency is not removed.
  - Next to it: the remaining gap of every variant to the truth-model PCRB.

## Not changed

Gate 2 and its thresholds, WP1/WP1b/WP-R/WP-G results, `params_default.m`, all
earlier estimators. No tag. The values above are not tuned after seeing results; a
change would be a new, separately committed criterion.
