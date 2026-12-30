# WS criteria: the root check on measured wind (PLAN_v5 stage S0; no flight)

Written before the script is run on any segment. Development data only (calibration/dev days).

## The question

After the loss the wind cannot be predicted (the user). E2's premise is that the **law by which today's wind changes** can be learned before the loss, from the vehicle's own wind estimates. That law is multi-scale (seconds to minutes) and gives two things:
1. a **better statistical prediction** of the next minutes than holding the wind, or than E1h's single-scale gust model;
2. an **honest spread**, where the single-scale model is overconfident.

WS tests both on the wind alone. The vehicle and its filter are left out: the position error here is only the integral of the wind error, the part that every filter shares after the loss.

## Data

- **Segments:** every quality-passed 1600 s segment of the dev days built so far (`results/wd/segments.csv`):
  - WFIP2 z21 21 m;
  - ASIT;
  - MoTUS anemometer 7 (27 m, horizontal only; built from the existing CSVs).
- **The loss:** at **t_L = 1000 s** in each segment (one sample per segment).
- **History:** the 600 s before the loss, about the GNSS phase from the return to the entry in NM.
- **Horizons:** τ = 30, 60, 120, 300 s.
- **Class:** the segment's wind class (light / moderate / strong, P1 rule R1 at 20 m).

**What the vehicle would know** (the estimator never reads truth; here truth is only the source of a stand-in for the vehicle's wind estimate):
- **the estimate:** the measured wind, low-passed (first order, τ_e = 3 s), plus white noise σ_n = 0.5 m/s per axis, sampled at 1 Hz;
- **sensitivity cases (logged, not judged):** τ_e = 1 and 10 s; σ_n = 0 and 1 m/s.
- Both are **RANGE** values: E1h's wind error at the entry was 0.75–1.5 m/s in earlier stages, bias included.

## Predictors (each from the history only)

| name | prediction of the wind after the loss | its spread |
|---|---|---|
| **B1** hold | the estimate at t_L, held | none (not scored for honesty) |
| **B2** hold mean | the mean of the estimate over the last 60 s, held | none |
| **S1** single scale (E1h-like) | mean + one Gauss-Markov gust layer and a mean random walk of 0.01 m/s/√s (params_default q_wbar); the gust σ and τ fitted to the history's structure function (lags 1–60 s, the E1h_WIND idea); a Kalman filter on the history, then predicted | from that model |
| **M** multi-scale (E2) | mean + Gauss-Markov layers at τ_k = 2, 10, 60, 300 s; their variances ≥ 0 and the noise variance fitted by non-negative least squares to the history's structure function (lags 1–300 s, log-spaced); a Kalman filter on the history, then predicted | from that model |

The predictors are applied per horizontal axis with the same layer strengths on both axes.

## Metrics

- **Wind-only drift:** Δp(τ) = ∫₀^τ (w_true − ŵ) dt, a 2D vector in m, with w_true the **unfiltered** measured wind.
- **Honesty:** ρ(τ) = median over segments of NEES(Δp(τ)) under the predictor's own covariance, divided by 1.386 (as OC).

## Rules (fixed now)

**R1, prediction (the mean):** M beats the best of B1, B2 and S1 at τ = 120 s.
- Per class: the paired HL ratio |Δp_M| / |Δp_best| ≤ 0.90, with the upper CI bound < 1.
- Required in at least 2 of the 3 classes. Any class with fewer than 30 segments is not judged, and the count is reported.
- **The best** = the baseline with the smallest median |Δp(120)| in that class.

**R2, honesty (the spread):** at τ = 120 s, in every judged class:
- M's ρ lies in [0.67, 1.5];
- S1's ρ lies outside [0.67, 1.5] in at least 2 judged classes.

**Verdict:**
- **ROOT CONFIRMED** if R2 holds: a learned multi-scale law makes the uncertainty honest where the single-scale one is not. This is C1's base.
- **PREDICTION ROOM** if R1 holds as well.
- If R2 fails: STOP, hypotheses only, and the next step goes to the user (PLAN_v5 Section 8).

## Logged, not judged

- All τ.
- Per source.
- The sensitivity cases.
- The fitted layer strengths per class.
- The empirical structure function against the S1 and M fits.

## Platform

Python (`experiments/wd/ws_check.py`), with a unit test (`tests/test_ws_check.py`) on a synthetic wind of known layers.
