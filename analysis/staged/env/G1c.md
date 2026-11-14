# G1c result: E1g's gust measurement at real vibration levels, E1g flying

- Criteria: `G1c_criteria.md`, committed with the code before any G1c flight (724876e); pilot 2 disclosed in f0f5a17.
- Run on the user's machine: MATLAB R2022b, 672 flights, dev seeds 92191–92198, 2026-11-14.
- Output: `G1c_summary_output.txt`, copied from the user's console.
- No file is missing. 81 flights were infeasible (strong wind). No flight diverged.

## Decision: **FAIL** (by the rule fixed before the run): 1 core cell of 60 flown

| set | cells | PASS | FAIL | NOT MEASURABLE | NOT FLOWN |
|---|---|---|---|---|---|
| core | 63 | **59** | **1**: dry02, 3 m/s, vp220 | 0 | 3 (strong at 8 m/s) |
| robust | 21 | 20 | 1: strong, 5 m/s, sh08+vp085 (2 flights) | 0 | 0 |

**The failing core cell** is the corner of the grid: weakest turbulence (s_true 0.16 m/s, so the absolute rule applies), slowest path speed (3 m/s), highest vibration (2.2 m/s²).
- Median |err| is 0.155 m/s against the limit of 0.1.
- The ratio is 1.25, with an IQR of [0.00, 1.89]: very wide, some flights clipped to 0.

## Median ratio ŝ / s_true, flown core cells

| vibration | E1g (this stage) | reference: the same statistic from the passive E0's quantities |
|---|---|---|
| 0.15 m/s² | **0.93–1.01** | 1.00–1.54 |
| 0.85 m/s² | **0.93–1.05** | 1.11–2.94 |
| 2.2 m/s² | **0.94–1.19** (failing cell 1.25) | 2.2–36 |

- **Against E1a (E0 flying, lag-1/2):** at 0.85 m/s² the readings tighten from 0.89–1.07 to 0.93–1.05. At 2.2 m/s² they are near 1 everywhere except the weak-gust, slow corner.
- **The NOT MEASURABLE share falls from 19 % (E1a) to 0 %.** At most 1 or 2 of 8 flights abstain per cell; with E1g flying, the 3 m/s cells keep enough air flow.
- **Mean air-velocity error along x:**
  - E1g 0.08–0.92 m/s;
  - the passive E0 1.4–5.0 m/s at 2.2 m/s².

## Robust cells

| case | result | ratios |
|---|---|---|
| calibration +15 % (`dp15`) | 7 PASS | 0.89–0.98 |
| calibration −15 % (`dm15`) | 7 PASS | 1.03–1.10 |
| drag law with a linear share (`sh08`) | 6 PASS, 1 FAIL | 0.98–1.17 in light and synthetic winds; **moderate 0.80** (near the edge); **strong 0.72** (FAIL, 2 flights) |

## Cause hypotheses (not tested; nothing fixed)

**C1, the failing core cell.** At 3 m/s the air speed is lowest, so the drag sensitivity (m_x J) is smallest, and the block-averaged accelerometer noise maps into the largest air-velocity noise. At 2.2 m/s² that noise is far above a 0.16 m/s gust. The lag-1 statistic is unbiased against white noise, but its scatter (IQR 0–1.9) is larger than the gust itself, and the max(·, 0) clipping and the 8-seed median do the rest. In practice it reads about 0.27 m/s instead of 0.16 m/s.

**C2, the strong sh08 cell.** E1g linearises a **quadratic** drag law (J = |V| I + VVᵀ/|V|). With a truth law that is mostly linear, the true sensitivity is closer to a constant. The air-velocity fluctuation is then mis-scaled by a factor that grows with air speed, and strong wind gives the highest air speed. It reads low, and moderate wind (0.80) shows the same trend. This is consistency check 2 of `PLAN_v4.md` Section 4c (realistic drag law, with E1g's calibrated effective form), which was already scheduled before the 3D port.

## What it means

- At the real vibration levels, with E1g flying, the gust measurement is accurate in 59 of 60 flown core cells.
- Two limits remain:
  - **(i)** very weak turbulence (about 0.16 m/s) at slow flight (3 m/s) with borderline vibration (2.2 m/s²): it reads about 0.1 m/s too high;
  - **(ii)** a mostly-linear real drag law in strong wind: it reads about 25 % low.
- (ii) is addressed by the planned realistic-drag step. How to treat (i) (scope limit, or a change) goes to the user.

## Full table (user's console)

| cell | flown | abst | s_hat / s_true | ratio med [IQR] | \|err\| med | verdict | ref: E0 ratio; \|V_x err\| E1g / E0 |
|---|---|---|---|---|---|---|---|
| dry02_v3_vp015 | 8 | 1 | 0.166 / 0.160 | 1.00 [0.99, 1.04] | 0.003 | PASS | 1.12; 0.12 / 0.14 |
| dry02_v5_vp015 | 8 | 0 | 0.184 / 0.187 | 1.00 [0.98, 1.01] | 0.004 | PASS | 1.03; 0.18 / 0.15 |
| dry02_v8_vp015 | 8 | 0 | 0.189 / 0.193 | 1.00 [0.98, 1.00] | 0.004 | PASS | 1.00; 0.17 / 0.07 |
| dry05_v3_vp015 | 8 | 1 | 0.422 / 0.401 | 1.00 [0.99, 1.04] | 0.016 | PASS | 1.05; 0.16 / 0.21 |
| dry05_v5_vp015 | 8 | 0 | 0.454 / 0.467 | 1.00 [1.00, 1.02] | 0.007 | PASS | 1.04; 0.21 / 0.23 |
| dry05_v8_vp015 | 8 | 0 | 0.470 / 0.482 | 1.00 [0.99, 1.00] | 0.007 | PASS | 1.02; 0.29 / 0.29 |
| dry10_v3_vp015 | 8 | 1 | 0.841 / 0.802 | 1.00 [0.99, 1.04] | 0.030 | PASS | 1.01; 0.22 / 0.24 |
| dry10_v5_vp015 | 8 | 0 | 0.890 / 0.934 | 0.98 [0.97, 1.01] | 0.024 | PASS | 1.01; 0.25 / 0.21 |
| dry10_v8_vp015 | 8 | 0 | 0.940 / 0.964 | 0.99 [0.98, 1.01] | 0.016 | PASS | 1.02; 0.31 / 0.29 |
| vk05_v3_vp015 | 8 | 1 | 0.424 / 0.406 | 0.98 [0.98, 1.03] | 0.015 | PASS | 1.02; 0.17 / 0.16 |
| vk05_v5_vp015 | 8 | 0 | 0.449 / 0.462 | 0.99 [0.98, 1.00] | 0.007 | PASS | 1.03; 0.21 / 0.19 |
| vk05_v8_vp015 | 8 | 0 | 0.461 / 0.478 | 0.99 [0.97, 0.99] | 0.009 | PASS | 1.02; 0.28 / 0.29 |
| light_v3_vp015 | 8 | 0 | 0.292 / 0.295 | 0.97 [0.95, 0.97] | 0.009 | PASS | 1.12; 0.30 / 0.36 |
| light_v5_vp015 | 8 | 0 | 0.287 / 0.295 | 0.96 [0.96, 0.97] | 0.010 | PASS | 1.02; 0.31 / 0.16 |
| light_v8_vp015 | 8 | 0 | 0.285 / 0.295 | 0.96 [0.95, 0.97] | 0.013 | PASS | 1.00; 0.30 / 0.20 |
| moderate_v3_vp015 | 8 | 1 | 1.059 / 0.980 | 1.01 [1.00, 1.09] | 0.062 | PASS | 1.39; 0.39 / 1.26 |
| moderate_v5_vp015 | 8 | 0 | 1.020 / 0.981 | 1.00 [0.97, 1.05] | 0.054 | PASS | 1.29; 0.53 / 1.37 |
| moderate_v8_vp015 | 6 | 0 | 0.968 / 1.016 | 0.98 [0.94, 1.02] | 0.029 | PASS | 1.17; 0.57 / 1.23 |
| strong_v3_vp015 | 3 | 0 | 1.019 / 1.105 | 0.93 [0.93, 1.00] | 0.066 | PASS | 1.54; 0.32 / 2.04 |
| strong_v5_vp015 | 2 | 0 | 1.037 / 1.073 | 0.96 [0.93, 0.99] | 0.036 | PASS | 1.44; 0.39 / 2.43 |
| strong_v8_vp015 | 0 | 0 | — | — | — | NOT FLOWN | — |
| dry02_v3_vp085 | 8 | 1 | 0.192 / 0.160 | 1.05 [0.93, 1.21] | 0.027 | PASS | 2.75; 0.12 / 1.82 |
| dry02_v5_vp085 | 8 | 0 | 0.199 / 0.187 | 1.05 [1.03, 1.07] | 0.011 | PASS | 2.00; 0.19 / 0.79 |
| dry02_v8_vp085 | 8 | 0 | 0.198 / 0.193 | 1.02 [1.01, 1.03] | 0.005 | PASS | 1.39; 0.24 / 0.64 |
| dry05_v3_vp085 | 8 | 1 | 0.437 / 0.401 | 1.02 [0.99, 1.08] | 0.021 | PASS | 1.47; 0.15 / 1.85 |
| dry05_v5_vp085 | 8 | 0 | 0.459 / 0.467 | 1.01 [1.00, 1.02] | 0.008 | PASS | 1.39; 0.22 / 0.94 |
| dry05_v8_vp085 | 8 | 0 | 0.475 / 0.482 | 1.01 [1.00, 1.01] | 0.006 | PASS | 1.17; 0.29 / 0.27 |
| dry10_v3_vp085 | 8 | 2 | 0.828 / 0.802 | 0.99 [0.90, 1.02] | 0.034 | PASS | 1.30; 0.19 / 1.72 |
| dry10_v5_vp085 | 8 | 0 | 0.902 / 0.934 | 1.00 [0.99, 1.01] | 0.014 | PASS | 1.19; 0.27 / 1.67 |
| dry10_v8_vp085 | 8 | 0 | 0.943 / 0.964 | 0.99 [0.99, 1.01] | 0.012 | PASS | 1.11; 0.34 / 0.78 |
| vk05_v3_vp085 | 8 | 1 | 0.443 / 0.406 | 1.01 [0.99, 1.07] | 0.021 | PASS | 1.57; 0.14 / 1.49 |
| vk05_v5_vp085 | 8 | 0 | 0.456 / 0.462 | 1.00 [0.99, 1.01] | 0.004 | PASS | 1.64; 0.22 / 0.76 |
| vk05_v8_vp085 | 8 | 0 | 0.466 / 0.478 | 1.00 [0.99, 1.00] | 0.004 | PASS | 1.16; 0.29 / 0.69 |
| light_v3_vp085 | 8 | 1 | 0.303 / 0.295 | 1.05 [1.02, 1.08] | 0.020 | PASS | 2.44; 0.14 / 3.38 |
| light_v5_vp085 | 8 | 0 | 0.300 / 0.295 | 0.99 [0.97, 1.02] | 0.010 | PASS | 2.02; 0.16 / 2.64 |
| light_v8_vp085 | 8 | 0 | 0.293 / 0.295 | 0.97 [0.96, 1.00] | 0.009 | PASS | 1.22; 0.24 / 0.90 |
| moderate_v3_vp085 | 8 | 1 | 1.097 / 0.980 | 1.05 [1.00, 1.08] | 0.066 | PASS | 2.59; 0.69 / 1.71 |
| moderate_v5_vp085 | 8 | 0 | 1.019 / 0.984 | 1.02 [0.96, 1.04] | 0.053 | PASS | 2.10; 0.53 / 2.26 |
| moderate_v8_vp085 | 6 | 0 | 0.982 / 1.016 | 0.98 [0.94, 1.07] | 0.063 | PASS | 1.54; 0.27 / 1.68 |
| strong_v3_vp085 | 3 | 0 | 1.025 / 1.107 | 0.93 [0.93, 1.00] | 0.074 | PASS | 2.94; 0.20 / 3.59 |
| strong_v5_vp085 | 2 | 0 | 1.034 / 1.073 | 0.96 [0.92, 1.00] | 0.039 | PASS | 2.13; 0.29 / 4.29 |
| strong_v8_vp085 | 0 | 0 | — | — | — | NOT FLOWN | — |
| dry02_v3_vp220 | 8 | 1 | 0.266 / 0.160 | 1.25 [0.00, 1.89] | 0.155 | **FAIL** | 36.47; 0.23 / 2.64 |
| dry02_v5_vp220 | 8 | 0 | 0.243 / 0.187 | 1.19 [1.04, 1.37] | 0.066 | PASS | 10.50; 0.23 / 3.90 |
| dry02_v8_vp220 | 8 | 0 | 0.226 / 0.193 | 1.12 [1.03, 1.17] | 0.031 | PASS | 3.75; 0.25 / 3.39 |
| dry05_v3_vp220 | 8 | 1 | 0.474 / 0.401 | 0.96 [0.95, 1.20] | 0.053 | PASS | 14.95; 0.23 / 1.43 |
| dry05_v5_vp220 | 8 | 0 | 0.493 / 0.467 | 1.03 [0.97, 1.09] | 0.032 | PASS | 5.41; 0.19 / 2.79 |
| dry05_v8_vp220 | 8 | 0 | 0.489 / 0.482 | 1.02 [0.99, 1.04] | 0.015 | PASS | 2.68; 0.28 / 4.26 |
| dry10_v3_vp220 | 8 | 1 | 0.919 / 0.802 | 1.00 [0.94, 1.08] | 0.066 | PASS | 3.01; 0.22 / 1.65 |
| dry10_v5_vp220 | 8 | 0 | 0.924 / 0.934 | 0.99 [0.98, 1.03] | 0.028 | PASS | 2.43; 0.30 / 3.00 |
| dry10_v8_vp220 | 8 | 0 | 0.956 / 0.964 | 1.01 [1.00, 1.01] | 0.014 | PASS | 2.21; 0.35 / 2.98 |
| vk05_v3_vp220 | 8 | 1 | 0.472 / 0.406 | 0.97 [0.96, 1.18] | 0.054 | PASS | 9.03; 0.23 / 1.76 |
| vk05_v5_vp220 | 8 | 0 | 0.491 / 0.462 | 1.03 [0.96, 1.08] | 0.031 | PASS | 4.29; 0.19 / 2.93 |
| vk05_v8_vp220 | 8 | 0 | 0.482 / 0.478 | 1.01 [0.99, 1.03] | 0.013 | PASS | 3.05; 0.29 / 3.92 |
| light_v3_vp220 | 8 | 0 | 0.352 / 0.295 | 1.15 [0.97, 1.36] | 0.095 | PASS | —; 0.20 / 4.06 |
| light_v5_vp220 | 8 | 0 | 0.352 / 0.295 | 1.08 [0.98, 1.17] | 0.053 | PASS | 6.03; 0.30 / 5.03 |
| light_v8_vp220 | 8 | 0 | 0.331 / 0.295 | 1.03 [0.99, 1.10] | 0.030 | PASS | 4.63; 0.42 / 4.15 |
| moderate_v3_vp220 | 8 | 1 | 1.112 / 0.980 | 1.03 [0.99, 1.10] | 0.050 | PASS | 3.70; 0.89 / 2.00 |
| moderate_v5_vp220 | 8 | 0 | 1.041 / 0.982 | 1.00 [0.99, 1.05] | 0.048 | PASS | 3.14; 0.92 / 1.92 |
| moderate_v8_vp220 | 6 | 0 | 1.006 / 1.016 | 0.99 [0.95, 0.99] | 0.028 | PASS | 2.41; 0.89 / 2.80 |
| strong_v3_vp220 | 3 | 0 | 1.044 / 1.109 | 0.94 [0.94, 0.99] | 0.065 | PASS | 3.31; 0.08 / 3.34 |
| strong_v5_vp220 | 2 | 0 | 1.037 / 1.073 | 0.96 [0.93, 1.00] | 0.036 | PASS | —; 0.41 / 3.97 |
| strong_v8_vp220 | 0 | 0 | — | — | — | NOT FLOWN | — |
| dry02_v5_sh08+vp085 | 8 | 0 | 0.220 / 0.187 | 1.17 [1.12, 1.18] | 0.031 | PASS | 1.80; 1.56 / 1.54 |
| dry05_v5_sh08+vp085 | 8 | 0 | 0.530 / 0.467 | 1.10 [1.08, 1.10] | 0.046 | PASS | 1.43; 1.65 / 1.76 |
| dry10_v5_sh08+vp085 | 8 | 0 | 1.017 / 0.934 | 1.07 [1.04, 1.11] | 0.059 | PASS | 1.25; 1.52 / 2.06 |
| vk05_v5_sh08+vp085 | 8 | 0 | 0.526 / 0.462 | 1.08 [1.07, 1.09] | 0.040 | PASS | 1.24; 1.66 / 1.80 |
| light_v5_sh08+vp085 | 8 | 0 | 0.306 / 0.295 | 0.98 [0.96, 0.99] | 0.015 | PASS | 2.18; 1.05 / 1.57 |
| moderate_v5_sh08+vp085 | 8 | 0 | 0.763 / 0.981 | 0.80 [0.77, 0.87] | 0.218 | PASS | 1.41; 0.49 / 2.86 |
| strong_v5_sh08+vp085 | 2 | 0 | 0.779 / 1.073 | 0.72 [0.70, 0.74] | 0.294 | **FAIL** | 1.51; 0.41 / 4.67 |
| dry02_v5_dp15+vp085 | 8 | 0 | 0.188 / 0.187 | 0.98 [0.95, 1.03] | 0.011 | PASS | 1.91; 0.30 / 0.63 |
| dry05_v5_dp15+vp085 | 8 | 0 | 0.441 / 0.467 | 0.93 [0.92, 0.94] | 0.032 | PASS | 1.29; 0.31 / 0.90 |
| dry10_v5_dp15+vp085 | 8 | 0 | 0.862 / 0.934 | 0.92 [0.91, 0.93] | 0.071 | PASS | 1.12; 0.28 / 1.71 |
| vk05_v5_dp15+vp085 | 8 | 0 | 0.434 / 0.462 | 0.92 [0.92, 0.93] | 0.035 | PASS | 1.24; 0.31 / 1.35 |
| light_v5_dp15+vp085 | 8 | 0 | 0.286 / 0.295 | 0.96 [0.88, 0.97] | 0.019 | PASS | 1.85; 0.51 / 2.93 |
| moderate_v5_dp15+vp085 | 8 | 0 | 0.885 / 0.983 | 0.93 [0.90, 0.97] | 0.092 | PASS | 1.54; 0.56 / 1.88 |
| strong_v5_dp15+vp085 | 2 | 0 | 0.955 / 1.073 | 0.89 [0.88, 0.90] | 0.118 | PASS | 2.13; 0.28 / 2.23 |
| dry02_v5_dm15+vp085 | 8 | 0 | 0.212 / 0.187 | 1.10 [1.07, 1.16] | 0.019 | PASS | 2.78; 0.41 / 0.59 |
| dry05_v5_dm15+vp085 | 8 | 0 | 0.504 / 0.467 | 1.06 [1.06, 1.07] | 0.028 | PASS | 1.66; 0.44 / 0.49 |
| dry10_v5_dm15+vp085 | 8 | 0 | 0.993 / 0.934 | 1.06 [1.06, 1.08] | 0.059 | PASS | 1.29; 0.45 / 1.19 |
| vk05_v5_dm15+vp085 | 8 | 0 | 0.494 / 0.462 | 1.05 [1.05, 1.06] | 0.025 | PASS | 1.63; 0.44 / 0.77 |
| light_v5_dm15+vp085 | 8 | 0 | 0.328 / 0.295 | 1.07 [1.01, 1.09] | 0.027 | PASS | 2.14; 0.55 / 2.21 |
| moderate_v5_dm15+vp085 | 8 | 0 | 1.024 / 0.983 | 1.07 [1.04, 1.11] | 0.052 | PASS | 2.17; 0.51 / 2.27 |
| strong_v5_dm15+vp085 | 2 | 0 | 1.102 / 1.073 | 1.03 [1.02, 1.03] | 0.029 | PASS | 3.14; 0.71 / 0.65 |
