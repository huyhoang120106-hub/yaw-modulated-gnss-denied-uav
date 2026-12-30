# Stage B1g criteria: unknown drag law in the bound and in the filter (2D, dev)

Committed before any B1g code or run. Basis: B2a (`B2a.md`): on real multirotors the drag is
linear-dominated (linear share k1 / (k1 + k2 V) at V = 10 m/s: median x 0.80, y 0.75; IQR
x [0.68, 0.98], y [0.55, 0.93]); the split is not identifiable per vehicle, so by the B2a
mapping both terms become STATE with broad priors. E0-std stays frozen (quadratic model) and is
the baseline.

## Drag family (per body axis i)

drag_i = −(D1_i v_i + D2_i ‖v‖ v_i) (CB eq. (5) form, d0 = 0). A **share** s_i at V_ref = 10 m/s
(B2a D5 speed) and a magnitude fix the pair: D1_i = s_i M_i V_ref, D2_i = (1 − s_i) M_i, so the
drag at V_ref is M_i V_ref² whatever the share.

## Truth cases

| case | truth drag | role |
|---|---|---|
| **T_med** | s = (0.80, 0.75) (B2a medians), M = CB D2 | main (realistic) |
| T_lo | s = (0.68, 0.55) (B2a lower quartiles), M = CB D2 | robustness |
| T_hi | s = (0.98, 0.93) (B2a upper quartiles), M = CB D2 | robustness |
| T_Q | CB quadratic (s = 0), as all earlier stages | robustness (outside the prior) |
| T_L | CB linear fit D1 = diag(2.74, 1.44), as B1b | robustness |

## Filters (in the loop, from t_s = 60 s, as A1e / B1 otherwise)

- **E0-std** (frozen, quadratic D2 × (1 + 0.15 u)).
- **L0**: the B1 linear filter (E0's quadratic drag, scale states consider).
- **Lg (new)**: the linear filter with the mixed law. Nominal from E0's drag knowledge at t_s
  and the B2a share: M = E0's D2 × E0's drag scale, s = (0.80, 0.75) → D1n, D2n. States 18:19
  become δD1 and two states δD2 are appended; both **estimated** (not consider), priors
  σ(δD1) = 0.25 D1n, σ(δD2) = 0.55 D2n (the B2a IQR ends with ±15 % magnitude lie within 2σ).
  Accelerometer scale states stay consider. Lg reads no truth.

## Bound

PCRB of A1b with the mixed law linearised at the truth (T_med), two versions:
- **B_g**: δD1, δD2 with the Lg prior (drag law unknown);
- **B_k**: δD1, δD2 known (zero prior variance).
The cost of not knowing the drag law is B_g vs B_k. (B_g has the *larger* error bound, i.e.
the *shorter* bound distance L*.)

## Part 1 — identifiability (before any evaluation run)

On the P2 dev wind parameters of seeds 92101–92150 (both classes, as `check_a1b`), from the
B_g pre-loss phase: posterior / prior standard deviation of δD1 and δD2 at t_loss (per axis)
and their correlation. Smoke: Lg in the loop on seeds 92151–92155 (T_med, moderate): finite
L*, δD estimates at t_loss within 3σ of the truth deviation for ≥ 80 % of the 20 components.
Part 1 is reported (`B1g_ident.md`); the smoke is the only gate: if it fails, stop and report.

## Part 2 — evaluation (unused dev seeds)

| cell | truth | classes | seeds | filters |
|---|---|---|---|---|
| main | T_med | light, moderate | 92151–92200 | E0, Lg, L0 |
| robust | T_lo, T_hi, T_Q, T_L | moderate | 92151–92175 | E0, Lg |
| robust | T_L | light | 92151–92175 | E0, Lg |

550 runs, S0, v = 5 m/s, W ∈ {20, 50} m.

## Rules (r = L*_Lg / L*_E0 per seed, floor 5 m; Wilcoxon signed-rank on log r, HL + 95 % CI)

- **G1 (claim 3 under realistic drag)**: T_med, both classes × W: median r ≥ 1.10 and p < 0.05.
- **G2 (robustness)**: every robustness cell × W: median r ≥ 1.10 and p < 0.05.
- **B1g PASS = G1 and G2.**
- Reported: Lg / B_g and E0 / B_g (T_med, per class × W: claims 2 and 3 under the unknown drag
  law); B_g vs B_k; Lg vs L0 (T_med, HL, p: the value of the drag states); low / high airspeed
  halves.

Seeds 93201–93400 and 95001–95200 are not used. Report `analysis/staged/B1g.md`, then STOP.
