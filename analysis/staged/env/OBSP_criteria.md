# OBS-P criteria: the best position accuracy after the loss, against E0, kdall and khgm

Committed before any OBS-P result. The only run before this commit was a check of the median-radius helper `obsp_medr` on textbook cases:
- isotropic: exact;
- anisotropic: matches a Monte Carlo to 4e-4 relative.

No CRB of OBS-P was computed. The user asked for this step (2026-11-13: "làm 1 đi", option 1 after OBS-K). It is analysis only: no Monte Carlo flights, and no estimator is changed.

## Why

OBS-K found MODEL-BIAS: kdall's drag scale is 14–16 σ off the GNSS-phase CRB, and kdall's accuracy comes partly from that bias cancelling the wind error (ENV-H, descriptive). Two questions remain:
- **How accurate can a correct-model, honest filter be after the loss?** This is the target for a new estimator, and the (A) side of the paper.
- **Is kdall's straight-branch accuracy within that limit, or beyond it** (which would only be possible through a lucky bias)?

## Method

The posterior CRB of the WP1 truth model (`bnd_*`), with the OBS-K settings (`obsk_params`):
- ENV platform and pre-loss path;
- S0 only (heading held, no excitation);
- after t_loss: straight North at 5 m/s, heading held, 300 s;
- accelerometer and magnetometer only (`obsp_params`, `obsp_run`).

The outage filter keeps its GNSS-phase information on the wind rate and the magnetometer error (`keep_wd`, `mag_cal`), because the ENV truth has a constant mean wind and no magnetometer disturbance.

| cell | mean wind | σ_u | ENV-G cell compared |
|---|---|---|---|
| calm | 0 | 0 | calm |
| steady5 | 5 m/s | 0 | steady5 |
| dry05 | 2 m/s | 0.5 | dry05 (and vk05, reported only) |
| dry10 | 2 m/s | 1.0 | dry10 |

Grid:
- 8 wind directions (1 for calm);
- t_loss 120, 360, 600 s;
- mean-wind rate std 1e-4 (primary) and 0.01 m/s².

**The bound per cell.** ENV draws the direction and t_loss per seed. So the bound is the median of |e| over the equal-weight mixture of the CRB Gaussians of all directions and t_loss values, at each second after the loss (`obsp_medr`, exact per component). Readings:
- e300_b = the bound at 300 s;
- T50_b = the first second at which it reaches 50 m (300 if it never does, as ENV-G).

**Compared with** the committed ENV-G per-cell medians (`ENVG_summary_output.txt`) for E0, kdall and khgm:
- ρ = e300 / e300_b;
- τ = T50 / T50_b.

(Two E0 cells of ENV-G do not reproduce exactly on the rebuilt machine, ENV-H2. That does not affect kdall or khgm.)

## Checks

| check | condition |
|---|---|
| V1 | `tests/test_bnd.m` passes (done for OBS-K; no `bnd_*` change since) |
| V2 | largest trim residual ≤ 1e-6 m/s² |
| V4 | bound at 300 s (dry05, direction 0, t_loss 360, fresh Jacobians) changes by ≤ 5 % when the step is halved |
| V4b | `obsp_run` (re-used Jacobians, A(wg, wg) patched) equals the fresh linearisation within 1e-6 relative |

If V2, V4 or V4b fails, the result is **INCONCLUSIVE**.

## Decision (fixed now)

Decision cells: dry05 and dry10 (primary wind-rate std). Both must meet a condition for it to hold.

**Q1. Where is kdall relative to the bound?** ρ_kdall = e300_kdall / e300_b.

| condition | verdict | meaning |
|---|---|---|
| ρ_kdall < 1 in both | BEYOND | kdall's median error at 300 s is below what a correct-model unbiased filter reaches. Its straight-branch accuracy comes from its bias helping on this path, not from information. |
| ρ_kdall ≥ 2 in both | FAR | kdall is far from the bound |
| otherwise | NEAR | |

**Q2. Headroom for an honest filter.** H = ρ_khgm = e300_khgm / e300_b. khgm is the honest filter: coverage 0.75–0.88 in these cells.

| condition | verdict | meaning |
|---|---|---|
| H ≥ 2 in both | LARGE | a correct-model filter could be at least 2 × more accurate than khgm; building one (option 2, the gust model) is worth it |
| H < 1.25 in both | SMALL | khgm is already near the limit; little to gain honestly |
| otherwise | MODERATE | |

Also reported:
- E0's ratios, τ for all three filters, vk05 against the dry05 bound;
- calm and steady5;
- the per-t_loss bound;
- the wind-rate std 0.01.

No next stage is started. The result goes to the user.

## Limits (stated now)

- The bound assumes the truth model with OU turbulence. That matches Dryden's longitudinal component; Dryden's lateral component and von Kármán differ.
- It is a bound on unbiased estimators. A biased filter can be below it on one path; that is what BEYOND means.
- The ENV-G medians are over 8 seeds per cell (pilot size), so the ratios carry that sampling error. No CI is claimed for them.

## Commands

```
octave: addpath('checks'); add_project_paths; addpath('analysis');
        obsp_run(sprintf('results/obsp/obsp_%d.mat', k), k, 4)   % k = 1..4
        D = obsp_dtcheck(); save results/obsp/obsp_dt.mat D
        obsp_summary({'results/obsp/obsp_1.mat', ..., 'results/obsp/obsp_4.mat'}, D)
```
