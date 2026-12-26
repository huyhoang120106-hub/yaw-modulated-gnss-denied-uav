# Stage B3d criteria: does Lg's advantage survive in 3D? (dev, 3D)

Committed before any B3d run. Paired flights per seed: E0-3D in the loop (mode e0) and Lg-3D in
the loop (mode lg), same seed (same truth draws, wind, sensor noise). r = L*_Lg / L*_E0 (floor
5 m), Wilcoxon signed-rank on log r, HL + 95 % CI. Pass bar for every cell × W (as B1 / B1g):
**median r ≥ 1.10 and p < 0.05**. Results are reported separately per cell.

| cell | truth / wind | class | seeds | role |
|---|---|---|---|---|
| **C1** | T_med | light, moderate | 92151–92175 | nominal: claim 3 in 3D |
| C2 | T_med, vertical gust σ_w × 2 | moderate | 92151–92175 | vertical disturbance |
| C3a | T_L (CB linear) | moderate | 92151–92175 | drag mismatch (linear truth) |
| C3b | T_Q (CB quadratic) | moderate | 92151–92175 | drag mismatch (quadratic truth) |
| C4 | T_med | strong | 92101–92160 | strong wind (infeasible seeds counted, not flown; ≥ 15 pairs needed) |

- **B3d PASS (claim 3 in 3D) = C1 passes** (both classes × W). C2–C4 are reported with the same
  bar as robustness results.
- **Bound consistency (test 5, C1 seeds)**: PCRB-3D per seed (truth law known); PIT u of E0-3D
  and Lg-3D L*: no violation (not median u > 0.5 with sign-test p < 0.05); ratios Lg / B, E0 / B
  reported next to the 2D values (B1h).
- **Reported**: altitude error at L* and its median per filter (vertical channel); tilt RMS and
  heading RMS after t_loss vs the horizontal error growth (attitude coupling, Spearman); low /
  high airspeed halves; infeasible counts.

Report `analysis/staged/B3d.md`, then the B3 summary `analysis/staged/B3.md`.
