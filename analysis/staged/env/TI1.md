# TI-1 result: NOT FEASIBLE (as fixed). T1 and T2 fail in one cell (moderate); D fails

Criteria: `TI1_criteria.md` (b648634). Raw output: `TI1_summary_output.txt`.
Run: 56 flights (E0 flying, 7 winds, seeds 92101–92108). No file missing, no divergence before the loss.

## Readings (median over 8 seeds)

| cell | I_hat / I_true | r1 [IQR] | s_hat / s_true [m/s] | r2 [IQR] | lateral / longitudinal |
|---|---|---|---|---|---|
| calm | 0.069 / 0.071 | 0.99 [0.99, 0.99] | 0.18 / 0.18 | 1.01 | 0.41 |
| steady5 | 0.052 / 0.061 | 0.79 | 0.18 / 0.23 | 0.80 | 0.64 |
| dry05 | 0.157 / 0.166 | **0.93** [0.90, 0.96] | 0.50 / 0.52 | **0.97** | 0.44 |
| dry10 | 0.276 / 0.302 | **0.91** [0.88, 0.95] | 0.88 / 0.95 | **0.96** | 0.46 |
| vk05 | 0.158 / 0.168 | **0.93** [0.89, 0.96] | 0.51 / 0.52 | **0.97** | 0.42 |
| light (MoTUS) | 0.199 / 0.199 | **0.97** [0.89, 0.99] | 0.52 / 0.52 | **0.98** | 0.47 |
| moderate (WFIP2) | 0.304 / 0.460 | **0.62** [0.61, 0.65] | 0.54 / 0.87 | **0.63** | **1.06** |

## Checks (as fixed)

| check | value | result |
|---|---|---|
| T1 r1 in [0.77, 1.30], every turbulent cell | 0.93, 0.91, 0.93, 0.97, **0.62** | FAIL (moderate) |
| T2 r2 in [0.77, 1.30], every turbulent cell | 0.97, 0.96, 0.97, 0.98, **0.63** | FAIL (moderate) |
| D calm I_hat ≤ 0.25 × dry05 I_hat | 0.069 against 0.039 | FAIL |

**DECISION: NOT FEASIBLE.** By the rules, only cause hypotheses follow. Nothing is changed or re-run.

## Cause hypotheses (not tested)

- **D: the statistic measures airspeed fluctuation, and in calm air the vehicle itself makes it.**
  - In calm air the truth airspeed fluctuates by 0.18 m/s (I_true 0.071), and I_hat matches it (r1 0.99). The fluctuation comes from the vehicle's own ground-speed changes under closed-loop control.
  - The D check assumed that calm means a fluctuation near 0. The measurement is right; the check confused "airspeed fluctuation" with "turbulence".
  - The ground-speed fluctuation is known from GNSS, so the gust part could be separated as air-velocity fluctuation minus ground-velocity fluctuation.
- **T1 / T2 moderate: crosswind geometry.**
  - The statistic assumes the air velocity is along body x. With quadratic drag f = −k D₂ |v| v, a large lateral air velocity changes the relation: f_x' / f̄_x ≈ (1 + cos²θ) u'/u instead of 2u'/u, where θ is the angle of the air velocity to body x.
  - The ratio 0.62 corresponds to cos²θ ≈ 0.24.
  - Only moderate has a lateral fluctuation as large as the longitudinal one (1.06, against 0.41–0.64 elsewhere), consistent with stronger WFIP2 winds from random directions.
  - The two-axis quadratic model would remove the geometric factor.
- Not excluded: the σ²/U² term of the quadratic drag at larger σ_u / U, and WFIP2-specific spectra.

## What it means (not a decision)

- In the five cells without these two effects (dry05, dry10, vk05, light, calm), the k-free statistic measures the airspeed fluctuation to 0.91–0.99, and σ_u to 0.96–1.01, with tight IQRs.
- The two failures point to how the statistic was specified: one axis, ground-speed fluctuation not removed. They do not point to the idea that k cancels.
- A corrected statistic (two-axis, GNSS ground-speed fluctuation removed) would be a new stage. Its criteria would be committed first, and it would run on new dev seeds (92109–92116), because this one was designed after seeing TI-1. The decision goes to the user.
