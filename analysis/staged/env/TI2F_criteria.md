# TI-2F criteria: how often is real turbulence below the range TI-2 validated?

Committed before the computation. The user asked for this step (2026-11-13: "làm 2 cái việc nhỏ trước"). It uses measured wind statistics only: no flight, and no estimator or statistic is changed.

## Why

TI-2 reads a false floor of about 0.11–0.15 m/s (TI-2D, TI-2E). The statistic was validated from a true horizontal σ of about 0.17 m/s upward: Dryden 0.2 passed, with a true σ of 0.17–0.19. The user left the no-turbulence winds out of scope, because in flight there is always some turbulence (`analysis/decisions.md`, 2026-11-13). This step checks that assumption on the measured wind.

## Data (calibration/dev days only; the test days are not read)

- **MoTUS**: the 20 Hz north/east files of the days marked `calibration/dev` in `data/motus_days.csv`, in 10-min segments with ≥ 90 % valid samples (rule R3).
- **WFIP2** (`met.z21`, sonic at 21 m): the b0 15-min records of the 159 days marked `calibration/dev` in `data/wfip2_days.csv`. The same validity filter as `wfip2_b0_days.py` is used (R7, R8: no missing value, ≥ 90 % used records, u_var + v_var ≥ 1e-4).

For each segment, σ_h = sqrt((var u + var v)/2). This is the definition of TI-2's s_true. There is no height scaling: MoTUS is at its sensor height, and WFIP2's 21 m is close to the flight height of 20 m.

## Readings (`ti2f_real_sigma.py`)

Per source and pooled:
- the share of segments with σ_h < 0.17 m/s (below the validated range);
- the share with σ_h < 0.30 m/s (there the floor adds ≥ about 9 % in quadrature);
- the 1st, 5th and 50th percentiles of σ_h.

## Decision (fixed now)

| condition | verdict |
|---|---|
| share below 0.17 m/s < 5 % in **each** source | **NEGLIGIBLE**: the floor rarely matters in real wind; it is kept as a known limit |
| otherwise | **MATTERS**: real wind is below the validated range often enough that the floor must be removed before the statistic is used |

## Limits

- 10- and 15-min block statistics: block-mean removal, not the flight window's line removal.
- Two sites (urban MoTUS, open-terrain WFIP2).
- The sensors measure at a fixed point, whereas the vehicle moves through the air (Taylor's hypothesis). This makes σ on the vehicle's path similar or larger.
