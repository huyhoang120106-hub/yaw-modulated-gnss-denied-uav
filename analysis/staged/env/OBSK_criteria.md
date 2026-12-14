# OBS-K criteria: is kdall's drag-scale error an information limit, and does a yaw sweep break it?

Committed before any OBS-K result. One smoke run (S0, S1, S2 at t_loss 120 s, wind toward North) checked only that the code runs, the timing, the trim residual (≤ 4e-15 m/s²) and the feasibility (largest bank 8.9°). No CRB value was printed or read.

The user asked for this computation (2026-11-13: "tính cái 1 đi, chuẩn chỉnh vào"). It is analysis only: no Monte Carlo, and no estimator is changed.

## Why

ENV-H (descriptive, since V0 failed): kdall's position error is two large parts that cancel, air velocity 0.38 and wind at the loss 0.40, with κ = 0.17. kdall's drag scale at the loss is 1.6–2.6 × the truth in turbulent cells (ENV-G: dry05 1.79, dry10 2.63, vk05 2.40), but 1.00–1.05 in calm and steady wind.

Earlier stages (`analysis/staged/err/SYNTHESIS.md`):
- yaw sweeps did not buy safe depth (C-neg-1);
- the E0-kd drag scale settles 1.4–1.8 × high (C-pos-1).

Before proposing yaw excitation as the fix, one question has to be answered. **Is kdall's drag-scale error something the GNSS-phase data cannot rule out (an information limit, which excitation can address), or something the data rule out (a model bias, which excitation cannot fix)?**

## Method

The posterior Cramér–Rao bound (PCRB): the covariance of the consistent filter of the **truth model**. It gives the information the GNSS phase carries, independent of any estimator's tuning.

The machinery is the WP1 model (`bnd_*`, `analysis/break_null_direction.md`). It has exact complex-step Jacobians, `tests/test_bnd.m`, and was matched against MATLAB R2022b. Its states are:
- p, v, attitude;
- b_a and b_g (random walks);
- the mean wind with a Gauss–Markov rate;
- OU gusts;
- the drag scale per body axis k_d (constant);
- the magnetometer error;
- the GNSS Gauss–Markov error.

Settings (`analysis/obsk_params.m`) follow the ENV flights:

| item | value | source |
|---|---|---|
| platform | SK8 + Pixhawk 4, `wpn_sk8px4(…, 'WORST')`; gyro-bias random walk from `sk8_px4_params` | ENV flights |
| pre-loss path | `wpr_reference`: hover; the figure-eight with its ±90° heading manoeuvre (5–50 s); speed-up; straight North at 5 m/s, heading North | ENV flights |
| t_loss | 120, **360 (primary)**, 600 s | ENV U(120, 600) |
| mean wind | 2 m/s; 8 directions (0, 45, …, 315° from the course) | ENV synthetic |
| turbulence | σ_u = 0 (reference), 0.5 and 1.0 m/s; OU per horizontal axis, τ = L_u / airspeed (MIL-F-8785C L_u, as the ENV winds); vertical σ_u·r_w, τ = h / airspeed | ENV cells dry05 / vk05 and dry10 |
| mean-wind rate std | **1e-4 m/s² (primary: constant mean, as the ENV synthetic truth)**, 0.01 (WP1 decision value, drifting mean) | RANGE |
| drag-scale prior | std 1 (relative), so the bound reflects the data | NUMERIC |

Cases differ only in the last 48 s before t_loss (GNSS on). 48 s is two periods of the sweep, so the heading is back at North at t_loss.

| case | last 48 s before t_loss |
|---|---|
| S0 | the ENV flight: heading held |
| S1 | alternating yaw sweep ±180° at 30°/s (`p.yaw`), course and speed unchanged |
| S2 | speed 5 ± 2 m/s (period 24 s, minimum-jerk on/off envelope 4 s), heading held |

Jacobians:
- per wind direction, S0 at t_loss 600 s is the template; every other (case, t_loss) re-uses its identical leading points (`bnd_linearize`);
- the gust time constant enters the Jacobian only as A(wg, wg) = −1/τ, which is set per σ_u (checked by V4b).

## Readings (at t_loss, from the CRB)

- **s_k**: std of the mean horizontal drag scale (k_x + k_y)/2, relative. This is the quantity logged for kdall.
- s_w: rms std of the mean wind (N, E).
- s_b: rms std of b_a (x, y).
- r_kw: correlation of the drag scale with the along-course mean wind.
- r_kb: correlation of the drag scale with b_a x.
- Excitation gain: G = s(S0) / s(case), per direction, then the median.
- Structural Gramian of the last 48 s (noise-free, GNSS on, constant mean wind): rank, and the k_d separability, from 1 (its information is shared with no other state) to 0 (fully confounded). Reported only.

Primary readings: t_loss 360 s, wind-rate std 1e-4, the median over the 8 directions.

## Checks

| check | condition |
|---|---|
| V1 | `tests/test_bnd.m` runs without error in Octave (done before this commit, after the `bnd_nominal` change: 12 sections, no failure) |
| V2 | largest trim residual ≤ 1e-6 m/s² |
| V3 | feasibility of every case: acceleration ≤ 3 m/s², bank ≤ 30° (WP1 user criterion). A case that fails is INFEASIBLE, and its gain is not used. |
| V4 | s_k of S0 and S1 (direction 0, σ_u 0.5, primary) changes by ≤ 5 % when the step is halved (0.1 → 0.05 s) |
| V4b | s_k from `obsk_run` (re-used Jacobians, A(wg, wg) patched) equals a fresh linearisation (`obsk_dtcheck`) within 1e-6 relative |

If V2, V4 or V4b fails, the result is **INCONCLUSIVE**.

## Decision (fixed now)

e_kd = kdall's median drag-scale error at the loss, from the committed ENV-G output:
- σ_u 0.5: 0.79 (dry05; vk05 is 1.40, and the smaller is used);
- σ_u 1.0: 1.63 (dry10).

z = e_kd / s_k(S0) at the primary setting.

**Q1. Is kdall's error inside the information of the GNSS phase?**

| condition (for both σ_u 0.5 and 1.0) | verdict | meaning |
|---|---|---|
| z ≤ 2 | INFO-LIMITED | the data cannot rule out kdall's value: drag scale and wind/bias are not separated, and excitation can address it |
| z ≥ 5 | MODEL-BIAS | with a correct model the data pin k_d far tighter than kdall's error: the error is not missing information but the filter's model; excitation does not fix it |
| otherwise | PARTIAL | reported per σ_u |

**Q2. Does an excitation separate k_d?** G_k = s_k(S0) / s_k(case), primary, for both σ_u.

| condition | verdict |
|---|---|
| G_k ≥ 2 for both | EFFECTIVE |
| G_k < 1.25 for both | NONE |
| otherwise | PARTIAL |

Q2 is read separately for S1 (yaw) and S2 (speed).

What follows (proposed to the user, not started):
- **MODEL-BIAS**: the root is in the filter's model of turbulence and drag, not in excitation. Yaw excitation is not the fix for kdall's error. The next step is to find which model term biases the drag scale.
- **INFO-LIMITED and yaw EFFECTIVE**: the ERR "Excite" direction is supported for this root.
- **INFO-LIMITED and yaw NONE or PARTIAL**: an information limit that yaw does not break. Report which excitation does, if any.
- **PARTIAL**: reported; the user decides.

Also reported:
- σ_u = 0;
- t_loss 120 and 600 s;
- wind-rate std 0.01;
- the gains on the wind and on b_a;
- the correlations;
- the Gramian.

## Limits (stated now)

- The CRB assumes the truth model. Turbulence is OU, not Dryden or von Kármán; kdall's own model has a coloured accelerometer-error state and consider states that this model does not have.
- The CRB is a bound on any unbiased estimator. It does not say what kdall reaches, only what the data allow.
- Synthetic winds only (no MoTUS or WFIP2 days).

## Commands

```
octave: addpath('checks'); add_project_paths; addpath('analysis');
        obsk_run(sprintf('results/obsk/obsk_%d.mat', k), k, 4)   % k = 1..4
        D = obsk_dtcheck(); save results/obsk/obsk_dt.mat D
        obsk_summary({'results/obsk/obsk_1.mat', ..., 'results/obsk/obsk_4.mat'}, D)
```
