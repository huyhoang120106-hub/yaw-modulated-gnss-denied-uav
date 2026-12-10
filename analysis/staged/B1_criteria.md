# Stage B1 criteria: is the linear filter's gain robust to model mismatch? (2D, dev)

Committed before any B1 code or run. Context: A1e PASS (in-loop gain 32–54 %) with a defect:
the linear filter knew the truth drag coefficient (`decisions.md`, 2026-11-02).

## Cells (the linear filter always gets E0's drag model: D2 × (1 + 0.15 u) and E0's drag-scale
## states at t_s; everything else as A1e)

| cell | truth / estimator change | classes | seeds |
|---|---|---|---|
| **B1a corrected** | none (A1e setting, defect fixed) | light, moderate | 92101–92150 |
| **B1b linear-drag truth** | truth drag = CB's **linear** fit D1 = diag(2.74, 1.44) N s/m (D2 = 0); both estimators keep their quadratic model (structural mismatch) | light, moderate | 92101–92125 |
| **B1c heading 3°** | heading noise 3° (truth and E0's R, as stage 5 `head_3`) | moderate | 92101–92125 |
| **B1d drag −15 %** | estimator D2 = truth × 0.85 for every seed (stage 5 `Dm`) | moderate | 92101–92125 |
| **B1e drag +15 %** | estimator D2 = truth × 1.15 (stage 5 `Dp`) | moderate | 92101–92125 |

Each cell: E0-std in the loop and the linear filter in the loop on the same seeds (B1a reuses
the A1d E0 runs, whose setting is unchanged). S0 branch, v = 5 m/s, W ∈ {20, 50} m.

## Rule

Per cell and W: r = L*_lin / L*_E0 (floor 5 m), Wilcoxon signed-rank on log r, HL ratio + 95 % CI.
- **B1 PASS (claim 3 robust in 2D)**: in **every** cell × W, median r ≥ 1.10 and p < 0.05.
- Otherwise FAIL: claim 3 is reported only where it holds; cause hypotheses only.
- T12 (unit): the drag-source flag off reproduces the A1e code path; on, the filter's D2 equals
  E0's at t_s.
