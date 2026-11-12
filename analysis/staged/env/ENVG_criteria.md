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

## Design

- Replay (truth controller), heading held, 5 m/s, 300 s branch, seeds 92101–92108 (N = 8 per cell).
- Cells:
  - calm and steady 5 m/s;
  - Dryden σ 0.5 and 1.0 m/s and von Kármán σ 0.5 m/s, all with a 2 m/s mean;
  - measured light (MoTUS) and moderate (WFIP2).
- 56 flights.

**Replay favours kdall.** In closed loop kdall reaches T50 at 0.47× its replay value, while E0's is unbiased (ENV1d V1). A held-scale filter is E0-like. The pilot therefore has two routes to GO, one against kdall and one against E0. The decisive comparison against kdall is the closed-loop pilot that follows.

## Readings (reported per cell and pooled; paired HL ratio with 95 % CI)

- D50 and the deviation at 300 s: khgm / kdall, khgm / E0, khg4 / kdall, kdall / E0.
- Coverage: the share of flights with e ≤ 2.448 σ_r over the whole logged branch, where σ_r = sqrt of the largest eigenvalue of the 2-D position covariance (ENV1c B). Per member.
- The gust factor khgm selects (largest weight), per cell.
- Signed along-track error at 60 and 120 s (estimate − truth; the course is North): the speed-bias sign.
- kdall's drag scale at the loss / true.

## Decision (fixed now)

**GO to a closed-loop pilot** if the coverage of khgm is ≥ 0.80, **and** at least one of these holds, pooled over the cells:

| route | condition |
|---|---|
| (a) against kdall | HL D50 khgm / kdall ≥ 1.00 **and** HL deviation at 300 s khgm / kdall ≤ 1.15 |
| (b) against E0 | HL D50 khgm / E0 ≥ 1.30 **and** HL deviation at 300 s khgm / E0 ≤ 0.80 |

Otherwise: negative pilot, cause hypotheses only. Nothing is changed after the results.

Code: `env_member` cases `khg025` … `khg4` and `khgm` (`wpn_simulate.m`); `envg_cells`, `envg_jobs`, `envg_summary`.
