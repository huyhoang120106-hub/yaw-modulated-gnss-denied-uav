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

## Why no fitting method can fix it on the current calibration flight (2026-12-01; `dc_excitation_diag.m`, 8 Octave pilot flights)

**Verified on the stored calibration data:**

1. **The heading does not change at all** during the calibration window (range 0°): the figure-eight is flown with the heading held (NM).
2. **The true airspeed covers a narrow, one-sided band around the wind**, never near zero on the loaded axis:

   | wind | airspeed, 5–95 % | body y range (strong wind) |
   |---|---|---|
   | light / moderate | 4.4–9.4 m/s | |
   | strong | 8.4–17.4 m/s | −17.2 to −8.5 m/s |

3. **The filter's mean wind at the calibration is 0.2–2.9 m/s off the truth** (2–3 m/s in strong wind).

**Reading (structural):**
- **Bias and wind are confounded.** With the heading fixed, a constant wind w and an accelerometer bias b enter the model the same way (for the linear form, c R'w and b cannot be told apart). The calibration has to borrow the filter's wind to separate them, and that is the circular step.
- **The drag shape outside the flown band is extrapolated**, so L, Q and M fit the band equally well (planted test: equal holdout RMSE).

**Consequence:** no estimator can recover the drag shape from this flight. The fix needs **more information in the calibration flight**: heading changes (they separate bias from wind and turn both body axes into the wind) and a wider airspeed range. This is a mission-design decision for the user.
