# Why does learning the wind law not help on the real recordings? (2026-12-28, exploratory, development half only, nothing flown)
Question of the user after `RF.md`. The test half was not touched; E2 v5 is unchanged. 287 outages, 103 vehicles. Scripts and outputs: `why_learning_split.py/.txt`, `why_learning_mix.py/.txt`.

1. **It harms where it learns calm wind.** Log score of E2 minus its constant-law twin (dev law) by learned sigma: low (< 0.73 m/s) -1.19 [-2.31, -0.21], middle -0.19 [-0.52, 0.09], high (> 1.03) +0.49 [0.05, 0.97]. One of five splits looked at, no correction for that: a lead, not a finding.
2. **Leaning on a typical law when the wind looks calm removes the harm and gains nothing.** E2 if sigma >= 0.75, else the S7 constant: score -0.17 [-0.58, 0.13] (from -0.49), geometric error 24.1 m (24.6; constant 24.0), safe time at +-10 m 10.2 s (10.2; constant 10.0), scale cross-fitted over vehicles.
3. **The law is not what limits these flights.** Median error at 40 s: real 23.3 m, S8 simulation 12.9 m (1.8 times). E2 and the twin have nearly the same errors (rank correlation 0.91), while E2 and IAE have 0.60. HYPOTHESIS: the extra error comes from sensors, mounting or the drag learned in flight, and covers what the law could give. Wind, speed and airframes differ too, so 1.8 is not a clean ratio.
4. In S8 the learned law pays in light wind (1.16) and moderate wind (1.09) and nothing in strong wind (1.00) at +-10 m: it pays by daring to go farther on calm days, which is what fails first when the sensors are worse than modelled.

**Consequence:** a better law or a prior on it cannot make the difference on these recordings. The next question is what the other half of the error is; it can be asked on the development half only, and any new version needs new test data.

**Later the same day (`CAUSE.md`):** the hypothesis in item 3, that sensor errors cover a benefit of the learned law, is refuted: with attitude and sensor biases known the learned law is still not better than the constant one.
