# LEARN: how long must E2 observe the wind? 60 s is enough at +-10 m; 300 s at both widths (result, 2026-12-26)
Run 51962959828 (request f01ef79, rules and program before it in ce17a8c, 119 parts, 2 h 40 min, no failed job): 600 S7 segments x three windows = 1800 flights. Output `LEARN_output.txt`. Mechanics C0-C2, L, W, R all PASS.

**Reading by the rule of `LEARN_criteria.md` Section 4 (+-10 m, E2's frozen scale 1.2): ENOUGH at 300 s, 120 s and 60 s. "Observing the wind for 60 s is enough"; no window was shown to be too short.**

| wind observed for the last | lost, +-10 m | mean safe distance | farther than without learning, +-10 m | lost, +-25 m | farther, +-25 m |
|---|---|---|---|---|---|
| 60 s | 28 = 4.7 % [3.1, 6.3] | 88.5 m | **1.118 [1.090, 1.147]** | **54 = 9.0 %** | 1.272 |
| 120 s | 24 = 4.0 % [2.6, 5.5] | 88.6 m | **1.120 [1.094, 1.144]** | **42 = 7.0 %** | 1.292 |
| 300 s | 14 = 2.3 % [1.3, 3.5] | 87.5 m | **1.105 [1.085, 1.125]** | 28 = 4.7 % | 1.290 |
| 900 s (E2 as it is) | 14 = 2.3 % [1.3, 3.5] | 86.1 m | 1.088 [1.069, 1.106] | 17 = 2.8 % | 1.261 |

## What must be said with it
- **A short window pays with safety.** 60 s loses twice as many flights as 900 s at +-10 m (28 against 14; 17 flights are lost only with 60 s, 2 only with 900 s), and the interval of its lost share reaches 6.3 %: at most 5 % is met by the count, not proven.
- **At +-25 m 60 s and 120 s are NOT enough** (9.0 and 7.0 % lost; secondary, not judged). 300 s holds both limits. **The advice for the paper: 300 s; 60 s only for the narrow corridor.**
- The small gain in distance of the short windows (1-3 %) is not a better filter: at its own calibrated scale (1.4) the 60 s window flies 81 m, less far than E2 with 900 s (86 m). It trusts itself more: median T 2.1 s against about 7 s (S7 laws).
- In strong wind learning brings nothing at +-10 m with any window (1.00-1.01), as at S8.
- **The time to learn the wind, not the time to prepare the filter.** Take-off, four figure-eight loops (180 s) and the bias estimates were not shortened; every flight had at least 340 s of GNSS. A loss right after take-off was not tested.
- S7 numbers: the scale 1.2 was fixed on these segments with the 900 s window. A side table, not a result like S8.

## Against the expectation written before (HYPOTHESIS there)
Expected lost at +-10 m 8.6 / 5.0 / 3.5 % for 60 / 120 / 300 s, found 4.7 / 4.0 / 2.3 %. 300 s right, 120 s passed (it was open), **60 s wrong**: the one-axis model was too pessimistic. Why was not looked into.

## Check of the numbers
Separate code from the raw tables (own loss count, own day bootstrap): same means and ratios to the last digit, interval ends within 0.006. Its lost counts are lower by 2-3 for every row: flights that never entered the final pass, which the rule counts as lost (2, 3, 3 of 600).

**E2 keeps its 900 s window, as fixed before the run.** Stage closed.
