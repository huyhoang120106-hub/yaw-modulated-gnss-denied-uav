# Stage B1h report: the bound does not depend on the drag law; a filter built on the wrong law does; strong wind GS PASS

Criteria: `analysis/staged/B1h_criteria.md` (6bb9e47); code ba62fe5. Bounds for 198 seeds
(B1g files: T_med light 50 / moderate 44, T_L light 25 / moderate 23, T_Q moderate 23; strong
33), 200 Monte Carlo paths each. Strong class: 200 flights on dev seeds 92101–92200.

## H1 — bound with a wrong law vs the bound with the true law (median B_ass / B_true)

| pair | light W 20 / 50 | moderate W 20 / 50 | strong W 20 / 50 |
|---|---|---|---|
| P1 truth L → assumed Q | 1.00 / 1.01 | 1.00 / 1.00 | — |
| P2 truth Q → assumed L | — | 1.00 / 1.00 | — |
| P3 truth T_med → assumed Q | 1.00 / 1.00 | 1.00 / 1.00 | 1.00 / 1.00 |
| P4 truth T_med → assumed L | 1.00 / 1.00 | 1.00 / 1.00 | 1.00 / 1.00 |

HL estimates 0.98–1.02; **not material in any cell** (largest |deviation| 1–3 %, both airspeed
halves). B_true medians: light 130 / 328–330 m, moderate 85–90 / 188–198 m, strong 85 / 170 m.

## H2 / H3 / H4 — validity and gaps (medians)

| truth, class | W | E0 / B_true | Lg / B_true | u(B_true) E0 / Lg | L_mis(Q) / B_true |
|---|---|---|---|---|---|
| T_med light | 20 / 50 | 0.59 / 0.34 | 0.79 / 0.60 | 0.11 / 0.29, 0.01 / 0.14 | 0.91 / 0.92 |
| T_med moderate | 20 / 50 | 0.65 / 0.44 | 0.87 / 0.89 | 0.12 / 0.33, 0.01 / 0.39 | 0.77 / 0.79 |
| T_med strong | 20 / 50 | 0.63 / 0.50 | 1.06 / 0.92 | 0.06 / 0.56, 0.00 / 0.39 | 0.50 / 0.51 |
| T_L light | 20 / 50 | 0.61 / 0.31 | 0.68 / 0.39 | 0.14 / 0.21, 0.00 / 0.01 | 0.81 / 0.79 |
| T_L moderate | 20 / 50 | 0.77 / 0.51 | 0.90 / 0.63 | 0.28 / 0.43, 0.01 / 0.06 | 0.41 / 0.39 |
| T_Q moderate | 20 / 50 | 0.67 / 0.51 | 0.86 / 0.83 | 0.12 / 0.30, 0.01 / 0.29 | 1.00 / 1.03 |

**H2: no violation** (no median u > 0.5 with p < 0.05; the largest, Lg strong W 20 u = 0.56,
p 0.49, i.e. at the bound). Note on ratios above 1 (Lg / B_true = 1.06, strong W 20): B_true is
the *median* first-passage distance of the optimal filter, and each seed contributes one
realisation of Lg, so even the optimal filter would exceed B_true on about half of the seeds.
The ratio of medians is therefore not a validity test; the PIT u is (u = 0.5 means "as good as
the optimal filter"). With 33 seeds the sign test cannot separate u = 0.56 from 0.5 (p 0.49): Lg
is at the bound within the resolution of this sample, not shown to beat it. **H3: the quadratic bound used in A1b–B1 is not violated either**
(it equals B_true within 1–3 %).

## H5 — the B1g failure cell (T_L, light, W 20)

Lg / B_true = 0.68 (E0 0.61) → **filter-limited**, not at the physical limit: about 30 % of the
bound distance is left.

## GS — strong wind (T_med truth, WFIP2 records ≥ 12.41 m/s)

100 seeds, **67 infeasible (67 %)**: with the North course at 5 m/s the mean airspeed exceeds
v_max = 14.7 m/s (PX4 45° tilt limit); 33 feasible pairs.

| W | Lg | E0 | median r | HL [95 % CI] | p | |
|---|---|---|---|---|---|---|
| 20 | 85 m | 51 m | 1.55 | 1.53 [1.37, 1.70] | 3e-7 | PASS |
| 50 | 143 m | 78 m | 1.68 | 1.90 [1.58, 2.22] | 2e-10 | PASS |

**GS: PASS.**

**Claim 1 outcome (criteria rule): robust to the drag law** (no H2 violation, P3 not material).

## Findings

1. **The linearised bound is insensitive to the drag law itself**, not only to its parameters
   (B1g): computing it with the wrong law changes it by ≤ 3 % in every pair, class and corridor.
   Reason: the accelerometer measures the drag specific force directly, so velocity propagation
   needs no drag model; the law only matters for turning that measurement into airspeed / wind
   information, which the gusts mask. The error budget is set by inertial integration
   (tilt / bias) and the gusts.
2. **A filter designed on the wrong law is not insensitive**: the optimal filter for the
   quadratic law run on other truths reaches only 0.39–0.92 of B_true (0.39–0.41 with the linear
   truth in moderate wind, 0.50–0.51 in strong wind). So the drag law is a *filter design*
   issue, not a *bound* issue — which is what Lg addresses (Lg 0.83–1.06 of B_true in
   moderate / strong wind).
3. **Strong wind enlarges the gain**: Lg beats E0 by 55–68 % and sits at the bound
   (0.92–1.06), while E0 stays at 0.50–0.63. But two thirds of the strong-wind cases cannot fly
   the 5 m/s course at all under the PX4 tilt limit — a platform limit worth stating.
4. Where headroom remains: light wind (Lg 0.39–0.79 of the bound), the linear truth at W 50
   (0.39–0.63), and the B1g failure cell (0.68, filter-limited).

## Limits

All in the 2D linearised framework (the bound is a linear-Gaussian PCRB at the truth law; the
insensitivity is a statement about that bound). Strong-wind gusts are Dryden from 15-min
statistics, not measured 20 Hz series (WFIP2 20 Hz to be fetched before B4; WDH login set).

Stage stops here (PLAN_v3 section 5).
