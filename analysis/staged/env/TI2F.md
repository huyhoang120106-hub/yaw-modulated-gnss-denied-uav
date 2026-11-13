# TI-2F result: real turbulence is rarely below TI-2's validated range

Criteria: `TI2F_criteria.md`, committed before the computation (d6dc75c). Output: `TI2F_output.txt`. Calibration/dev days only.

## Decision: **NEGLIGIBLE**

| source | segments | σ_h < 0.17 m/s | σ_h < 0.30 m/s | p1 | p5 | median |
|---|---|---|---|---|---|---|
| MoTUS (10 min) | 8050 | **1.55 %** | 11.7 % | 0.157 | 0.233 | 0.609 |
| WFIP2 (15 min) | 14997 | **1.82 %** | 11.0 % | 0.146 | 0.229 | 0.658 |
| pooled | 23047 | 1.73 % | 11.2 % | 0.151 | 0.230 | 0.636 |

In both sources, fewer than 2 % of the real segments are below the lowest turbulence TI-2 validated (0.17 m/s). The limit is 5 %. The user's scope decision (no flight without turbulence) holds on measured wind.

## What remains of the floor (descriptive)

- Below 0.30 m/s (about 11 % of real segments), the false floor of 0.11–0.15 m/s still biases the reading up. In quadrature, that is about +26 % at 0.17 m/s and +9 % at 0.30 m/s.
- Above 0.30 m/s (89 % of real segments), the bias is under 9 %.
- This is a known limit, kept as it is.
