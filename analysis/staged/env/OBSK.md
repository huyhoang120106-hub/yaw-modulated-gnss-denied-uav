# OBS-K result: MODEL-BIAS. kdall's drag-scale error is not an information limit, and no excitation separates k_d

Criteria: `OBSK_criteria.md` (35be88f). Raw output: `OBSK_summary_output.txt`.
Run: 432 CRB cases (3 cases × 3 σ_u × 3 t_loss × 2 wind-rate std × 8 wind directions), Octave 8.4.

## Checks

| check | value | result |
|---|---|---|
| V1 `tests/test_bnd.m` | 12 sections, no error (before the criteria commit) | PASS |
| V2 trim residual | 1.4e-14 m/s² (≤ 1e-6) | PASS |
| V3 feasibility | bank ≤ 12.8° (S0, S1), 21.3° (S2); acceleration ≤ 0.8 m/s² | PASS (all cases) |
| V4 dt halved | s_k +0.4 % (S0, S1) (≤ 5 %) | PASS |
| V4b re-used vs fresh Jacobians | 0 and 1.6e-16 (≤ 1e-6) | PASS |

## Decision (primary: t_loss 360 s, constant mean wind, median over 8 directions)

| σ_u | kdall's error e_kd | s_k(S0) | z = e_kd / s_k | yaw gain G (S1) | speed gain G (S2) |
|---|---|---|---|---|---|
| 0.5 | 0.79 | 0.056 | **14.0** | 1.00 | 1.11 |
| 1.0 | 1.63 | 0.105 | **15.5** | 1.00 | 1.11 |

- **Q1: MODEL-BIAS.** z ≥ 5 for both. With a correct model, the GNSS phase pins the drag scale to 5.6 % (σ_u 0.5) and 10.5 % (σ_u 1.0). kdall is 14–16 σ away. Its error is not missing information.
- **Q2: yaw sweep NONE (G = 1.00); speed modulation NONE (G = 1.11).**

## Other readings (reported)

- Without turbulence (σ_u = 0), s_k = 0.9 %, and kdall is right (ENV-G: steady5 1.00, calm 1.05). The turbulence widens the bound to 5–10 %, but kdall's error grows far faster: 79 % and 163 %.
- The result holds at t_loss 120 and 600 s and with a drifting mean wind (0.01 m/s²): s_k is 0.056–0.060 (σ_u 0.5) and 0.10–0.11 (σ_u 1.0), with gains of 1.00 (yaw) and 1.10–1.14 (speed) everywhere.
- What the yaw sweep does help is **b_a**: its std falls 1.4–2.2 × at the primary setting (up to 4.4 × with a drifting wind). It also helps the mean wind slightly (1.0–1.3 ×). It does not help k_d. This is the known ERR mechanism (rotation modulation of a body-fixed bias). It is not the kdall problem.
- Correlation of the drag scale with the along-course mean wind, r_kw: 0.50–0.56 (turbulent, primary), 0.78 (σ_u 0). The coupling is moderate, not the near-1 of an unobservable pair.
- Structural Gramian of the last 48 s alone: k_d separability 0 for S0 and S1 and about 5e-5 for S2. Within a short constant-speed window, k_d is fully confounded whatever the heading does. The bound above comes from the whole GNSS phase: the figure-eight, the speed-up, and the airspeed variation the gusts themselves cause, which need a correct gust model to be used.

## What it means

- The "drag scale and wind are inseparable" hypothesis (ENV-H descriptive) is **rejected as the cause** of kdall's error. The data separate them well enough. kdall lands far outside because its model is wrong in turbulence.
- This agrees with ENV-F: scaling kdall's gust intensity × 4 removed most of the inflation in Dryden (σ_u 0.5: 1.08 → 0.07; σ_u 1.0: 1.79 → −0.10). The filter's gust model is too weak, so the drag scale absorbs the gust forces.
- Yaw excitation is not the fix for this root, consistent with C-neg-1 (`analysis/staged/err/SYNTHESIS.md`).
- The root is the **turbulence model inside the filter**: kdall's accuracy comes from a biased drag scale that happens to cancel the wind error (ENV-H, κ 0.17). A filter with the right gust model (khgm, ENV-G) is honest but less accurate on the straight branch.

Limits (as stated in the criteria): OU turbulence in the bound, synthetic winds only, and the bound is for a correct-model unbiased estimator.

No next stage is started. Per the criteria, the next step (finding which model term biases the drag scale) goes to the user.
