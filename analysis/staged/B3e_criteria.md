# Stage B3e criteria: measured 3D turbulence instead of Dryden (3D, dev)

Committed before any B3e flight. User (2026-11-03): find the data / wind model that is missing
for the conclusions. Gap: every 3D moderate / strong flight so far (and all 2D moderate /
strong ones) used Dryden gusts from 15-min statistics (Gaussian, stationary, MIL σ_w / σ_u);
light used a measured series but horizontal only. First look at the WFIP2 20 Hz sonic
(2016-02-23, 93 15-min blocks): 1-s gust increments have kurtosis 4.1–4.6 (Gaussian 3) and
σ_w / σ_u = 0.68 (MIL at 20 m: 0.56) — the real wind is more intermittent and more vertical.

## Data (calibration/dev days only; test days untouched)

WFIP2 `met.z21.00` sonic at 21 m, 20 Hz, u, v, w (`wfip2_convert3.py`, `wfip2_fetch3.py`; Wind
Data Hub login from WDH_USER / WDH_PASS): the 16 R9 days (format day, 10 moderate, 5 strong)
+ 10 calibration/dev days with the most strong 15-min records + 6 calibration/dev light days at
evenly spaced median ranks (`data/wfip2_3d_extra_days.json`). Amendment to P1 R9 (which fixed
16 days): more calibration/dev days, same split rule.

## Wind in the flight

The measured 3D series is the truth wind (no Dryden). Taylor's frozen-turbulence hypothesis maps
the tower time series to the vehicle: the vehicle crosses the eddies at its mean airspeed
|v − w̄|, the tower at |w̄|, so the series is read at rate k = |v − w̄| / |w̄| (per flight,
constant). Window per seed (draws from the run's third stream): a day of the class, then a
random start whose window mean speed is in the class range (light < 6.32, moderate 6.32–12.41,
strong ≥ 12.41 m/s at 20 m, P1 R1), ≥ 95 % valid samples; up to 500 tries. E0-3D gets the
window's mean and σ_u as its nominal (as before); Lg its fixed nominal gust model.

## Cells (paired E0-3D / Lg-3D flights, T_med truth, S0, W ∈ {20, 50} m)

| cell | class | seeds |
|---|---|---|
| R0 | light (WFIP2 light days) | 92101–92125 |
| R1 | moderate | 92101–92130 |
| R2 | strong (5 strong-class + 10 extra days) | 92101–92180 (infeasible counted; ≥ 15 pairs needed) |

## Rules

- **Gain (per cell × W)**: r = L*_Lg / L*_E0, median r ≥ 1.10 and p < 0.05 (as B1–B3d).
- **Bound validity on measured turbulence (claim 1)**: PCRB-3D per seed with the Dryden model at
  the window's mean and σ_u (truth law known); PIT u of E0-3D and Lg-3D; violated if median
  u > 0.5 with sign-test p < 0.05. A violation means the Dryden-based bound is not a valid
  bound for real turbulence.
- **Reported**: kurtosis of 1-s increments and σ_w / σ_u of the windows used vs Dryden / MIL;
  r by low / high airspeed; infeasible counts; Lg / B and E0 / B vs B3b / B3d.

Report `analysis/staged/B3e.md`.
