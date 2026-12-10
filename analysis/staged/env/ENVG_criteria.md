# ENV-G criteria (pilot): drag scale held at the airframe value, gust intensity chosen from the GNSS phase

Committed before any ENV-G flight. A smoke flight (one seed, short branch, set name `envgsmoke`) is run after this commit only to check that the code runs; it is not part of the readings. A **pilot** in Octave (cloud), dev seeds, no gate. It decides whether the candidate goes to a closed-loop pilot.

## Why (after ENV-F)

ENV-F (`ENVF.md`) found that kdall's learnt drag scale follows the gust-model intensity, not the drag:
- with the gust intensity ×4 the scale returns to the true value in Dryden turbulence;
- the same ×4 overshoots in measured wind (0.26 × the true scale);
- ENV1c: with the scale free, the GNSS-phase likelihood picks small gust models with large scales.

Hypothesis (ENV-F, untested): the drag scale and the gust intensity are not separately identifiable from the GNSS phase of a slow multirotor. If the scale is **held at its airframe value** (a Schmidt consider state, ±15 % prior, as in E0), it can no longer absorb the turbulence. The GNSS-phase likelihood may then identify the gust intensity.

## The candidate (the user's estimator, first version)

**khgm:**
- Five components, all E0 (drag scale held), with the gust-state intensity × 0.25, 0.5, 1, 2, 4 (`khg025` … `khg4`).
- Each is flown from the start; its innovation log-likelihood is summed over the GNSS phase.
- Weights: softmax of the summed log-likelihoods, frozen at loss detection. Output: the moment-matched mixture.
- The machinery is ENV1c's `kdgm`, with one change: the drag scale is held, not estimated.

Also reported: **khg4** (held scale, gust ×4 fixed) and kdall.

This design comes from the ENV-F dev results; that is disclosed. It is confirmed only on held-out seeds.

## Revision 1 (before any ENV-G result; the user, 2026-11-12: "no estimator may be favoured")

The first version (e582d53) evaluated in replay and had two routes to GO: one against kdall with a 15 % allowance at 300 s, and one against E0 alone. That gave the candidate an easier bar than kdall. Replaced as follows, before any ENV-G flight other than one replay smoke (set `envgsmoke`, not read as a result):
- every estimator flies its own flight (closed loop), under the same seeds, winds, path and metrics;
- one decision rule, against kdall, with no allowance;
- kdall's take-off failures do not count in the candidate's favour: (cell, seed) pairs where any flight diverged before the loss are left out of the decision and reported separately.

## Design

- **Closed loop**, heading held, 5 m/s, 300 s branch, seeds 92101–92108 (N = 8 per cell).
- Cells:
  - calm and steady 5 m/s;
  - Dryden σ 0.5 and 1.0 m/s and von Kármán σ 0.5 m/s, all with a 2 m/s mean;
  - measured light (MoTUS) and moderate (WFIP2).
- Three flights per (cell, seed), the same seed for all three:

| flying | passive on the same flight |
|---|---|
| E0 | kdall |
| kdall | E0 |
| khgm (the controller uses the mixture mean; the main filter E0 is passive) | its components khg025 … khg4 |

- 168 flights.

## Readings (the flying estimator's own error; paired by cell and seed; HL ratio with 95 % CI)

- T25, T50, T100 and the deviation at 300 s: khgm / kdall. T50 and deviation at 300 s: khgm / E0 and kdall / E0.
- The same khgm / kdall ratios on all pairs, including those with a take-off divergence.
- Diverged flights per flying estimator, before and after the loss.
- Coverage of each flying estimator: the share of flights with e ≤ 2.448 σ_r over the whole logged branch, σ_r = sqrt of the largest eigenvalue of its 2-D position covariance.
- True ground speed up to T50 over the commanded speed; signed along-track error at 120 s.
- The gust factor khgm selects; kdall's drag scale at the loss / true.

## Decision (fixed now)

Pooled over the cells, on the pairs with no divergence before the loss:

| | condition |
|---|---|
| T50 | HL khgm / kdall ≥ 1.00 |
| deviation at 300 s | HL khgm / kdall ≤ 1.00 |
| coverage | khgm ≥ 0.80 (a requirement on the candidate only, for the safe-distance predictor; it makes its bar higher, not lower) |

All three hold: **GO to a full stage** (MATLAB, N = 50, criteria committed first). Otherwise: negative pilot, cause hypotheses only. Nothing is changed after the results.

Code: `env_member` cases `khg025` … `khg4` and `khgm`; main `'khgm'` (`C.main_mix`, `env_mix_mean`) in `wpn_simulate.m`; `envg_cells`, `envg_jobs`, `envg_summary`.
