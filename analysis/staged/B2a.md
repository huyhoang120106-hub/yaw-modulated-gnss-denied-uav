# Stage B2a report: real PX4 logs favour a linear-dominated drag; the mixed form is not identifiable

Criteria: `analysis/staged/B2a_criteria.md` (b1f6582, amendment 1 before any B2a download);
pipeline check T-B2a passed (10f730a); fit script committed before any real fit (f3d1b6d);
screened list frozen before the fit (`B2a_screened.md`, 6f3e1c2). 230 logs screened, 20
vehicles with a fit / holdout pair (18 quadrotor airframes, 1 airframe named "Generic
Hexarotor x geometry" although indexed as quadrotor, several unnamed). Median window airspeed
per vehicle 2.9–15.7 m/s (median 7.6).

## Results (cross-flight holdout, one pair per vehicle, n = 20)

| model | median holdout RMSE [m/s²] |
|---|---|
| L (linear) | 0.329 |
| Q (quadratic) | 0.373 |
| LQ (mixed) | 0.323 |
| LQT (mixed, momentum ∝ thrust) | 0.325 |

| rule | numbers | outcome |
|---|---|---|
| **D1** mixed vs best single | median gain 0.2 % (p 0.029, 70 % of vehicles > 0) | **not supported** (gain < 5 %) |
| D1 L vs Q | median log(RMSE_L / RMSE_Q) = −0.038, p 0.011; L better on 75 % of vehicles | linear dominates |
| **D2** thrust scaling | median gain −0.7 %, p 0.004, 20 % > 0 | **not supported** (thrust scaling is worse) |
| **D3** identifiability | k1 and k2 identified on both axes in 30 % of fit logs (< 50 %) | **form reported as not identifiable** |
| **D4** regime stability | 80 % of logs stable (±25 %) | not regime dependent |
| **D5** linear share k1 / (k1 + k2 V) | 5 m/s: median 0.89 (x), 0.86 (y); IQR x [0.81, 0.99]. 10 m/s: 0.80 (x), 0.75 (y); IQR x [0.68, 0.98] | — |

D3 failures by cause (40 axis fits): identified 21; k2 at its bound 0 (the data choose no
quadratic term) 10; |corr(k1, k2)| ≥ 0.95 5; relative SE ≥ 0.5 4. Wind–drag confounding is
moderate (median max |corr| 0.39), so the windows do separate wind from drag; what is not
separable is the split between the two drag terms over the airspeeds flown.

**B2a verdict (by the rules): drag form "linear dominates", reported as NOT IDENTIFIABLE from
these logs (D3); mixed not supported (D1); no thrust scaling (D2); coefficients stable across
airspeed (D4).**

## What this means

1. On real multirotors in this sample the drag is **mostly linear** in airspeed: the linear
   term carries ~85–90 % of the drag at 5 m/s and ~75–80 % at 10 m/s. Pure quadratic drag
   (the current truth model, CB D2) is the least supported form (worst holdout RMSE).
2. The split between the terms is not pinned down per vehicle (the quadratic term is often at
   0 or confounded with the linear one), so a filter cannot be given a known form: the honest
   model is both terms uncertain.
3. The B1b case (linear truth, quadratic filter) is therefore the **realistic** direction of
   mismatch, not a worst case. The A1e / B1a gains, obtained with a quadratic truth, are
   likely optimistic for real vehicles.
4. Limits: different airframes from the SK8 platform (only the form transfers); residual RMSE
   0.15–0.85 m/s² is dominated by vibration and unmodelled effects (one vehicle 2.8 m/s²);
   mission flight only (≈ 3–16 m/s); public logs without wind truth.

## Consequence for B1g (mapping fixed in the criteria)

"Not identifiable" → **both terms as STATE with broad priors, range from the D5 spread**:
drag = D1 v + D2 ‖v‖ v per body axis, D1 and D2 estimated with GNSS, priors covering a linear
share of ≈ 0.7–1.0 at 10 m/s (D5 IQR) around the platform's scale. Truth cases for B1g: the
D5 median split, both IQR ends, and the existing pure quadratic and pure linear cases. No
thrust scaling, no regime-dependent process noise (D2, D4).

Stage stops here (PLAN_v3 section 5).
