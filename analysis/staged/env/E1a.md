# E1a result: gust reading of the new estimator E1g (gate G1b)

- Criteria: `E1a_criteria.md`, committed with the code before any E1a flight (621076e).
- Run on the user's machine: MATLAB R2022b, 728 flights, dev seeds 92125–92132, 2026-11-13/14.
- Output: `E1a_summary_output.txt`, copied from the user's console.
- No file is missing. 81 flights were infeasible for the mission (strong wind). 1 flight diverged before the loss; the summary does not name its cell.

## Decision: **PASS (G1b)** (by the rule fixed before the run; not ROBUST)

| set | cells | PASS | FAIL | NOT MEASURABLE |
|---|---|---|---|---|
| core | 63 | 51 | **0** | 12 (**19.0 %** of the 63 flown core cells; the limit is 20 %) |
| robust | 28 | 18 | 7 (all `vp280`) | 3 (strong wind, 2 flights each) |

The NOT MEASURABLE share is just under its limit:
- 9 of the 12 are at 3 m/s, where 4 of 8 flights abstained (|V_x| < 2 m/s). That is exactly the 50 % that makes a cell NOT MEASURABLE.
- The other 3 are strong wind at 5 and 8 m/s, with only 1–2 flights flown.

The NOT MEASURABLE cells are the same with or without vibration (dry02, dry05 and vk05 at 3 m/s). So the abstentions come from the path speed, not from vibration.

## Median ratio ŝ / s_true of E1g, flown and measured core cells

| vibration | E1g | G1 with E0's air velocity, same flights (reference) |
|---|---|---|
| none (`base`) | 0.89–1.05 | 0.91–1.06 |
| 0.15 m/s² (`vp015`) | 0.91–1.08 | 0.95–1.31 |
| 0.85 m/s² (`vp085`) | **0.89–1.07** | **1.16–3.04** |

- With vibration at the upper end of the real PX4 range (0.85 m/s²), E1g reads like without vibration. The same statistic with E0's air velocity reads 1.2–3× high on the same flights (moderate wind 2.0–2.2).
- **Mean air velocity along body x**, median error against the truth (reference):
  - vp085: E1g 0.07–0.63 m/s, E0 0.33–3.81 m/s;
  - base: both 0.10–0.53 m/s.

  That is the cause found after G1: E0's air velocity degrades under vibration, and E1g's own (noise-aware) air velocity does not.

## Robust cells

| case | result | ratios |
|---|---|---|
| drag calibration +15 % (`dp15`) | 6 PASS, 1 NOT MEASURABLE | 0.89–0.93 (reads about 9 % low) |
| drag calibration −15 % (`dm15`) | 6 PASS, 1 NOT MEASURABLE | 1.01–1.08 |
| truth drag law with a linear share (`sh08`) | 6 PASS, 1 NOT MEASURABLE | 0.77–1.10; moderate 0.77, at the band edge |
| vibration 2.8 m/s² (`vp280`, the one outlying B2a vehicle) | **7 FAIL** | 1.31–14.7 |

The drag calibration error of the ±15 % draw shifts the reading by under 10 %, inside the band.

## Cause hypotheses for the vp280 FAILs (not tested; nothing fixed)

At 2.8 m/s², E1g's mean air velocity is still close to the truth (0.19–0.61 m/s against E0's 1.15–14.5), so the G1 cause (air-velocity scaling) is not the main one here.

- **V1. Heading noise.** The gyro's g-sensitivity (0.1 °/s/g, the worst of the range) turns 2.8 m/s² of vibration into heading noise. E1g rotates the GNSS velocity with its own heading, and a slow heading error times the ground speed is coloured: the lag-1/2 extrapolation keeps it.
- **V2. Estimator variance.** After block averaging, the white noise in v_a′ is still several times the gust variance at 2.8 m/s². The extrapolation removes it in expectation, but its scatter is large. The wide IQRs (for example 7.7–17.1 in dry02) fit this. Some of it is also biased by the max(·, 0) clipping and by the median over 8 flights.
- **V3. Leakage through the drag fusion.** With R raised by about 2.8², E1g leans more on its process model. A slow error in tilt or bias can then enter f′ as coloured noise.

The vp280 vehicle is outside the 0.15–0.85 range of the other 19 B2a vehicles. Its 2.8 m/s² includes unmodelled effects, so it is an upper bound.

## What it means

- The gust measurement of the new estimator (block ②) works under realistic conditions:
  - synthetic and measured winds, from light to strong;
  - path speeds of 5–8 m/s (3 m/s only for winds with a mean airflow along body x);
  - vibration up to 0.85 m/s²;
  - a drag calibration error of ±15 %;
  - a different truth drag law.
- **Limits of use:** an outlying vehicle with 2.8 m/s² post-filter vibration; slow flight (3 m/s) in crosswind or tailwind, where it abstains.
- Next gate (G3, `E1_gates.md`): E1g flies the vehicle in closed loop, and its safe distance is compared with E0, kdall and khgm on the same seeds. G4 (honest prediction) and G5 (robustness) follow. That step goes to the user.

## Limits

- 8 seeds per cell; no CI.
- The NOT MEASURABLE share (19.0 %) is close to its 20 % limit.
- E1g was passive; closed loop is not tested yet.
- White vibration.
- The `results/env/e1a_*.mat` flights are on the user's machine only.
