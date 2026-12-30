# Stage B1-diag report: no hypothesis meets the bar; the drag law matters at W 50

Criteria: `analysis/staged/B1_diag_criteria.md` (a20891c); code, T13 and `check_b1diag`
committed before the runs (a01f5c2; the default path reproduces a B1 file exactly). Dev seeds
92101–92125, S0, v = 5 m/s, in the loop, E0's drag model. 150 runs, 0 failures. L0 = the B1
linear filter on the same seeds; E0 = the B1 E0 runs.

## Results (X vs L0: paired Wilcoxon on log(L_X / L_L0), "helps" = HL ≥ 1.10 and p < 0.05 at both W)

| id | cell | W | X | L0 | E0 | X/L0 HL [95 % CI] | p | X/L0 low / high airspeed | X/E0 median (p) |
|---|---|---|---|---|---|---|---|---|---|
| V1 nl | B1a light | 20 | 73 | 82 | 61 | 0.97 [0.81, 1.18] | 0.81 | 1.08 / 0.76 | 1.20 (0.032) |
| V1 nl | B1a light | 50 | 150 | 167 | 107 | 0.93 [0.76, 1.18] | 0.43 | 0.98 / 0.84 | 1.34 (0.001) |
| V1 nl | B1a moderate | 20 | 72 | 77 | 63 | 0.94 [0.69, 1.08] | 0.39 | 1.05 / 0.71 | 1.21 (0.065) |
| V1 nl | B1a moderate | 50 | 154 | 163 | 107 | 1.03 [0.83, 1.29] | 0.81 | 1.31 / 0.80 | 1.29 (0.001) |
| V1 nl | B1b light | 20 | 81 | 83 | 74 | 1.01 [0.89, 1.12] | 0.73 | 1.01 / 1.01 | 1.17 (0.011) |
| V1 nl | B1b light | 50 | 124 | 128 | 120 | 1.03 [0.93, 1.14] | 0.47 | 1.02 / 1.03 | 1.22 (0.067) |
| V1 nl | B1e moderate | 20 | 73 | 77 | 65 | 0.96 [0.73, 1.13] | 0.46 | 1.00 / 0.74 | 1.09 (0.20) |
| V1 nl | B1e moderate | 50 | 154 | 158 | 105 | 1.17 [0.90, 1.48] | 0.39 | 1.39 / 0.89 | 1.25 (4e-4) |
| V2 loss | B1a light | 20 | 86 | 82 | 61 | 1.02 [1.00, 1.11] | 0.048 | 1.01 / 1.00 | 1.46 (3e-4) |
| V2 loss | B1a light | 50 | 172 | 167 | 107 | 1.01 [0.96, 1.06] | 0.62 | 1.02 / 0.99 | 1.69 (8e-4) |
| V3 law (oracle) | B1b light | 20 | 83 | 83 | 74 | 1.06 [1.03, 1.14] | 0.002 | 1.07 / 1.05 | 1.18 (0.011) |
| V3 law (oracle) | B1b light | 50 | 186 | 128 | 120 | **1.52** [1.33, 1.83] | 4e-6 | 1.28 / 1.90 | 1.94 (2e-5) |

Lengths: medians in m. Fraction of B_E0 (B1a): V1 0.50–0.71 vs L0 0.57–0.76; V2 0.54 / 0.72 vs
0.57 / 0.70.

**H1 (nonlinearity): not supported. H2 (stale operating point): not supported. H3 (drag law,
oracle): not supported by the rule** (helps at W 50, ×1.52, but only ×1.06 at W 20).

## What this establishes

1. **The stale operating point is not the cause** (V2: no change, HL 1.00–1.02).
2. **The nonlinear drag correction is not a fix as built.** It trades: better at low
   airspeed (×1.00–1.39), worse at high airspeed (×0.71–0.89), net ≈ 0.
3. **The drag law is a large lever at W 50 only.** Knowing the true (linear) law lifts the
   B1b light W 50 length from 128 to 186 m; at W 20 it barely moves (83 → 83 m median). The
   B1b light **W 20** failure is therefore **not** explained by the drag law either.
4. The cause of the two B1 failures is **not identified** by the pre-registered tests.

## Cause hypotheses still open (not tested, no fix)

- **V1's high-airspeed loss.** The 1 s refresh re-zeros the mean-wind deviation and rotates
  the gust frame while the gust states and covariance stay in the old frame; at high
  airspeed the drag slope is large, so this frame inconsistency costs more than the
  nonlinear correction gains.
- **B1b light W 20.** In light wind both filters sit at ≈ 0.7 of the bound at W 20 and the
  gap between them is small (×1.12); the 10 m half-corridor is crossed early (median 70–80 m,
  ≈ 15 s), when the error is dominated by the state at t_loss (shared with E0 through the
  t_s start) rather than by the drag model.
- **B1e W 50.** Unchanged by V1 (×1.17, p 0.39); remains a dispersion effect from a few
  low-airspeed seeds on which E0 flies 250–480 m.

Stage stops here (PLAN_v3 section 5). Claim 3 stands where B1 held.
