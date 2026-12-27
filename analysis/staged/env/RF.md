# RF: whole filters on recorded real flights with GNSS hidden - result of the test half (2026-12-27)
Rules: `RF_criteria.md` (Sections 1-14), frozen before the test half was opened (`RF_freeze.json`, commit b991a2a). Run 52071436754, once, 42 of 42 jobs, no repair. Judged once: `rf_eval.py --half test`, `rf_scale.py --judge`. Table: `RF_test_outages.csv.gz` (log ids and numbers only).
Main numbers recomputed with separate code: equal to the last printed digit.

## Reading (Section 6): **NOT CONFIRMED - E2's own error bound is too small on real flights**
E2 drifts less than every published rival, but the pre-registered reading needs both that and an honest bound.

**Checks:** all PASS. 363 outages of 130 vehicles flown; R8 (compass) takes out 28; V3 drops 12 of 335 = 3.6 % (limit 10 %); **323 outages, 115 vehicles judged**. No GNSS sample after a cut reached a filter.

| 40 s after the cut, every vehicle once | geo. mean error, m | rival / E2 (90 % interval) | E2 is | inside own 95 % ellipse |
|---|---|---|---|---|
| **E2** | 21.6 | - | - | **78 % [73, 82]** |
| IAE | 34.2 | 1.58 [1.44, 1.73] | BETTER | 66 % |
| VB (q 0.05) | 32.6 | 1.51 [1.39, 1.64] | BETTER | 70 % |
| PX4, with heading | 46.0 | 2.13 [1.88, 2.41] | BETTER | 84 % |
| Crocoll | 26.9 | 1.24 [1.13, 1.36] | BETTER | 69 % |
| constant law from S7 | 20.3 | 0.94 [0.89, 1.00] | **WORSE** | 77 % |

- **F1:** 37 % less error than IAE, 34 % less than VB, 53 % less than PX4, 19 % less than Crocoll.
- **F2 NOT MET:** 78 %, at least 80 % needed.
- **F3: learning WORSE.** Log score of the learned law minus the constant law fitted on dev: -0.44 [-0.90, -0.05].
- Without the compass rule: 1.57, 1.50, 2.15, 1.24, 0.95, coverage 78 %, 25 of 363 dropped; the same reading. R8 changed nothing.
- S8 stop rule with the scales from simulation: every filter loses far more than 5 % (E2 13.4 % at +-10 m, the others 14.0-22.0 %).

## F4, safe time at equal safety, scales from the dev half (side result, does not change the reading)
| | E2 | IAE | VB | PX4 | Crocoll | constant law |
|---|---|---|---|---|---|---|
| +-10 m: lost | 4.3 % (limit 5.1: SAFE) | 4.6 % | 4.0 % | 6.5 % | 4.6 % | 4.3 % |
| +-10 m: mean safe time, s | **9.7** | 9.4 | 9.4 | 7.5 | 9.3 | 9.9 |
| E2 / it | - | 1.031 [1.016, 1.046] | 1.030 [1.018, 1.042] | 1.293 [1.249, 1.338], unequal safety | 1.045 [1.031, 1.060] | 0.986 [0.984, 0.989] |
| +-25 m: lost | 4.64 % (limit 4.62: **NOT SAFE**) | 3.1 % | 3.4 % | 5.0 % | 4.3 % | 3.1 % |

- **+-10 m: E2 stays safe longer than IAE, VB and PX4 at equal safety**, by 3 % against IAE and VB: small. The constant law is 1.4 % ahead of E2.
- **+-25 m: no claim.** 15 of 323 lost, 14 would have passed. The rule is not bent for one flight; the ratios (1.13-1.38) are not to be quoted as a win.
- Its own bound does carry information: stopping by it gives 1.27 times the safe time of the best fixed stop time (7.8 s).

## What the paper may say
1. On 115 real drones whose recorded sensors were replayed with GNSS hidden, E2's error after 40 s is 19-53 % smaller than that of IAE, VB, PX4's filter and Crocoll's.
2. Its own 95 % bound held 78 % of the errors: too optimistic. No filter reached 95 %. A scale calibrated in simulation does not carry over; one calibrated on other real drones does at +-10 m.
3. **Learning the wind in flight gave no gain on these recordings; a constant law was slightly better.** The gain of S8 (8 % at +-10 m) is a simulation result with measured wind and must be stated as such.

It may not say: "flight tested", "confirmed on real flights", "learning the wind lowers the drift on real drones".

## Why learning does not help here (HYPOTHESES, none tested)
- These flights are slow and nobody chose windy days: sensor and mounting errors may outweigh the wind.
- The law is learned from the filter's own wind estimate; real vibration and a drag learned in the same flight can pass for wind.
- The window before the cut is 300 s or a little more, with unplanned manoeuvres.

**STOP.** The test half is used up. No version may be tuned on it.
