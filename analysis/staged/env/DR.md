# DR result: realistic drag, with E1g calibrating its own drag

- Criteria: `DR_criteria.md`, committed with the code before any DR flight (7804d35).
- Run on the user's machine: MATLAB R2022b, 504 flights, dev seeds 92184–92190 and 92199, 2026-11-14.
- Output: `DR_summary_output.txt`.
- No file is missing. 45 flights were infeasible. No flight diverged.

## Part 2, gust measurement: **PASS** (by the rule fixed before the run)

| set | cells | PASS | FAIL | NOT MEASURABLE |
|---|---|---|---|---|
| core | 63 | **60** | **0** | 3 (**4.8 %**, limit 20 %) |

- The NOT MEASURABLE cells are strong wind at 3 m/s (vp015, vp085) and light wind at 3 m/s at 2.2 m/s², where 3–4 of 8 flights abstain. They are slow flight with little air flow along body x.
- The code prints "PASS and ROBUST" because there are no robust cells in this stage (the drag error is now inside every flight). Read it as **PASS**.
- **The G1c limit-of-use cell** (dry02 / 3 m/s / 2.2 m/s², left out of the decision) **passes here** (ratio 0.77, |err| 0.032 m/s).
- **Median ratios of the flown cells:**
  - 0.89–1.09 at 0.15 m/s²;
  - 0.89–1.08 at 0.85 m/s²;
  - 0.77–1.13 at 2.2 m/s²;
  - strong wind reads 0.87–0.90 at 2.2 m/s².
- **With the calibrated, mostly linear form, the strong-wind reading no longer falls to 0.72** (G1c, sh08). The G1c robust failure is resolved.
- **Mean air-velocity error along x:**
  - E1g 0.07–1.41 m/s;
  - the passive E0, uncalibrated and noise-unaware, 0.8–5.6 m/s.

## Part 1, drag calibration: **LARGER than ±15 %** (by the rule fixed before the run)

| | value |
|---|---|
| flights calibrated | 459 of 459 |
| form chosen | **L (linear) in 450**, Q in 9. This matches B2a: real PX4 drag is linear-dominated |
| relative drag error at cruise, along the air flow | median **+0.022**; \|e\| median **0.048**, **p90 0.193**, max 0.742 |
| per vibration level, \|e\| median / p90 | 0.049 / 0.193; 0.049 / 0.198; 0.043 / 0.184 |
| 2σ coverage of the calibration's own uncertainty | **0.56**: the half-fit uncertainty is over-confident |

**Reading.**
- The typical calibration error (about 5 %) is well inside ±15 %.
- The tail is wider: one flight in ten is off by more than 19 %, and the worst by 74 %.
- Vibration does not change it.
- The calibration's own σ covers the truth only 56 % of the time, so it must not be used as is for an honest prediction (G4).

## Consequences (by the committed rule)

- **The measured e_cal distribution replaces ±15 %** in G3, the 3D stages and the safety map. Every flight now carries its own calibration error, so the rule is met by keeping the calibration step in every flight (`e1cal`), not by an assumed draw.
- **For G4 (honest prediction):** the calibration uncertainty given to E1g must be calibrated itself. It is over-confident (coverage 0.56), and in the L form it does not enter E1g's covariance at all (`DR_criteria.md`, limits). This is recorded for G4's design.
- **Fairness for G3:** PX4 users calibrate EKF2_BCOEF the same way. A fair G3 gives E0 and khgm the same calibrated drag, as well as the vehicle's noise. kdall learns its own drag scale. That goes into G3's criteria.

## Cause hypotheses for the calibration tail (not tested)

- **T1:** the figure-eight is flown at ≤ 2.8 m/s ground speed, so the fit extrapolates to the cruise air speed (3–14 m/s). A wrong form or slope at low air speed grows with that extrapolation.
- **T2:** the constant-wind assumption over 60 s fails in gusty or measured winds.
- **T3:** in a few flights the chosen form is the wrong one (9 Q choices).

## Full table (user's console)

| cell | flown | abst | s_hat / s_true | ratio med [IQR] | \|err\| med | verdict | ref: E0 ratio; \|V_x err\| E1g / E0 |
|---|---|---|---|---|---|---|---|
| dry02_v3_tdb2a+vp015 | 8 | 3 | 0.149 / 0.149 | 0.99 [0.98, 1.01] | 0.003 | PASS | 1.62; 0.24 / 1.97 |
| dry02_v5_tdb2a+vp015 | 8 | 0 | 0.170 / 0.162 | 1.01 [0.98, 1.03] | 0.003 | PASS | 1.29; 0.17 / 1.65 |
| dry02_v8_tdb2a+vp015 | 8 | 0 | 0.182 / 0.171 | 1.04 [1.02, 1.05] | 0.006 | PASS | 1.04; 0.11 / 0.82 |
| dry05_v3_tdb2a+vp015 | 8 | 3 | 0.390 / 0.371 | 1.01 [1.00, 1.03] | 0.010 | PASS | 1.44; 0.26 / 1.90 |
| dry05_v5_tdb2a+vp015 | 8 | 0 | 0.418 / 0.406 | 1.03 [1.01, 1.03] | 0.012 | PASS | 1.18; 0.27 / 1.87 |
| dry05_v8_tdb2a+vp015 | 8 | 0 | 0.454 / 0.428 | 1.08 [1.04, 1.08] | 0.029 | PASS | 1.01; 0.15 / 0.92 |
| dry10_v3_tdb2a+vp015 | 8 | 3 | 0.823 / 0.743 | 1.06 [1.04, 1.08] | 0.062 | PASS | 1.25; 0.54 / 1.99 |
| dry10_v5_tdb2a+vp015 | 8 | 0 | 0.863 / 0.812 | 1.07 [1.01, 1.09] | 0.058 | PASS | 1.17; 0.63 / 1.73 |
| dry10_v8_tdb2a+vp015 | 8 | 0 | 0.922 / 0.856 | 1.09 [1.06, 1.14] | 0.083 | PASS | 0.96; 0.40 / 1.12 |
| vk05_v3_tdb2a+vp015 | 8 | 3 | 0.390 / 0.379 | 1.00 [1.00, 1.01] | 0.006 | PASS | 1.43; 0.21 / 2.00 |
| vk05_v5_tdb2a+vp015 | 8 | 0 | 0.416 / 0.410 | 1.02 [1.00, 1.02] | 0.008 | PASS | 1.18; 0.27 / 1.71 |
| vk05_v8_tdb2a+vp015 | 8 | 0 | 0.450 / 0.430 | 1.06 [1.03, 1.06] | 0.023 | PASS | 1.01; 0.16 / 1.06 |
| light_v3_tdb2a+vp015 | 8 | 0 | 0.420 / 0.421 | 0.99 [0.90, 1.01] | 0.031 | PASS | 1.28; 0.28 / 2.02 |
| light_v5_tdb2a+vp015 | 8 | 0 | 0.430 / 0.421 | 1.01 [0.95, 1.03] | 0.025 | PASS | 1.06; 0.23 / 1.70 |
| light_v8_tdb2a+vp015 | 8 | 0 | 0.445 / 0.421 | 1.05 [1.02, 1.08] | 0.015 | PASS | 0.93; 0.26 / 0.99 |
| moderate_v3_tdb2a+vp015 | 7 | 2 | 0.594 / 0.602 | 0.97 [0.85, 1.04] | 0.027 | PASS | 1.39; 0.22 / 1.47 |
| moderate_v5_tdb2a+vp015 | 7 | 1 | 0.567 / 0.581 | 1.00 [0.92, 1.08] | 0.036 | PASS | 1.22; 0.16 / 1.66 |
| moderate_v8_tdb2a+vp015 | 7 | 0 | 0.604 / 0.586 | 1.00 [0.99, 1.12] | 0.028 | PASS | 1.01; 0.13 / 0.92 |
| strong_v3_tdb2a+vp015 | 6 | 3 | 1.354 / 1.439 | 0.89 [0.89, 1.08] | 0.185 | NOT MEASURABLE | 1.19; 0.71 / 2.78 |
| strong_v5_tdb2a+vp015 | 4 | 1 | 0.983 / 1.182 | 0.95 [0.95, 1.03] | 0.049 | PASS | 1.11; 1.08 / 3.39 |
| strong_v8_tdb2a+vp015 | 2 | 0 | 2.249 / 2.286 | 0.98 [0.97, 0.99] | 0.037 | PASS | 0.88; 0.84 / 2.01 |
| dry02_v3_tdb2a+vp085 | 8 | 2 | 0.142 / 0.149 | 0.92 [0.81, 1.01] | 0.012 | PASS | 1.97; 0.21 / 2.21 |
| dry02_v5_tdb2a+vp085 | 8 | 0 | 0.166 / 0.162 | 1.03 [0.92, 1.06] | 0.012 | PASS | 1.69; 0.19 / 1.65 |
| dry02_v8_tdb2a+vp085 | 8 | 0 | 0.180 / 0.171 | 1.04 [0.97, 1.07] | 0.014 | PASS | 1.28; 0.21 / 0.91 |
| dry05_v3_tdb2a+vp085 | 8 | 3 | 0.397 / 0.371 | 1.00 [0.97, 1.00] | 0.012 | PASS | 1.58; 0.29 / 2.37 |
| dry05_v5_tdb2a+vp085 | 8 | 0 | 0.421 / 0.406 | 1.01 [0.99, 1.02] | 0.005 | PASS | 1.41; 0.30 / 1.95 |
| dry05_v8_tdb2a+vp085 | 8 | 0 | 0.456 / 0.428 | 1.05 [1.04, 1.07] | 0.024 | PASS | 1.08; 0.32 / 1.49 |
| dry10_v3_tdb2a+vp085 | 8 | 3 | 0.818 / 0.743 | 1.04 [1.01, 1.05] | 0.030 | PASS | 1.88; 0.48 / 0.80 |
| dry10_v5_tdb2a+vp085 | 8 | 0 | 0.853 / 0.812 | 1.05 [1.03, 1.07] | 0.047 | PASS | 1.43; 0.55 / 1.93 |
| dry10_v8_tdb2a+vp085 | 8 | 0 | 0.929 / 0.856 | 1.08 [1.06, 1.16] | 0.103 | PASS | 1.09; 0.63 / 1.25 |
| vk05_v3_tdb2a+vp085 | 8 | 3 | 0.395 / 0.379 | 1.00 [0.96, 1.00] | 0.012 | PASS | 1.84; 0.26 / 1.85 |
| vk05_v5_tdb2a+vp085 | 8 | 0 | 0.419 / 0.410 | 1.00 [0.99, 1.01] | 0.004 | PASS | 1.32; 0.24 / 2.31 |
| vk05_v8_tdb2a+vp085 | 8 | 0 | 0.450 / 0.430 | 1.04 [1.03, 1.05] | 0.018 | PASS | 1.05; 0.35 / 1.14 |
| light_v3_tdb2a+vp085 | 8 | 2 | 0.411 / 0.421 | 0.99 [0.96, 1.12] | 0.028 | PASS | 1.88; 0.48 / 2.14 |
| light_v5_tdb2a+vp085 | 8 | 0 | 0.423 / 0.421 | 1.00 [0.96, 1.03] | 0.025 | PASS | 1.32; 0.49 / 2.87 |
| light_v8_tdb2a+vp085 | 8 | 0 | 0.440 / 0.421 | 1.05 [1.00, 1.08] | 0.021 | PASS | 1.07; 0.48 / 0.91 |
| moderate_v3_tdb2a+vp085 | 7 | 2 | 0.585 / 0.601 | 0.96 [0.88, 0.99] | 0.024 | PASS | 1.60; 0.70 / 3.00 |
| moderate_v5_tdb2a+vp085 | 7 | 2 | 0.590 / 0.580 | 1.04 [0.92, 1.07] | 0.045 | PASS | 1.41; 0.86 / 3.77 |
| moderate_v8_tdb2a+vp085 | 7 | 1 | 0.615 / 0.586 | 1.03 [0.99, 1.11] | 0.025 | PASS | 1.09; 0.82 / 2.64 |
| strong_v3_tdb2a+vp085 | 6 | 3 | 1.487 / 1.440 | 0.89 [0.89, 1.31] | 0.343 | NOT MEASURABLE | 1.37; 0.81 / 5.11 |
| strong_v5_tdb2a+vp085 | 4 | 1 | 0.984 / 1.183 | 0.95 [0.95, 1.19] | 0.193 | PASS | 1.39; 1.17 / 4.32 |
| strong_v8_tdb2a+vp085 | 2 | 0 | 2.272 / 2.288 | 0.98 [0.96, 1.00] | 0.021 | PASS | 1.00; 0.81 / 5.55 |
| dry02_v3_tdb2a+vp220 | 8 | 3 | 0.110 / 0.149 | 0.77 [0.00, 0.90] | 0.032 | PASS | 2.46; 0.21 / 1.92 |
| dry02_v5_tdb2a+vp220 | 8 | 0 | 0.173 / 0.162 | 0.99 [0.84, 1.13] | 0.030 | PASS | 7.61; 0.30 / 3.92 |
| dry02_v8_tdb2a+vp220 | 8 | 0 | 0.184 / 0.171 | 1.03 [0.92, 1.22] | 0.052 | PASS | 2.60; 0.25 / 3.83 |
| dry05_v3_tdb2a+vp220 | 8 | 3 | 0.376 / 0.371 | 0.90 [0.84, 1.03] | 0.035 | PASS | 5.06; 0.27 / 1.12 |
| dry05_v5_tdb2a+vp220 | 8 | 0 | 0.428 / 0.406 | 1.05 [0.96, 1.05] | 0.029 | PASS | 3.80; 0.38 / 4.52 |
| dry05_v8_tdb2a+vp220 | 8 | 0 | 0.463 / 0.428 | 1.06 [1.02, 1.12] | 0.041 | PASS | 1.94; 0.35 / 5.22 |
| dry10_v3_tdb2a+vp220 | 8 | 3 | 0.831 / 0.743 | 0.99 [0.99, 1.00] | 0.012 | PASS | 2.15; 0.36 / 1.27 |
| dry10_v5_tdb2a+vp220 | 8 | 0 | 0.860 / 0.812 | 1.05 [1.04, 1.08] | 0.042 | PASS | 3.16; 0.35 / 3.94 |
| dry10_v8_tdb2a+vp220 | 8 | 0 | 0.925 / 0.856 | 1.08 [1.06, 1.10] | 0.069 | PASS | 2.21; 0.39 / 4.48 |
| vk05_v3_tdb2a+vp220 | 8 | 3 | 0.375 / 0.379 | 0.90 [0.84, 1.03] | 0.038 | PASS | 2.80; 0.26 / 1.49 |
| vk05_v5_tdb2a+vp220 | 8 | 0 | 0.424 / 0.410 | 1.04 [0.95, 1.05] | 0.024 | PASS | 2.59; 0.38 / 5.13 |
| vk05_v8_tdb2a+vp220 | 8 | 0 | 0.457 / 0.430 | 1.05 [1.01, 1.10] | 0.038 | PASS | 2.64; 0.37 / 4.17 |
| light_v3_tdb2a+vp220 | 8 | 4 | 0.306 / 0.421 | 1.13 [1.02, 1.24] | 0.050 | NOT MEASURABLE | —; 0.49 / 2.22 |
| light_v5_tdb2a+vp220 | 8 | 0 | 0.408 / 0.421 | 0.99 [0.89, 1.05] | 0.049 | PASS | 3.85; 0.63 / 2.50 |
| light_v8_tdb2a+vp220 | 8 | 0 | 0.428 / 0.421 | 1.07 [0.90, 1.10] | 0.052 | PASS | 2.86; 0.63 / 2.11 |
| moderate_v3_tdb2a+vp220 | 7 | 3 | 0.608 / 0.601 | 1.03 [1.01, 1.05] | 0.031 | PASS | 2.24; 1.39 / 2.81 |
| moderate_v5_tdb2a+vp220 | 7 | 2 | 0.593 / 0.582 | 1.05 [0.96, 1.05] | 0.031 | PASS | 2.47; 1.36 / 3.81 |
| moderate_v8_tdb2a+vp220 | 7 | 0 | 0.616 / 0.589 | 1.05 [1.01, 1.10] | 0.043 | PASS | 2.75; 1.15 / 4.69 |
| strong_v3_tdb2a+vp220 | 6 | 2 | 1.450 / 1.440 | 0.87 [0.83, 0.91] | 0.218 | PASS | 1.63; 1.09 / 2.91 |
| strong_v5_tdb2a+vp220 | 4 | 0 | 1.379 / 1.181 | 0.90 [0.88, 0.92] | 0.334 | PASS | 1.86; 1.41 / 4.78 |
| strong_v8_tdb2a+vp220 | 2 | 0 | 2.016 / 2.293 | 0.90 [0.86, 0.93] | 0.277 | PASS | 2.30; 1.06 / 3.11 |
