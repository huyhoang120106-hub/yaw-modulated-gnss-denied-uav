# NM step 1 result (development, no gate; dev block I, 92601–92650; `NM_output.txt`)

Read as fixed in `NM_criteria.md`. E1h, E1hd, E1hdc × 6 cells × 50 seeds, no file missing. Only the final pass counts.

## 1. What the rehearsals add (E1hd / E1h): the review's question

| cell | W 20 | W 50 |
|---|---|---|
| light, low vib. | **1.21 [1.05, 1.40]** | 1.12 [0.95, 1.32] |
| moderate, low vib. | **1.24 [1.09, 1.40]** | **1.20 [1.10, 1.35]** |
| light, mid vib. | 1.12 [0.99, 1.25] | 1.04 [0.87, 1.22] |
| moderate, mid vib. | **1.25 [1.08, 1.41]** | **1.16 [1.01, 1.33]** |
| light, high vib. | 1.13 [1.00, 1.27] | 0.99 [0.84, 1.18] |
| moderate, high vib. | **1.24 [1.08, 1.43]** | **1.21 [1.07, 1.38]** |

- **With the rehearsals the final pass goes 12–25 % farther**: CI above 1 in 7 of 12, below nowhere.
- The gain is clearest in **moderate wind** (all 6 above), where the earlier design had no room left (CE3).
- In light wind at mid and high vibration it is level or small.
- So removing the rehearsals costs up to a quarter of the safe distance.

## 2. Open against closed loop (E1hdc / E1hd)

- 0.92–1.02, **every CI contains 1** (light wind, high vibration, W 20: upper bound 1.00).
- Flying the rehearsals closed loop **does not help**. The open-loop drift curve was not the weakness the review feared, at least on this mission. Hypothesis: the drift comes from the estimator's error dynamics, which barely depend on the small deviation of the vehicle's own path; the closed loop adds the transients at each switch back.

## 3. The variant for step 2 (the fixed rule)

- Both rehearsal variants have the larger median than E1h in a majority of the 12 (cell, W) pairs (E1hd 10, E1hdc 11).
- Between them, E1hd has the larger median in 7 pairs, E1hdc in 3, 2 ties (median of the medians 116 against 115.5 m).
- **By the rule, step 2 flies E1hd.**

## 4. Logged, not judged; three things to check before step 2

1. **Entered:** 0.78–0.84 in light wind, 0.91 in moderate wind at mid vibration, 1.00 elsewhere. The share is the same for all three flyers, so it comes from the seed or the mission, not from the rehearsals. In MR every adaptive flyer entered in 98–100 %. Not yet explained; a diagnostic snippet goes to the user.
2. **Loops:** the median is 4 everywhere, the cap. The settling rule (wind estimate change < 0.3 m/s between loop ends) almost never stops the figure-eight earlier.
3. **|b_a error| at the entry: 0.26–0.69 m/s²**, larger at low vibration. The filter's bias state is an effective bias that also absorbs drag-model error on a straight leg (OHR), so this is not the sensor bias error alone. To be looked at with item 1.
- Paired n: 39–46. In moderate wind 4 seeds have no final pass for any flyer, as in MR (5 seeds there).

## Context (not a comparison: other seeds and another design)

E1hd's medians here (W 20: 79–105 m; W 50: 127–202 m) are about 15–25 % below MR's (89–120 / 169–248 m). MR had the pre-loss figure-eight and rehearsals, and different seeds.

## What follows (to be confirmed by the user)

1. The diagnostic of the flights that did not reach the final pass (item 1).
2. Step 2: the four competitors and E0 (PX4) on the same seeds, against E1hd (1500 flights).
