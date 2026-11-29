# WSC criteria: E2's wind law identified THROUGH the estimator's own response (logged development check; no flight)

Written before the script is run on any segment.

**The problem (WS sensitivity, WS_extra).**
- E2 fits its wind law to the structure function of its **own wind estimate**, not to the true wind. That estimate is smoothed by the filter (slow response) and carries the filter's own scatter (vibration, sensor noise).
- WS showed that what a fitted law says depends on how fast and how noisy the estimate is.

**The improvement (S2c).**
- Predict how the candidate law (gust σ, T; mean-wind random walk q) **looks after passing through the estimator's own response** (in WS's stand-in: a first-order low-pass of known τ_e, plus white scatter s_n fitted), and fit that prediction to the estimate's structure function. Closed forms:
  - gust through the low-pass: half SF = σ² T/(T² − τ_e²)·[(T − τ_e) − (T e^(−τ/T) − τ_e e^(−τ/τ_e))];
  - random walk through it: half SF = (q²/2)·[τ − τ_e(1 − e^(−τ/τ_e))];
  - scatter: s_n².
- The predictor's Kalman filter then models the estimate as the low-passed wind, so its prediction and covariance are those of the **true** wind.
- In the real filter, the response is the filter's own (known to it); here τ_e plays that role.

**Data, cases, metrics.** As WS:
- dev segments of `results/wd_grid_v1`, loss at 1000 s, history 600 s, τ = 30, 60, 120, 300 s;
- the five estimate cases: main (τ_e 3 s, σ_n 0.5 m/s), τ_e 1 s, τ_e 10 s, σ_n 0, σ_n 1 m/s;
- ρ = median NEES / 1.386 under each predictor's own covariance;
- |dp| = the integrated wind-error drift.

**Compared:** S2 (E2's law fitted directly, as now) and S2c (the same law fitted through the response).

**What counts as success** (fixed now; logged, not a gate):
- **Robust:** S2c's ρ(120) lies in [0.8, 1.25] in every class in **all five** cases, while S2's ρ(120) leaves that band in at least one case.
- **Not worse:** S2c's median |dp(120)| is no more than 2 % above S2's in every class and case.

**Synthetic test first** (`tests/test_ws_corrected.py`):
- a wind of known gust and random walk;
- low-passed with τ_e = 10 s plus noise;
- S2c recovers σ, T and q closer to the truth than S2, and is honest (ρ in [0.7, 1.4]).
