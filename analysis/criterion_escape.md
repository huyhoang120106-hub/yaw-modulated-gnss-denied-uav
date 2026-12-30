# Escape-time feasibility: criterion

Committed before any escape-time result. Changing anything below needs a new, separately
committed criterion.

## User request (2026-10-29, verbatim)

> Escape-time feasibility, reusing WP-N diagnostic setup (analysis/wpn_diagnostic.md).
> Commit analysis/criterion_escape.md first.
> 0) Fix E0 GNSS-phase wind convergence on headwind seeds 92121/92148/92149
>    (check: |w_hat - w_true| < 1 m/s at t_loss). Report cause.
> 1) Method N2 only (drop N1, N3, N4, N4b). MoTUS wind (same 3 files), seeds 92101-92150,
>    3 drag cases. Log position covariance P_k after t_loss (add if missing, rerun N2).
> 2) W in {20, 50} m. Per seed: T_true (|p - p_hat| > W/2), T_chi2 (2-DoF, alpha=0.05, from P_k),
>    T_conf (split conformal on T_chi2: calibrate on Dryden seeds, test MoTUS).
> 3) Coverage P(T_true >= T_est) + median T per method; repeat for IMU grade
>    {current, industrial, tactical}.
> pass = chi2 coverage < 90% (>= 1 case, current IMU) AND conformal >= 90%.
> Write analysis/escape_feasibility.md.

## Step 0: E0 fix (diagnosed before this file; disclosed)

The diagnosis below was done before this commit, on the three named seeds only. No escape
time was computed.

**Cause.** At the start, E0 takes its tilt and wind from the first accelerometer sample,
which contains the unknown accelerometer bias (ICM-20689 up to ±0.78 m/s²). The heading
is held for the whole flight (WP-S / WP-N path), so two pairs are not separately
observable:
- **tilt and accelerometer bias**, since g·δθ = −δb_a at fixed heading;
- **drag scale and wind** in straight flight at constant airspeed: k_d·|v − w|² stays
  constant.

E0 estimates these states anyway, with no process noise. In seed 92121 it ends at:
- tilt error 0.43 rad;
- accelerometer bias 3.9 m/s² (8σ beyond its prior);
- k_d = 2.5 (17σ).

Two effects follow:
- The controller drives the estimated tilt to the 0.6 rad limit, so the vehicle crawls in
  headwind. It is up to 1 km behind the path at t_loss.
- The wind estimate is wrong by 2–4 m/s. Over all 50 WP-N N2 runs the error at t_loss had
  a median of 2.4 m/s (Dryden) and 1.7 m/s (MoTUS), up to 12 m/s.

**Diagnostics run** (seed 92121 to t = 200 s, then the three seeds to t_loss):

| variant | outcome |
|---|---|
| smoothed or constant wind | tilt runaway gone; wind still wrong (k_d / wind ridge) |
| b_a and / or k_d held (consider states) | tilt runaway stays |
| accelerometer noise inflated by its own 1 s variance | tilt runaway stays |
| restore the Phase 2 ±90° figure-eight heading manoeuvre | tilt fixed; k_d drifts to 2.6–4.6, wind wrong |
| take-off sweeps, k_d estimated | k_d drifts to 2–4.5, wind wrong |
| **take-off sweeps + k_d held** | tilt error < 0.02 rad, b_a within 0.12 m/s² of the truth |

With the last variant, |ŵ − w_true| at t_loss is:

| seed | instantaneous | vs 10 s mean |
|---|---|---|
| 92121 | 0.52 | 1.41 |
| 92148 | **1.08** | 1.45 |
| 92149 | 0.87 | 1.38 |

Four sweep cycles instead of two give the same result.

**Fix (frozen here, used by every run below):**
1. **Take-off calibration sweeps.** Two alternating heading cycles of ±p.yaw.amp = ±180°
   at p.yaw.rate = 30°/s, from q.traj.t_start = 5 s to 53 s, during the figure-eight.
   - This is before any loss and independent of t_loss.
   - After it the heading is held (no sweeps after the loss).
   - Code: `wpn_simulate` option `cal_sweep = 2`.
2. **Drag scale as consider states.** The drag scale k_d (states 22–23) is held at its
   prior: no measurement updates it, and its ±15 % uncertainty stays in the covariance.
   Code: `e0_consider = [22 23]`.

**Check (as requested):** |ŵ − w_true| < 1 m/s at t_loss, with w_true the instantaneous
true wind.
- It is reported for 92121, 92148 and 92149 (G1, main drag case), together with the
  distribution over all 50 test seeds.
- **Status before the runs: 2 of 3 pass (92148: 1.08 m/s).** The escape study proceeds
  with this fix and reports the miss.

## Setup (WP-N diagnostic, with the fix)

- **Method N2** only: the shared stack (E0 with the fix, E0's wind in the feed-forward)
  continued after t_loss. Heading held after the loss.
- **Logs:** the position covariance P_k (2 × 2) at 1 Hz from t_loss to t_loss + 120 s
  (`Ppp`), with the true and estimated positions.
- **Test** (MoTUS wind, as `analysis/wpn_diagnostic.md`):
  - seeds 92101–92150;
  - the three MoTUS files;
  - drag cases main (u ~ U[−1, 1]), D− (u = −1), D+ (u = +1);
  - t_loss ~ U[120, 600] s, unknown to the vehicle.
- **Calibration** (Dryden, for the conformal step only): seeds **93001–93050**, the WP-N
  Dryden test wind (mean 7 m/s at 30°, σ_u 1.5 m/s, altitude 20 m), main drag case.
  Same path, fix and t_loss rule.
- **IMU grades** (truth and E0 model change together):

| grade | name | values | source |
|---|---|---|---|
| current | G1 | as WP-N: ICM-20689 white noise, turn-on tolerances, scale / cross-axis; gyro Gauss–Markov bias 0.002449°/s, 100 s | [ICM], [RU] |
| industrial | G0 | ADIS16448 defaults: gyro 2·35°/h/√Hz… (`wp1bs_params` G0) | RotorS / PX4 SITL [RS], [PXo] |
| tactical | T | gyro ARW 0.15°/√h, bias instability 0.3°/h; accelerometer VRW 0.07 m/s/√h, bias instability 0.04 mg | STIM300, NovAtel "OEM-IMU-STIM300 sensor specifications" (values from Safran) |

  **T details:**
  - Bias instabilities are the stationary Gauss–Markov std, as for G1.
  - The correlation times are not given for STIM300. They are reused from the ADIS16448
    defaults [RS] (gyro 1000 s, accelerometer 300 s) and flagged.
  - Turn-on biases (not given): truth uniform within the G1 (ICM-20689) tolerances, with
    the E0 prior to match. These are filter states with a broad prior.
  - No scale / cross-axis model, as G0.

## Escape times (per seed; τ = time after t_loss on the 1 s grid 0…120 s; horizontal)

- **e(τ)** = |p(τ) − p̂(τ)|, the true navigation error.
- **T_true(W)** = the first τ with e(τ) > W/2.
  - If none, the seed is censored: T_true = 121 (beyond the outage).
- **r95(τ)** = sqrt(χ²₂,₀.₉₅ · λ_max(P_k(τ))), χ²₂,₀.₉₅ = 5.991. This is the radius of the
  disc that contains the 95 % error ellipse of P_k.
- **T_chi2(W)** = the first τ with r95(τ) > W/2.
  - If none, T_chi2 = 120: the filter claims the whole outage is safe.
- **T_conf(W): split conformal on T_chi2.**
  - Calibration scores on the Dryden seeds: s_i = T_chi2,i − T_true,i. A censored T_true
    gives a larger, conservative score.
  - q = the ⌈(n + 1)(1 − α)⌉-th smallest score, with α = 0.10 and n = 50 (the 46th).
  - T_conf = min(120, max(0, T_chi2 − q)) on each test seed.
  - Calibrated per IMU grade and W, on the main drag case. The same q is applied to all
    three test drag cases: the drag error is unknown in operation.
- **Coverage** of an estimate T_est:
  - P(T_true ≥ T_est) over the 50 test seeds; a censored T_true counts as ≥;
  - reported with Clopper–Pearson 95 % intervals.
- **Medians:** of T_true, T_chi2 and T_conf (with censoring shown).
- **Cells:** for each IMU grade × drag case × W ∈ {20, 50} m.

## Pass rule (user, fixed now)

**pass** = (χ² coverage < 90 % in at least one cell of the current IMU, G1) **AND**
(conformal coverage ≥ 90 % in every cell of the current IMU).
- Point estimates over 50 seeds.
- The industrial and tactical grades are reported with the same quantities. They do not
  enter the pass rule.

## Not changed

WP-N and its criterion and results. No tag; the MATLAB run is the user's.
