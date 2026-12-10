# Stage B1h criteria: sensitivity of the bound to a wrong drag law; strong wind

Committed before any B1h code or run (user, 2026-11-03: B1h before B3; strong wind added).
B1g showed the linearised PCRB does not change when the drag *parameters* are uncertain within
one law (B_g / B_k = 1.00). B1h asks the different question: what happens to the bound when it
is computed with the **wrong law**, and does any filter beat the bound computed with the true
law. Wording rule: none of these quantities is called a "misspecified CRB" (MCRB theory is for
static parameters with a pseudo-true value; this is a dynamic Bayesian filtering problem).

## Quantities per seed (all in the A1b linear framework, drag law known in each, `mixed` form)

| name | definition | what it is |
|---|---|---|
| **B_true** | median first-passage L* of the optimal filter, model = truth law | PCRB-based bound under the truth |
| **B_ass** | the same, model = an assumed (wrong) law, truth not used | the bound an analyst would *predict* with the wrong law; not a bound for the truth |
| **L_mis** | median L* of the filter designed on the assumed law, run on the truth (exact joint covariance + Monte Carlo, as A1c `a1c_eval`) | performance of a mismatched filter, not a bound |

Each from 200 Monte Carlo paths with the seed's RAND_STREAM, W ∈ {20, 50} m, v = 5 m/s, the
seed's wind parameters (as `check_a1b`). Laws: Q = CB quadratic D2; L = CB linear fit D1;
T_med = B2a median mix (B1g).

## Pairs (truth → assumed), seeds from the B1g files

| pair | truth | assumed | classes / seeds |
|---|---|---|---|
| **P1** | L | Q | light, moderate (B1g T_L seeds) |
| **P2** | Q | L | moderate (B1g T_Q seeds) |
| **P3** (realistic) | T_med | Q (what A1b–B1 assumed) | light, moderate (B1g T_med seeds), strong (below) |
| P4 | T_med | L | as P3 (reported) |

## Strong wind (new class)

WFIP2 b0 calibration/dev records with 15-min mean ≥ 12.41 m/s (P1 R1 strong threshold), from
every calibration/dev day (`results/p2/wfip2_cal_strong.csv`: 981 records, 64 days); Dryden truth
driven by one record per seed, as the moderate class. Truth T_med; E0-std and Lg in the loop
(B1g settings); dev seeds **92101–92200** (never flown in the strong class). The course stays
North at 5 m/s: seeds whose mean airspeed exceeds v_max = 14.7 m/s are infeasible (expected
≈ 58 % from the record list) and are **counted and reported, not flown**. 200 runs.

## Rules

Wilcoxon signed-rank (two-sided) on logs; HL + 95 % CI. For PIT: u = fraction of the B_true
(or B_ass) Monte Carlo paths with L* below a filter's empirical L* on that seed; for the optimal
filter u is uniform, so a real filter has median u ≤ 0.5 unless the bound is not valid.

- **H1 bound misprediction** (P1–P4, per class × W): ratio B_ass / B_true. "Material" if the
  median is outside [0.91, 1.10] and p < 0.05; > 1 = the wrong law predicts a **longer** safe
  distance (optimistic), < 1 = shorter (pessimistic). Also by low / high airspeed half.
- **H2 bound validity under the truth** (E0, Lg; T_med light / moderate / strong, T_L, T_Q):
  "violated" if median u(B_true) > 0.5 with a sign test p < 0.05.
- **H3 the assumed bound** (P3): the same test on u(B_ass): "the bound assumed in A1b–B1 would
  be violated" if median u > 0.5, p < 0.05.
- **H4 gaps** (reported): E0 / B_true, Lg / B_true, E0 / B_ass, Lg / B_ass, L_mis / B_true.
- **H5 the B1g failure cell** (T_L, light, W 20): "at the physical limit" if median
  Lg / B_true ≥ 0.90; otherwise "filter-limited".
- **GS strong-wind gain**: r = L*_Lg / L*_E0 on feasible seeds; PASS if median r ≥ 1.10 and
  p < 0.05 at both W, with ≥ 20 feasible pairs (else "insufficient").

Outcome for claim 1: "robust to the drag law" if no H2 violation and P3 is not material at any
class × W; otherwise claim 1 carries the measured misprediction factor and direction.
Report `analysis/staged/B1h.md`, then STOP.

Data note: the WDH login is now set (`WDH_USER` / `WDH_PASS`, 2026-11-03); the WFIP2 20 Hz series
for a real-gust strong-wind cell are fetched before B4, not in B1h.
