# Stage ENV1c result: learnt gust model (kdgm) and safe-distance predictor (MATLAB R2022b, dev N = 50) — **A FAIL, B FAIL**

Criteria: `ENV1c_criteria.md` (c8763f2; MATLAB fix 1a931a4), committed before any ENV1c flight except one disclosed smoke.
- Run on the user's machine with MATLAB R2022b.
- 1200 (cell, seed) flights: 1033 flown, 167 infeasible (as ENV1 / ENV1b), none missing.
- Summary: `env1c_summary` → `results/env_matlab/env1c_summary.mat` and `env1c_tables.md` (copied from the user, not in git).

The pipeline is complete. Both pre-registered verdicts are **FAIL**. Per the rules, this report gives cause hypotheses only: nothing is changed or re-run.

## A. kdgm against the published kdall

| check | threshold | value | |
|---|---|---|---|
| A1: cells where kdgm is significantly worse (D25 or D50, ≥ 10 differing seeds) | 0 | **3**: calm, steady5, vk05 | FAIL |
| A2: median over cells of HL D50 kdgm / kdall | ≥ 1.05 | 1.180 | pass |
| A3: median over cells of HL e_end kdgm / kdall | ≤ 1.10 | **1.469** | FAIL |

**Where kdgm wins and where it loses (HL D50 kdgm / kdall):**
- Light measured wind: 1.28–1.33. Model-error cells: 1.15–1.64 (sh08 1.64 [1.24, 2.08]). Moderate: 1.10–1.19.
- Strong: 0.82–1.09.
- Calm 0.54, steady 0.69, Dryden 0.2 m/s 0.57, von Kármán 0.61. Dryden 1.0 m/s 1.04.
- At long range (e_end) kdgm is worse almost everywhere: 1.16–1.84 in measured wind, 2.58 in calm. The exception is sh08, at 0.63.
- Median e_end [m], kdall / kdgm: light 5 m/s 317 / 396; moderate 5 m/s 308 / 514; strong 5 m/s 627 / 793.

**The selected gust model does not follow the true turbulence:**

| cell (true intensity) | most often selected | expected |
|---|---|---|
| Dryden σ 0.2 m/s | ×1 (84 %) | ×0.25 |
| calm (no turbulence) | ×2 (74 %) | ×0.25 |
| Dryden σ 1.0 m/s | ×1 (68 %), ×0.5 (32 %) | ×0.5–×1, as expected |
| light / moderate measured | ×0.25 / ×0.5 (≈ 80–100 %) | — |

In measured wind the small gust models win, and with them the drag scale rises further: kdgm 3.0–4.9 against kdall's 2.0–2.9.

**Cause hypotheses:**
1. **The likelihood does not identify the turbulence intensity.**
   - The gust-state intensity and the drag scale trade against each other in the accelerometer innovation.
   - A small gust model with a large drag scale explains the GNSS phase as well as, or better than, the nominal one.
   - So the weights select a *combination* (small gust, high drag scale), not the physical turbulence.
2. **The short-/long-range trade-off is the same as kd's.**
   - The higher drag scale acts as a stronger damping gain. It helps D25 / D50 and hurts e_end.
   - This is the mechanism already seen for kd (ENV1, ENV1b) and for cons15. kdgm moves along the same trade-off instead of escaping it.
3. **In calm and synthetic air the opposite happens.** The ×2 / ×1 selection loses kdall's low-turbulence advantage. That advantage was large: kdall reached the 6 km censor in calm air.

## B. The safe-distance predictor

| check (kdgm, per selected gust model, evaluation half) | threshold | value | |
|---|---|---|---|
| B1: coverage | ≥ 0.92 | **0.907** | FAIL |
| B2: coverage in every wind class | ≥ 0.85 | **0.843** (moderate) | FAIL |
| B3: median D̂50 / D50 | ≥ 0.5 | **0.26** | FAIL |

Other estimators (reported, not verdicts):

| estimator | raw coverage (k 2.45) | pooled k | coverage | class min | D̂50 / D50 |
|---|---|---|---|---|---|
| E0 | 0.39 | 6.20 | 0.942 | 0.844 (strong) | 0.39 |
| kd | 0.45 | 6.43 | 0.952 | 0.902 | 0.30 |
| **kdall** | **0.87** | **3.16** | 0.946 | 0.875 | 0.28 |
| kdgm | 0.53 | 5.01 | 0.923 | 0.844 | 0.24 |

- **Coverage works.** The split-conformal factor gives about 0.94–0.95 coverage on the evaluation seeds for E0, kd and kdall. The predictor on kdall would have met B1 and B2.
- **The raw covariance:**
  - kdall's is the most nearly consistent: 87 % of flights have e(t) ≤ 2.45 σ_r(t) over the whole branch, and its median score is 1.68.
  - E0 and kd are strongly over-confident: 39–45 %.
  - kdgm is over-confident too: 53 %. The small gust models shrink its covariance.
- **Efficiency is low for every estimator:** the predicted safe distance is 0.24–0.42 of the true one.

**Cause hypotheses (B):**
1. **The threshold B3 was not achievable as set.** Even a perfectly consistent filter has a single-flight error spread.
   - For a 2-D Gaussian error, the 95 % radius is 2.45 σ, but the median is 1.18 σ: a ratio of 2.1.
   - Requiring the bound over the whole branch adds to that.
   - With error growing roughly linearly in distance, the efficiency of an ideal predictor is then about 1 / 2.1 ≈ 0.5 or less.
   - The criterion should have compared the predictor with that ideal ("oracle-consistent") value. This is a design error in the criterion, recorded and not corrected after the fact.
2. **The score is simultaneous over all ε and the whole 600 s branch.** That is stronger than needed for one ε. A per-ε calibration would be less conservative (untested).
3. **For kdgm, coverage falls short where the small gust models were selected** (light, moderate). Their covariance is too small, and the per-model bins (n ≥ 20) do not fully correct it.

## What this means (dev)

1. **A (a learnt gust model by multiple-model likelihood) does not beat kdall robustly.** It trades long range, calm air and synthetic turbulence for short-range gains in measured wind. kdall remains the best estimator found.
2. **The mechanism is now consistent across ENV1, ENV1b and ENV1c.** Every variant that raises the effective drag scale above kdall's (kd, cons15, kdg025 / kdg05, kdgm) gains at ε ≤ 50 m and loses at long range. The drag scale acts as a damping gain, not a physical parameter. This is a reportable finding.
3. **B: the conformal coverage works.** Its cost is a predicted distance of about a quarter to two fifths of the true one. Whether that can be improved is open; it needs a new criterion with an achievable reference.

**Stop here.** The next direction is the user's decision.
