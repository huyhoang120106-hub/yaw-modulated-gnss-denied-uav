# WP1b decision criterion (fixed before any result)

Fixed by the user on 2026-10-17, before any WP1b number was computed. WP1
(`analysis/decision_criterion.md`, `analysis/break_null_direction.md`) is done and
is **not** reclassified: its tilt classes stand. WP1b uses the same tools (posterior
CRB of the linearized consistent filter, no Monte Carlo) with a position metric.
The results will be in `analysis/position_pcrb_wp1b.md`.

## Criterion (user, verbatim)

New metric: horizontal POSITION PCRB at t_loss + 60 s and + 120 s (the paper's goal is
true position error). Classes: STRONG <= 15 m at 60 s; USEFUL <= 30 m; WEAK otherwise.
Same feasibility constraints as WP1 (bank <= 30 deg, acc <= 3 m/s^2, vert <= 1 m).

## How it is read (fixed with the criterion)

- **Position PCRB.** sqrt(P_NN + P_EE) of the posterior CRB at t_loss + T, the RMS
  horizontal position error. It is the quantity the Phase 2 TSE estimates and the
  one reported as "position PCRB" in WP1.
- **Class.** Taken at t_loss + 60 s:
  - STRONG: ≤ 15 m;
  - USEFUL: ≤ 30 m (also read at 60 s);
  - WEAK: otherwise.

  The value at t_loss + 120 s is reported next to it and does not change the class.
- **Feasibility.** As in WP1:
  - vertical excursion ≤ 1 m;
  - bank angle ≤ 30° (thrust axis from vertical, including the drag-holding tilt);
  - commanded acceleration ≤ 3 m/s².

  A mechanism that violates one is reported but cannot be STRONG.
- **External information.** The ground-station uplink (W2) is labelled "external
  information", as in WP1.
- **Also reported for every case:**
  - the tilt CRB (larger / smaller principal std at t_loss + 60 s, as in WP1);
  - the cost: energy proxy and excursion, as in WP1.

## Baseline (unchanged from WP1)

- The sensors, wind model, GNSS phase, reset at t_loss, mean wind and gust are those
  of `analysis/decision_criterion.md`.
- dw/dt = 0.01 m/s² and tau_wd = 100 s (the WP1 decision case only).
- No barometer, magnetometer accuracy 2° uncalibrated, wind rate reset at t_loss.

## Gyro thermal drift model actually used in the CRB (for checking against data)

The gyro bias is a random walk in the filter model and in the CRB, with intensity
q_bg on each axis, active over the whole flight (GNSS phase and outage):

    q_bg = (c_T / sqrt(3)) * dT / sqrt(T_out)            [rad/s/sqrt(s)]

| quantity | value | source |
|---|---|---|
| c_T, ZRO variation over temperature | ±0.05 °/s/°C (bound) | ICM-20689 DS-000114 Table 1 (`p.imu.gyro.temp_coef_bound`) |
| c_T / sqrt(3) | 0.0289 °/s/°C | std of a uniform draw in ±c_T (Phase 2 rule) |
| dT, temperature change over the outage | 2 °C | ASSUMPTION, user default (`p.imu.temp.dT`) |
| T_out, outage duration | 120 s | ASSUMPTION, PLAN.md (`p.outage.duration`) |
| **q_bg** | 0.00527 °/s/√s = **9.20e-5 rad/s/√s** | computed (`p.proto2d.est.q_bg`) |

- **What q_bg implies.** The bias std grows as q_bg·sqrt(t):
  - 0.0408 °/s (147 °/h) after 60 s;
  - 0.0577 °/s (208 °/h) after 120 s.

  The 120 s value equals the full datasheet drift c_T·dT/sqrt(3).
- **What the Phase 2 truth does instead.** The truth drift is a linear ramp,
  c·dT·t/T_out with c uniform in ±c_T. Its std is 0.0289 °/s at 60 s and
  0.0577 °/s at 120 s. The random walk therefore matches the ramp at 120 s and is
  √2 larger at 60 s.
- **Gyro white noise.** 0.006 °/s/√Hz (ICM Table 1, typical), separate from q_bg.
- **WP1b cases.** They scale q_bg to 100 %, 25 % and 10 % of this value.
  - The 25 % and 10 % levels stand for the residual after on-chip temperature
    compensation.
  - They are labelled **ASSUMPTION** until sourced (no measured residual yet).
  - Equivalent bias std at 120 s: 0.0577, 0.0144 and 0.0058 °/s (208, 52 and 21 °/h).

## Cases (user) and the choices fixed with them

1. **Gyro thermal drift.** q_bg × {1, 0.25, 0.1}, applied to every trajectory and
   uplink case below (full factorial).
2. **Feasible persistent heading excitation.** All with nose-forward heading:
   - circle;
   - figure-eight;
   - the WP1 aggressive curve (already feasible: 2.77 m/s², 23°).

   **Rule for the circle and figure-eight, fixed now.** In the 7 m/s wind, the WP1
   circle and figure-eight at 5 m/s need 34° of bank. Speed and radius are therefore
   searched on the grid V ∈ {4.5, 4, 3.5, 3, 2.5, 2} m/s × R ∈ {20, 30, 40} m. The
   pair kept is the feasible one with the largest heading rate V/R (the most heading
   excitation), with ties going to the larger V.

   **References**, not mechanisms of the request:
   - A0 hover (WP1 baseline);
   - M2-60 (WP1, sweeps for the first 60 s);
   - M2-120, hover with ±180° sweeps at 30 °/s for the whole 120 s. M2-120 is
     persistent heading excitation without any path. It is added because M2-60 stops
     half way through the 120 s window.
3. **Wind uplink W2 with case 2.** Accuracy 0.2 / 0.5 / 1.0 m/s at 1 Hz, after
   t_loss. The model is exactly WP1's: white noise σ_u² + σ_hf², where σ_hf² is the
   gust variance above f_c = 0.05 Hz.
4. **Uplink range.** The station is at r = 100 m, 300 m or 1 km from the vehicle,
   with spatial decorrelation of the wind as extra noise. The model is an ASSUMPTION:
   - **Coherence.** The gust part the uplink resolves (below f_c) has a Davenport
     exponential coherence between station and vehicle,
     γ(r, f) = exp(−a·r·f/U), with:
     - U = 7 m/s, the mean wind;
     - decay constant a = 8 (ASSUMPTION, inside the 7–12 range usually quoted for
       horizontal separation).
   - **Variance.** The variance of the station–vehicle difference is
     σ_r²(r) = 2 ∫₀^{f_c} G(f) (1 − γ(r, f)) df,
     with G the one-sided OU gust PSD (σ = 1.5 m/s, τ = 16.6 s).
   - **Correlation in time.** This difference is a slow error, correlation time
     τ_g = 16.6 s, not white. It enters the 1 Hz uplink as white-equivalent noise
     of per-sample variance σ_r²·2τ_g/Δt, the same zero-frequency PSD (Δt = 1 s).
   - **Total uplink noise.** σ_u² + σ_hf² + σ_r²·2τ_g/Δt. At r = 0 this is WP1's W2.
   - **Mean wind.** The mean wind is taken as horizontally homogeneous: no mean
     gradient over r.
   - Uplink accuracies × ranges: {0.2, 0.5, 1.0} m/s × {0, 100, 300, 1000} m.

## Outputs for every case

- Position PCRB at +60 s and +120 s.
- Tilt CRB at +60 s (larger / smaller).
- Class.
- Feasibility: max acc, vertical excursion, bank.
- Cost: energy proxy, excursion.
- Flags: external information, assumptions used.

**Ranking.** STRONG cases are ranked by position PCRB at 60 s, then cost.

**Implied requirement.** The report states the largest q_bg fraction for which a
case reaches STRONG, and the gyro bias drift [°/h] it implies.
