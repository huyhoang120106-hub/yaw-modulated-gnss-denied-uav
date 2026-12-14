# WSC result (logged development check, 2026-11-29): the law fitted through the estimator's response

Criteria: `WSC_criteria.md` (5e98b46, before the run). Output: `WSC_output.txt`. Data: 8797 dev segments of `results/wd_grid_v1`, five stand-in estimate cases.

## By the success definition fixed beforehand

**1. Robust: MET.**
- S2c's ρ(120) lies in [0.8, 1.25] in every class in all five cases (1.00–1.17).
- S2 leaves the band with a slow estimate (τ_e 10 s): 1.32 in light wind, 1.28 in moderate.

**2. Not worse in the mean: NOT MET, narrowly.**
- S2c's median |dp(120)| is within 2 % of S2's in 14 of the 15 class × case cells.
- The exception is strong wind with a noiseless estimate: 104.0 against 101.8 m (+2.2 %; HL 1.03 [1.01, 1.05]).
- Elsewhere the paired HL is 0.99–1.015.

## What it shows

- **The correction removes the dependence on the estimator.**
  - The clearest case is the slow estimate. S2's ρ is 1.79 / 1.45 / 1.28 / 1.27 at 30 / 60 / 120 / 300 s; S2c's is 1.03 / 1.07 / 1.13 / 1.20.
  - With a noiseless estimate, S2's short-horizon overconfidence (1.40 at 30 s) goes to 0.99.
  - Across all cases, S2c stays between 0.94 and 1.23 at every horizon and in every class.
- **The mean prediction does not change** (±1–3 %). The correction is about knowing the error, not about predicting the wind, as WS found for every predictor.
- **The synthetic test** (known law through a 10 s response; output `WSC_test_output.txt`, the true law set in `tests/test_ws_corrected.py`) shows why. The direct fit mistakes the smoothing for slow wind (T 47.5 s, q 0.015 against the truth 20 s, 0.08); the corrected fit recovers it (19.9 s, 0.065).

## Consequence for E2

- **Fit through the response.** E2 should identify its wind law through its own estimator's response (the filter's wind-estimation bandwidth), not directly on its estimate. In the real EKF the response is not a fixed first-order low-pass: it follows from the filter's own gains, which the filter knows.
- **Next.** Deriving that response from the EKF (for example the steady-state transfer from the true wind to the estimated wind under GNSS) and fitting through it is the next algorithmic step.
- **When.** After S3 shows how E2 as coded behaves in the real filter. S3 was already running when WSC was done, so S3 tests the uncorrected E2.
- **Limits:**
  - stand-in estimate only (a first-order response of known τ_e);
  - wind-only drift;
  - one loss time per segment;
  - dev data.
