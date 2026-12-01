# DC result: E2 v2's drag calibration takes the wrong form (diagnosis); 2026-12-01

- Data: `dc_drag.csv` (`dc_export`, user's MATLAB, 150 S3 segments, no flight).
- Analysis output: below (script in the conversation; numbers from the CSV).

## Verified

1. **The truth drag is mostly linear.**
   - Median per unit mass: D1/m = 0.38 / 0.29 1/s (x / y); D2/m = 0.007 / 0.006 1/m.
   - The linear part is 91 % of the drag at 5 m/s and 84 % at 10 m/s (x axis).
2. **The calibration ('LQ' holdout choice) takes the quadratic form in 125 of 150 flights** (light 41, moderate 44, strong 40).
3. **With the quadratic form, the calibrated drag has the wrong shape in almost every flight.** Calibrated / true, median [5–95 %]:

   | airspeed | x | y |
   |---|---|---|
   | 3 m/s | 0.32 [0.27, 0.40] | 0.31 [0.24, 0.39] |
   | 5 m/s | 0.53 [0.45, 0.64] | 0.50 [0.39, 0.61] |
   | 8 m/s | 0.80 [0.69, 0.96] | 0.76 [0.58, 0.92] |
   | 12 m/s | 1.12 [0.93, 1.34] | 1.06 [0.83, 1.29] |

4. **With the linear form (25 flights)** the median is near 1 (1.01–1.21), but the spread is wide (0.59–2.34).
5. **Across flights, the size of the drag error at 8 m/s barely ranks E2 v2's L\*** (Spearman −0.15 to 0.29). The error is systematic, present in almost every flight. This fits OS: the truth drag lifts L\* by 1.44–1.58× in strong wind at long horizons.

## Fix candidate (stage DM)

Let the calibration also choose PX4's **mixed** form, linear + quadratic (EKF2_MCOEF + EKF2_BCOEF; already in `e1g_dragfit` as form 'M'), by the same holdout rule.

**Fairness:** the competitors use the same E1g calibration (G3b). If the mixed form helps, it helps them too. DM reports ours with it, and the competitors with and without it.
