# ENV1c criteria: A, our estimator with a learnt gust model (kdgm), and B, a safe-distance predictor built on it (dev)

Committed before any ENV1c flight except the one smoke flight described at the end. Runs on MATLAB R2022b (the official platform) with `env_matlab_run('env1c')`, then `env_matlab_run('summary1c')`.

## Why (after ENV1b)

ENV1b (`ENV1b.md`) showed two things:
- The published VDM-style estimator (A4, kdall) beats our release-at-loss variant (kd) in every metric.
- kdall's drag scale settles at 2–3.4× nominal in wind but near 1.1 in calm air. So the scale is not a physical drag; it absorbs the unmodelled turbulence.

**Root cause found in the code.** The gust model of every estimator so far is fixed:
- the gust-state intensity is the nominal 1.5 m/s (`wpn_params` test_sigma), with the ±20 % estimator error;
- the time constant is L_u / 7 m/s;
- it is the same in calm air, light MoTUS wind and strong WFIP2 wind.

The drag scale is the only free parameter left to absorb that mismatch.

**User decision (2026-11-10): directions A + B.** "Ours" must be a new estimator, not kdall. kdall stays the published comparator.

## A. kdgm: the gust model learnt while GNSS is available

- **Components.** Five copies of kdall (the drag scale estimated over the whole flight), identical except the gust-state intensity: × **0.25, 0.5, 1, 2, 4** of the nominal, i.e. 0.375–6 m/s. The ×1 component **is kdall**.
  - In each copy the gust-state process noise is recomputed from the scaled intensity (`gauss_markov_coeffs`, same time constant).
  - The F1 coloured accelerometer-model error scales with it too, but F1 is off in E0-std (stage 1c, `ea_sigma` = 0), so this changes nothing.
  - All components start from E0's initial state and covariance.
- **Weights.** Multiple-model adaptive estimation (Magill 1965; Maybeck). Each component sums the Gaussian log-likelihood of its innovations from take-off to loss detection:
  - accelerometer / heading update: −½(r'S⁻¹r + ln det S);
  - plus the GNSS update.

  The weights are the softmax of the sums, **frozen at detection**. After the loss the innovations no longer observe the wind, so they cannot be trusted to rank the models.
- **Output.** The moment-matched mixture of the components: mean Σwᵢxᵢ, covariance Σwᵢ(Pᵢ + dᵢdᵢ').
- **Code.**
  - `wpn_simulate`: `env_member` cases `kdg*` and `kdgm`; `env_mix`; the components are flown to the end of the branch.
  - `estimator/env_ekf_step_nis.m`: the `ll` output. `tests/test_env_nis.m` checks that x and P equal E0's step exactly, with and without GNSS.
- **What is new (to be checked against the literature before claiming):** learning the turbulence intensity in flight, while GNSS is available, for a drag-aided EKF, and carrying it into the outage. The VDM works estimate drag and wind but keep a fixed wind process model.

## B. The safe-distance predictor (on kdgm, ours)

After the loss, the drone reports from its own covariance how far it can still fly with deviation ≤ ε.

- **σ_r(t):** the square root of the largest eigenvalue of the estimated 2-D position covariance (logged at 1 Hz).
- **Predicted safe distance:** D̂_ε(k) is the distance flown when k·σ_r(t) first reaches ε.
- **Per-flight score:** s = max over the branch of e(t) / σ_r(t). If s ≤ k, then e(t) ≤ k·σ_r(t) for the whole branch, so the true deviation stays below ε for at least D̂_ε(k), **for every ε at once**.
- **Factor k:**
  - **raw:** k_χ = 2.448, the 2-D 95 % radius, if the covariance were consistent;
  - **split conformal, pooled:** fitted on the calibration half of the dev seeds (92101–92125); k is the ⌈(n+1)(1−α)⌉-th smallest score, α = 0.05;
  - **split conformal, per gust model:** one k per component that kdgm selected at detection (the drone's own information). A bin with fewer than 20 calibration flights uses the pooled k.
- **Evaluation half:** seeds 92126–92150.
  - Coverage: the share of flights with s ≤ k, pooled and per wind class (light, moderate, strong, model error, synthetic).
  - Efficiency: median over flights of D̂_ε / D_ε, for ε = 25, 50, 100 m. D_ε > 0 and not censored.
- **Not an estimator change.** Truth is used only to fit k offline, in simulation with measured wind. At runtime the drone uses only k and its own covariance.
- B is also evaluated on E0, kd, kdall and each component (pooled), for comparison.

## Cells (24; heading held; dev seeds 92101–92150, N = 50; e_stop 1000 m; 600 s)

- The 21 ENV1b cells: measured wind × 2 / 5 / 8 / 10 m/s, the 7 model-error cells, and calm and steady 5 m/s at 10 m/s.
- **New:** synthetic turbulence of known intensity at 5 m/s (mean 2 m/s): Dryden σ 0.2 and 1.0 m/s, von Kármán σ 0.5 m/s. These check whether the selected gust model follows the true intensity.

The bank is E0, kd, kdall, kdg025, kdg05, kdg2, kdg4 and kdgm: 7 filters flown, as in ENV1b. Infeasible flights (airspeed > 14.7 m/s) are counted and skipped.

## Verdicts (pre-registered; `env1c_summary` prints both)

**A: kdgm beats the published kdall (dev)** if all three hold:
- **A1:** in no cell is kdgm significantly worse than kdall at D25 or D50. "Significantly worse" means CI upper bound < 1 *and* ≥ 10 seeds with a non-zero difference. The second condition prevents ENV1b's degenerate-CI artefact: Wilcoxon drops zero differences.
- **A2:** primary score, the median over cells of HL D50 kdgm / kdall, ≥ **1.05**.
- **A3:** long-range score, the median over cells of HL e_end kdgm / kdall, ≤ **1.10**.

**B: the predictor on kdgm is usable (dev feasibility)** if all three hold, on the evaluation half with the per-gust-model factor:
- **B1:** pooled coverage ≥ **0.92**. The target is 0.95; this allows the sampling error of about 500 flights.
- **B2:** coverage ≥ **0.85** in every wind class.
- **B3:** median D̂_50 / D_50 ≥ **0.5**, i.e. the predictor is not uselessly conservative.

Reported, not part of a verdict:
- kdgm against E0 and kd; every component against E0;
- the selected gust model per cell (does it follow the true turbulence?);
- the drag scales of kdgm and kdall (does the scale move toward 1 once the gust model fits?);
- the raw and pooled coverage of every estimator.

## What follows

| outcome | next step |
|---|---|
| A and B PASS | kdgm (+ predictor) frozen for ENV2 (calibration / held-out seeds 94001–94200, N = 200). k is refitted there on its calibration split and confirmed on its held-out split. |
| A FAIL, B PASS | Reported as such. The user decides whether "ours" is the predictor on top of the best estimator. kdall would then remain the best estimator, credited to the literature. |
| B FAIL | Reported with cause hypotheses only. |

Nothing is tuned after the results.

## Smoke (Octave, before this file; seed 92101, light, 5 m/s, 120 s; dev seed)

- **Code check:** E0, kd and kdall equal ENV1b's smoke (162.5, 108.6, 34.5 m at 120 s).
- **kdgm** selected ×0.5 (log-likelihood lead of 284 over ×1); its error was 30.7 m against kdall's 34.5 m.
- **σ_r at 120 s:** kdgm 46 m, kdall 85 m, E0 85 m (whose error was 162 m).
- **Drag scale:** ×0.5 gave 3.27 against kdall's 2.33, i.e. not toward 1 in this flight.

One flight; disclosed, not a result.
