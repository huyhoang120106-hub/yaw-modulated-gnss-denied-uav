# Stage B1g part 1: identifiability of the drag law before t_loss

Criteria: `analysis/staged/B1g_criteria.md` (dd525d6); code f9e2c1d. Script `checks/b1g_ident.m`.

## Bound side (B_g model, T_med linearisation, P2 dev wind parameters of seeds 92101–92150)

| class | seeds | post / prior std δD1 (x, y) | post / prior std δD2 (x, y) | corr(δD1, δD2) (x, y) |
|---|---|---|---|---|
| light | 50 | 0.99, 1.00 | 1.00, 1.00 | −0.01, −0.00 |
| moderate | 46 | 1.00, 0.99 | 1.00, 1.00 | −0.00, −0.01 |

**The drag law is not learned at all before t_loss**: 300 s of straight, constant-speed flight
with GNSS leaves the prior of δD1 and δD2 unchanged. The airspeed hardly varies (only through
gusts), and the drag level is absorbed by the unknown mean wind and accelerometer bias, so the
data carry no information on the slope split.

## Smoke gate (Lg in the loop, T_med, moderate, seeds 92151–92155)

All runs finite (L* 49–151 m at W 20, 143–390 m at W 50). δD estimates at t_loss stay at
≈ 0 (|est| ≤ 0.03 vs prior sd 0.45–0.80 for δD1, ≤ 0.0006 vs 0.033–0.044 for δD2); the truth
deviations lie within 3σ in 20 / 20 components → **smoke PASS** (the only gate). The pass is
trivially satisfied by the unlearned prior, consistent with the bound side.

## Consequence (reported, no change)

In the B1g mission the drag states act as uncertainty the filter carries rather than
parameters it learns: Lg is a mixed-law filter with a prior-sized drag uncertainty. Learning the
law would need airspeed excitation before t_loss (speed changes or turns), which the P2 mission
does not contain. Part 2 runs as committed.
