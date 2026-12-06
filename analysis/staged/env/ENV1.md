# Stage ENV1 result: dev envelope (MATLAB R2022b, N = 50) — gate **PASS**

Criteria: `ENV1_criteria.md` (9a1cc43), committed before any ENV1 flight.
- Run on the user's machine with MATLAB R2022b, code 2f4ce0c, after ENV0a / ENV0b passed there.
- 2350 (cell, seed) flights: 2183 flown and 167 infeasible, with mean airspeed > 14.7 m/s (mostly strong wind at 5–10 m/s). None missing.
- Summary: `env1_summary` → `results/env_matlab/env1_summary.mat` and `env1_tables.md` (copied from the user, not in git).
- Extra paired ratios, not in the auto-tables, come from the same `S.D` with `wsr_hl`.

**Gate (pipeline verified, figures and tables produced): PASS.** Every ranking below is **dev only**.

## 1. Ours (kd) against A1 (E0, PX4-style), safe distance D_ε, heading held (Y0)

HL of the per-seed ratio D_ε(kd) / D_ε(E0) [95 % CI]:

| wind | 2 m/s | 5 m/s | 8 m/s | 10 m/s |
|---|---|---|---|---|
| light (MoTUS), ε 50 | 1.18 [1.12, 1.24] | 1.22 [1.15, 1.29] | 1.35 [1.25, 1.44] | 1.36 [1.26, 1.48] |
| moderate (WFIP2), ε 50 | 1.16 [1.10, 1.23] | 1.25 [1.17, 1.35] | 1.40 [1.30, 1.52] | 1.57 [1.40, 1.74] |
| strong (WFIP2), ε 50 | 1.38 [1.31, 1.47] | 1.39 [1.31, 1.54] | 1.47 [1.24, 2.05] | 1.63 [1.20, 2.81] |
| light, ε 25 | 1.14 [1.08, 1.23] | 1.22 [1.15, 1.30] | 1.23 [1.17, 1.33] | 1.27 [1.20, 1.34] |
| strong, ε 25 | 1.32 [1.24, 1.42] | 1.33 [1.24, 1.51] | 1.32 [1.18, 1.93] | 1.40 [1.10, 2.09] |

- At ε 25 and 50 m the lower CI bound is **> 1 in all 47 cells**:
  - synthetic winds 1.06–2.31 (largest in steady wind at 8–10 m/s);
  - model-error cells 1.19–1.37.
- Strong wind at 8 / 10 m/s rests on 7 / 5 feasible flights; its wide CIs say so.

## 2. Safe distance D_50 [m], medians (Y0)

| estimator | light 2 / 5 / 8 / 10 m/s | moderate 2 / 5 / 8 / 10 m/s | strong 2 / 5 / 8 / 10 m/s |
|---|---|---|---|
| **kd (ours)** | **148 / 292 / 415 / 479** | **103 / 254 / 403 / 507** | **62 / 155 / 241 / 318** |
| E0 (A1) | 125 / 252 / 303 / 356 | 80 / 191 / 294 / 322 | 47 / 113 / 180 / 224 |
| cons15 | 145 / 323 / 402 / 438 | 115 / 289 / 406 / 507 | 61 / 147 / 208 / 257 |
| hold (A3) | 114 / 246 / 296 / 310 | 82 / 197 / 261 / 306 | 39 / 94 / 133 / 164 |

- kd / lin (A2) at 5 m/s: 4.1× (light), 16× (moderate), 14× (strong). A2's still-air model fails once there is any wind.
- A0 (INS) passes 1 km of deviation within the first 1 km flown in 45 of 47 cells (not calm / steady 2 m/s at 10 m/s).

## 3. Ablations and factors

| question | result (D_50 HL [CI], Y0) | reading |
|---|---|---|
| Fixed drag × 1.5 (cons15) vs E0 | measured winds 1.15–1.72; Dryden / von Kármán 1.01–1.36; **calm / steady at 5–10 m/s 0.22–0.79** | Biasing the drag high helps in turbulence but **is harmful in calm or steady wind at speed**. Not robust. |
| cons15 vs kd | measured winds 0.72–1.08 (moderate 1.05–1.08, CIs contain 1); calm / steady at speed 0.14–0.68 | kd matches the fixed bias where it helps and avoids its failure where it hurts. **kd is the robust version of the C2 design rule.** |
| NN (kdnn vs kd) | 0.96–1.02 in all measured / turbulent and model-error cells; **sh08 0.99 [0.89, 1.12]**; calm / steady mixed (0.82–1.33) | **No navigation benefit, even where the drag shape is wrong.** The residual is learnt (N2), but it does not lengthen D_ε. A negative result. |
| Yaw Y1 (90° turn) vs Y0 | E0 0.75–1.03, mostly 0.85–0.95 (CI < 1 in most measured-wind cells); kd 0.69–1.11 | One heading change after the loss does **not** help, and usually hurts. |
| Yaw Y2 (one ±180° period) vs Y0 | E0 0.82–1.09; kd 0.68–1.14 | Neutral to harmful. This confirms the R0–C3 negative result, now for finite, realistic manoeuvres. |
| No take-off calibration | kd / E0 1.25; yaw Y1 0.72–0.77 | Ranking unchanged. |

## 4. Long range (deviation ≫ ε): a trade-off

At deviations of hundreds of metres, kd's error grows faster than E0's in turbulent and measured wind. Median e at 3 km, 5 m/s:

| wind | kd | E0 | cons15 |
|---|---|---|---|
| light | 883 m | 287 m | 242 m |
| strong (2 km) | 644 m | 465 m | 331 m |

In calm and steady wind, kd is better at long range too.

- kd buys safe distance for the safety-relevant thresholds (≤ 50 m). It loses beyond them.
- Hypothesis, to be tested: the released drag scale keeps drifting with no GNSS, trading against the wind. Early on, the biased-high value damps the velocity error. Later the drift itself adds error.
- This is reported, not tuned away. ENV2 adds ε = 100 m and e(1, 2, 3 km) so that the trade-off is measured on held-out seeds.

## 5. What this means for the paper (dev; to be confirmed in ENV2)

1. **Envelope:** in measured wind, the safe distance to ε = 50 m with ours is about **150–480 m in light wind, 100–510 m in moderate and 60–320 m in strong** (2–10 m/s). A PX4-style EKF reaches about 15–37 % less.
2. **Ours vs published baselines:** kd extends D_25 and D_50 over A1 in all 47 conditions (dev), and over A2 / A3 by large factors. It is robust where a fixed conservative drag fails (calm / steady at speed).
3. **Negative results with mechanisms:** finite yaw manoeuvres do not help; the learned drag residual does not help navigation, though it learns the residual; online learning from the filter's own labels is circular (ENV0b).
4. **Limitation:** at long range (deviation ≫ 50 m), kd drifts faster than E0 in turbulent wind.
