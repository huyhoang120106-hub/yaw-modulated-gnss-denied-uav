# Stage B3b report: E0-3D and PCRB-3D — PASS (J, R, V, S)

Criteria: `analysis/staged/B3b_criteria.md` (802222a). Seeds 92101–92125, T_med truth, E0-3D in
the loop, S0. 50 flights (2 moderate seeds infeasible, not flown), 0 non-finite; wall time
≈ 470–490 s per flight.

| check | result | |
|---|---|---|
| **J** Jacobians (tests/test_e3.m, 20 random states) | max relative error 2.6e-9 (after the fixes below) | PASS |
| **R** PCRB-3D / 2D bound (moderate, 23 seeds) | 1.00 (W 20), 0.99 (W 50) | PASS |
| **V** bound validity (PIT of E0-3D in the PCRB-3D distribution) | moderate u 0.02 / 0.00, light u 0.01 / 0.00 — far below the bound, no violation | PASS |
| **S** sanity | all finite; pre-loss horizontal error median 2.72 m (moderate), 2.54 m (light) | PASS |

| class | W | E0-3D L* | PCRB-3D | 2D bound | E0-3D / B | (2D E0 / B, B1h) |
|---|---|---|---|---|---|---|
| moderate | 20 | 46 m | 90 m | 95 m | 0.49 | 0.65 |
| moderate | 50 | 82 m | 215 m | 220 m | 0.42 | 0.44 |
| light | 20 | 41 m | 125 m | 120 m | 0.34 | 0.59 |
| light | 50 | 89 m | 330 m | 308 m | 0.28 | 0.34 |

## Findings

1. **The 3D bound equals the 2D bound** (ratio 0.99–1.00): the information limit found in 2D
   carries over to 6-DoF flight with vertical gusts, attitude dynamics and the barometer. Claims
   1–2 do not depend on the 2D reduction.
2. **E0-3D is further from the bound than the 2D E0** (0.28–0.49 vs 0.34–0.65): in 3D the
   real attitude dynamics and the thrust coupling add error the 2D first-order tilt model did
   not have, and E0's model (quadratic drag, first-order gust) captures less of it. The gap
   between the baseline and the bound — the room Lg can use — is wider in 3D.

## Fixes made in B3b (before the evaluation runs)

1. Consolidated platform in 3D (`p3_sk8px4`): without it the PCRB-3D was 1.6–1.7 × the 2D bound
   (weaker gyro drift in the P3D Step 1 values).
2. Check J found two Jacobian inconsistencies in the first E0-3D code: the attitude rows missed
   the x / y gyro response c in the b_gz and s derivatives, and the accelerometer rows missed the
   (I + S_a) factor; the S_g consider states were added to the nominal rate model so their
   Jacobian is consistent. After the fixes the error is 2.6e-9.
