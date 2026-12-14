# Stage A1c criteria: decomposition of the gap between E0-std and the A1b bound

Committed before any A1c computation. Dev data only (P2 moderate dev seeds, 46 feasible),
no new flight. A1b: E0-std S0 reaches 45–63 % of B_E0 (moderate). Question: which items that
the bound idealises explain the gap, i.e. what a practical filter can close.

## Items, added one at a time to B_E0 (A1b model, same seeds, W, Monte Carlo)

| item | how | nature |
|---|---|---|
| **(a) accelerometer scale / cross-axis** | 4 constant states S_a (horizontal 2x2), prior 0.02/√3 each (ICM typ), entering y_a as S_a f0 (f0 = nominal specific force) | still a PCRB (more unknowns) |
| **(b) drag scale not learned** | the filter's gain rows of eps set to zero (Schmidt consider, as E0's `e0_consider` [22 23]); true error covariance by the Joseph form | achievable filter (not a bound) |
| **(c) nominal gust statistics** | the filter designed with E0's nominal gust: sigma = p.wind.sigma_u = 1.5 m/s and time scale L / max(p.wind.mean_speed, V_min) = L / 7 m/s; truth with the seed's sigma and air speed; true error by the augmented (truth, error) covariance and Monte Carlo | achievable filter (mismatched) |
| **(d) all three** | (a) in the truth and held as consider states in the filter (as E0's F2 consider states) + (b) + (c) | achievable filter |

Escape distance: median first 1 Hz passage of |e| > W/2, 200 paths per seed, × 5 m/s, as A1b.

## Tests

| test | what | pass |
|---|---|---|
| **T7** (unit) | the general evaluator with truth = design and no consider state reproduces `a1b_bound` | 1 Hz position covariance equal within 1e-6 relative; median escape times within ±1 s (the evaluator also simulates the truth state, so its random draws differ; revision 1, before any computation) |
| **T8** (gating) | (a) is still a bound: median S0 / B_(a) ≤ 1.1 for W = 20 and 50 m | holds |

**A1c PASS = T7 and T8.** Reported (not gating): for each item and (d), the median escape
distance, S0 / B_x, and the **share of the gap explained** = log(B_E0 / B_x) / log(B_E0 / S0)
(median over seeds), per W.
