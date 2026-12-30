# Stage A1c report: decomposition of the E0-std vs bound gap — **PASS** (T7, T8)

Criteria: `analysis/staged/A1c_criteria.md` (dc1b2e1, revision 1 of T7 before any
computation). Code committed before the run. Moderate class, 46 P2 dev seeds, no new flight.

## Tests

| test | result |
|---|---|
| T7: general evaluator = `a1b_bound` when truth = design | **PASS**: covariance equal (< 1e-6); escape medians within 1 s. *First run with 400 paths failed by 2 s (Monte-Carlo noise of a median, ~1.8 s s.e.); re-run with 4000 paths, threshold unchanged.* |
| T8: (a) accelerometer scale / cross-axis keeps it a bound (S0/B ≤ 1.1) | **PASS**: 0.63 (W 20), 0.46 (W 50) |

## Decomposition (median escape distance at 5 m/s; E0-std S0 = 65 / 103 m)

| item added to the bound | W 20 | S0/B | gap share | W 50 | S0/B | gap share |
|---|---|---|---|---|---|---|
| none (B_E0, A1b) | 94 m | 0.63 | — | 208 m | 0.45 | — |
| (a) accelerometer scale / cross-axis | 90 m | 0.63 | 0.00 | 214 m | 0.46 | 0.00 |
| (b) drag scale not learned (consider) | 90 m | 0.63 | 0.00 | 212 m | 0.47 | 0.02 |
| (c) E0's nominal gust statistics | 90 m | 0.69 | 0.04 | 185 m | 0.53 | 0.18 |
| **(d) all three = a linear filter with E0's model knowledge** | **90 m** | **0.71** | 0.02 | **188 m** | **0.54** | 0.15 |

## Findings

1. **None of the idealised items explains the gap** (shares 0–18 %). A linear filter with
   exactly E0's knowledge (nominal gust statistics, drag and accelerometer scale held as
   consider states) still reaches 90 / 188 m, **1.4–1.8 × E0-std's 65 / 103 m**.
2. So the headroom is **inside E0-std itself or in truth effects the linear model lacks**, not
   in what the vehicle can know. Candidates (hypotheses, not tested here):
   - **E0's inconsistency** (stage 1–3: NEES/dof 4.5 before the loss, ~10 at 120 s): an
     over-confident filter weights the drag / wind channel wrongly after the loss;
   - EKF linearisation of the quadratic drag with gusts of the order of the airspeed;
   - truth effects missing from the linear model: heading error, gyro scale / cross-axis
     excited by the take-off sweeps and figure-eight before the loss, the controller coupling.
3. The drag scale and accelerometer scale barely matter at 5 m/s; the gust statistics matter
   a little at W = 50 m.

## Consequence for (A) and next step (your decision)

- The bound is robust to these idealisations (it moves ≤ 11 %), which strengthens C1/C3.
- The "estimator reaches X % of the bound" claim (C4) needs to separate the two candidates in
  point 2. A cheap discriminating test: **run the linear filter of (d) inside the nonlinear
  simulator** on the same seeds (as a shadow estimator, no change to the flight). If it reaches
  ~90 / 188 m there, the gap is E0's implementation / tuning (and a better estimator is a real
  contribution); if it falls to E0's level, the gap is truth physics the linear model lacks.
