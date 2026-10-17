# WP1b: position PCRB, and WP1b-sourced

Posterior CRB only: no Monte Carlo, no estimator change, Gate 2 unchanged. WP1 is
not reclassified.

The criterion is `analysis/decision_criterion_wp1b.md`, committed before any result
(b419b3d) and unchanged since. WP1b-sourced uses the same criterion with sourced
parameters (`analysis/wp1bs_params.m`), also committed before computing (1cdfabe).

Numbers come from GNU Octave 8.4. The MATLAB re-run is still to do.

The full tables are produced by:
- `wp1b_tables` → `results/wp1b_tables.md`;
- `wp1bs_tables` → `results/wp1bs_tables.md`.

**Criterion.**
- **Metric:** horizontal position PCRB sqrt(P_NN + P_EE) at t_loss + 60 s.
- **Classes:** STRONG ≤ 15 m, USEFUL ≤ 30 m, WEAK otherwise.
- **Feasibility:** an infeasible trajectory cannot be STRONG.
- **External aids:** the uplink and UWB are labelled external information.
- **Reported alongside:** the PCRB at +120 s and the tilt CRB.

**T_safe.** PLAN.md defines it as "the time when the bound exceeds the corridor
width". Here the bound is the position PCRB alone, with no FTE, because a CRB study
has no controller. It is given two ways:
- the RMS bound;
- the 95 % bound, 2.45 × the larger principal std.

The corridor half-widths are 5, 15, 30 and 50 m.

<!-- WP1B-SOURCED-RESULTS -->
