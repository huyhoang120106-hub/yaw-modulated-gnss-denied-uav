# Criterion (C): pre-entry recalibration (stage 5b; committed before any stage 5b flight)

User request, 2026-11-01 (verbatim):

> Stage 5b: pre-entry recalibration (C), dev seeds only (92101-92150), E0-std frozen.
> Commit criterion_c.md + scripts BEFORE flying:
>  PASS(C) = median T_true gain >= 15% of sweep vs no-sweep, paired 95% CI excludes 0,
>            W in {20,50}, main drag case, MoTUS v1 days.
> Scenario: recalibration window [t_loss - T_cal, t_loss] with GPS ON, T_cal in {20, 40} s:
>  S0 straight flight (no sweep) in the window
>  S1 yaw sweep ±180 deg in the window (same rate as take-off sweep)
>  Oracle bounds at t_loss (truth injection, not flyable): O1 perfect wind, O2 perfect tilt+b_a,
>  O3 perfect all -> max gain any pre-entry calibration could give.
> Report per W: T_true median S0/S1/O1/O2/O3, paired gain + CI, wind and tilt/b_a error at t_loss.

## Setup

**Fixed parts:**
- Development seeds 92101–92150 (N = 50). No other seeds are used.
- MoTUS v1 days (2018-11-15, 11-25, 12-20).
- Main drag case: estimator D2 drawn per seed.
- G1 on the consolidated platform: drift WORST, heading 1°.
- t_loss ~ U[120, 600] s as in the v2 design; GNSS off for 120 s.
- **E0-std frozen (87b4e69)**, including its take-off sweeps (5–53 s); method N2.

**Scenario assumption:** the entry time t_loss is known in advance (a planned entry into a
GNSS-denied area). In the v2 design t_loss is unknown to the vehicle. (C) asks what a
planned pre-entry recalibration would gain.

## Scenarios

| scenario | heading in [t_loss − T_cal, t_loss] | after t_loss |
|---|---|---|
| **S0** | held (straight flight, no sweep). It is the same flight for both T_cal | held |
| **S1(T_cal)**, T_cal ∈ {20, 40} s | alternating ±180° sweep at 30°/s (the take-off sweep rate), GNSS on | held at the value reached at t_loss, −120° for both T_cal (`opt.pre_sweep`); no return yaw |
| **O1** | S0's flight; at t_loss E0's wind set to the truth (mean = 10 s mean of the measured wind, gust = the rest) | |
| **O2** | S0's flight; at t_loss E0's tilt and effective accelerometer bias set to the truth | |
| **O3** | S0's flight; at t_loss wind, tilt, accelerometer bias and velocity set to the truth | |

For O1–O3, P is unchanged. They are oracle bounds: not flyable, and the upper limit of
what any pre-entry calibration could give.

## Metrics, per W ∈ {20, 50} m

- **T_true:** the first τ with |p − p̂| > W/2; censored = 121.
- **Paired gain** of X against S0, per seed: g_i = T_X,i / T_S0,i − 1.
  - **gain = median_i g_i.**
  - **95 % CI:** percentile paired bootstrap over the seeds (2000 resamples, project
    random stream seed 1).
- Also reported:
  - the median T_true of S0, S1(20), S1(40), O1, O2 and O3;
  - at t_loss, for S0 and S1, the wind error |ŵ − w| (instantaneous), the tilt error
    (mrad) and the Mahalanobis values of the tilt, the effective accelerometer bias and
    the combination g δθ − R δb_a.

## Pass rule

**PASS(C) for a given T_cal:** for **both** W = 20 and W = 50 m, S1(T_cal) against S0 has
- gain ≥ 0.15, **and**
- a 95 % CI lower bound > 0.

**PASS(C) overall** if it holds for T_cal = 20 s or T_cal = 40 s. Both are reported.

The oracle gains are bounds and decide nothing.

Scripts: `experiments/wpn/stage5b_run.m`, `checks/check_stage5b.m`.
