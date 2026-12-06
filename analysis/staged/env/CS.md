# CS result: cluster map and safety map from E1h's own measurements (2D development)

- Criteria: `CS_criteria.md` (fc31c74).
- Run on the user's MATLAB on existing flights: train 567 (V3, OHR), test 357 (G3f, SC).
- Output: `CS_output.txt`.

## Decision: **FAIL** (by the fixed rule)

| W | test miss rate (≤ 5 %) | map / fixed HL ratio (CI above 1) | verdict |
|---|---|---|---|
| 20 m | 3.6 % [2.1, 6.1] — met | 1.10 [1.10, 1.13] — met | met |
| 50 m | **5.3 %** [3.4, 8.2] — **just above** | 1.18 [1.16, 1.20] — met | **NOT met** |

## What works

**The cluster map works.** From its own GNSS-phase measurements, the vehicle recognises its condition (wind regime × vibration group, 6 classes) in **73 %** of held-out flights, against 14 % by the most frequent class. The Brier score is 0.50 against 0.83 for the prior. Its errors are mostly to the neighbouring vibration group.

## What does not work, and why

**The safety map buys only +10–18 % over one fixed distance for all conditions.**
- The class oracle (knowing the true class exactly) is no better: median 35 / 72 m against the map's 35 / 70 m. So the classifier is not the bottleneck.
- The guaranteed distance at 95 % is about **25–40 % of the typical safe distance in every class**: L̂ 24–39 m at W 20 against median true L* 57–123 m. The bad tail is similar in every condition. This is G4's physical limit again (`g4_spread`): the wind after the loss is unknowable.

## Cause hypotheses (not tested; nothing fixed)

- **H1 (W 50, 5.3 %).** The class quantile is an empirical 5 % quantile without a finite-sample correction. A conformal (n + 1) correction would have made it slightly more cautious.
- **H2 (light wind, low vibration: 12–18 % misses).** The tail of that class is heavier in the test blocks than in training. E1h is weakest there (G3f), and its flights vary most.
- **H3 (little gain).** The condition class explains the median, but not the 5 % tail. Per-flight information predicts the tail better: E1h's own covariance is correlated with L* (ρ up to −0.68, `g4_spread`). G4b's covariance-based guaranteed distance was about 0.4 × the true L*, against 0.25–0.4 here.

## Next step (to the user)

- **(a)** Combine the two (no flight): the class from the cluster map, plus E1h's own covariance per flight, calibrated per class (G4b's method with the cluster-map class as the group).
- **(b)** Take the map as it is to ④ (the return rule), where what counts is whether the vehicle comes home.
