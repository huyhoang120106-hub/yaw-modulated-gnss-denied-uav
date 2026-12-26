# Stage B1g report: unknown drag law in the filter — G1 PASS, G2 FAIL (1 of 10 robustness cells)

Criteria: `analysis/staged/B1g_criteria.md` (dd525d6); code f9e2c1d (T14 passes); part 1
`B1g_ident.md` (smoke PASS; drag law not learnable before t_loss). Unused dev seeds
92151–92200 / 92151–92175. 550 runs, 0 failures. r = L*_Lg / L*_E0; n = seeds with r ≠ 1.

## G1 — main, realistic drag (T_med, B2a medians)

| class | W | Lg | E0 | median r | HL [95 % CI] | p | |
|---|---|---|---|---|---|---|---|
| light | 20 | 93 m | 77 m | 1.24 | 1.25 [1.10, 1.42] | 0.001 | PASS |
| light | 50 | 194 m | 146 m | 1.57 | 1.63 [1.41, 1.91] | 7e-10 | PASS |
| moderate | 20 | 82 m | 62 m | 1.35 | 1.34 [1.20, 1.49] | 2e-6 | PASS |
| moderate | 50 | 186 m | 105 m | 1.74 | 1.88 [1.66, 2.07] | 6e-13 | PASS |

**G1: PASS.**

## G2 — robustness

| truth | class | W | Lg | E0 | median r | HL [95 % CI] | p | |
|---|---|---|---|---|---|---|---|---|
| T_lo | moderate | 20 / 50 | 84 / 179 | 59 / 104 | 1.39 / 1.83 | 1.33 / 1.85 | 7e-4 / 3e-6 | PASS / PASS |
| T_hi | moderate | 20 / 50 | 81 / 160 | 61 / 105 | 1.38 / 1.60 | 1.33 / 1.63 | 4e-4 / 2e-7 | PASS / PASS |
| T_Q | moderate | 20 / 50 | 78 / 176 | 60 / 99 | 1.41 / 1.53 | 1.30 / 1.71 | 0.010 / 4e-4 | PASS / PASS |
| T_L | moderate | 20 / 50 | 85 / 121 | 73 / 108 | 1.17 / 1.12 | 1.16 / 1.15 | 3e-4 / 6e-4 | PASS / PASS |
| T_L | light | 20 | 85 | 81 | 1.06 | 1.06 [0.94, 1.21] | 0.33 | **FAIL** |
| T_L | light | 50 | 140 | 132 | 1.12 | 1.13 [1.07, 1.25] | 9e-4 | PASS |

**G2: FAIL** (13 of 14 cells × W pass overall). **B1g: FAIL.**

## Reported

**Value of the drag states (Lg vs L0, T_med).** W 20: none (HL 1.00–1.02); W 50: **+30–34 %**
(light 194 vs 149 m, moderate 186 vs 132 m, p ≤ 5e-10).

**Bounds (T_med, per-seed medians).**

| class | W | B_g (law unknown) | B_k (law known) | B_g / B_k | Lg / B_g | E0 / B_g |
|---|---|---|---|---|---|---|
| light | 20 | 125 m | 130 m | 1.00 | 0.80 | 0.59 |
| light | 50 | 345 m | 328 m | 1.00 | 0.59 | 0.34 |
| moderate | 20 | 90 m | 90 m | 1.00 | 0.90 | 0.66 |
| moderate | 50 | 200 m | 198 m | 1.00 | 0.86 | 0.44 |

## Findings

1. **Claim 3 holds under the realistic (B2a) drag law and across the B2a spread**: the
   mixed-law filter beats E0 by 24–74 % (T_med), and by 33–83 % at the quartile laws.
2. The one failure is **the same cell as B1b**: linear-drag truth, light wind, W 20. It is not
   a drag-law effect (Lg = L0 at W 20 everywhere; the B1-diag oracle law also left it at ×1.06).
3. Carrying drag-law uncertainty is what makes the filter robust at W 50 (+30–34 % over L0),
   even though the law is not learned (part 1): the filter stops over-trusting the slope.
4. **The linearised PCRB is blind to drag-law uncertainty** (B_g / B_k = 1.00): the
   uncertainty enters only the drag level, which the accelerometer measures directly, and
   the slope error is second order in the linearisation. A bound that shows the cost of a
   wrong slope needs the truth / filter mismatch form (as A1c) or a non-linear bound. Claim 1
   must be stated with this limit.
5. Updated claims (2D, dev, T_med): E0 reaches 34–66 % of the bound, Lg 59–90 %.

## Cause hypotheses for the FAIL cell (not tested, no fix)

- Light wind, narrow corridor, linear truth: the 10 m half-corridor is crossed ≈ 15–20 s after
  t_loss, when the error is dominated by the state at t_loss that Lg takes over from E0 at t_s;
  at low airspeed the drag carries little information, so neither filter can separate. The
  linear truth has the weakest drag slope at low airspeed of all the cases, consistent with it
  failing only here.
- Sample size: 25 seeds (B1g main cells use 50); the CI is wide (0.94–1.21).

Stage stops here (PLAN_v3 section 5).
