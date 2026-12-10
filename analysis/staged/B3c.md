# Stage B3c report: Lg-3D smoke — gate PASS

Criteria: `analysis/staged/B3c_criteria.md` (9e6efda). Seeds 92196–92200, moderate, T_med truth,
Lg-3D in the loop (E0-3D underneath for the inner loop and as a shadow). No fix was needed.

| seed | airspeed | finite | pre-loss horizontal error E0 / Lg | L*_Lg (W 20 / 50) | E0 shadow in the same flight |
|---|---|---|---|---|---|
| 92196 | 10.0 m/s | yes | 2.00 / 1.95 m | 110 / 146 m | 75 / 110 m |
| 92197 | 11.7 | yes | 2.79 / 2.52 | 99 / 162 | 41 / 72 |
| 92198 | 9.4 | yes | 1.99 / 1.91 | 144 / 207 | 54 / 93 |
| 92199 | 10.5 | yes | 1.17 / 1.23 | 97 / 165 | 45 / 143 |
| 92200 | 9.7 | yes | 2.13 / 2.12 | 65 / 129 | 55 / 78 |

**Gate: PASS** (all finite, Lg pre-loss median ≤ 3 m, L*_Lg > 0). The shadow column is only a
sanity view (the shadow E0 flies Lg's trajectory); the claim-3 comparison is the paired E0-run
vs Lg-run of B3d. Wall time 340–780 s per flight.
