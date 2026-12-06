# WS extra (logged diagnostics, 2026-11-29): AR forecasting, and Dryden against real wind

**Status:**
- Not a gated stage: no rule was fixed before these analyses. Logged development diagnostics only.
- Run by a helper agent, reviewed here.
- Data: the dev segments of `results/wd_grid_v1` (8797).
- Seeds 92900–92905 are RNG seeds of these diagnostics only (estimate noise, Dryden twins, subsample, tests, bootstrap). No flight uses them. They were registered after use; disclosed.

**Code and output:**
- `experiments/wd/ws_ar_dryden.py` (with its own tests on synthetic AR(2) and ARIMA(1,1,0));
- `experiments/wd/ws_rho_bootstrap.py` (reads `per_segment.npz`, which `ws_ar_dryden.py` writes next to it; that file is not committed);
- output `WS_extra_output.txt`.

## 1. "Why not forecast the wind with a data-driven model?" (AR / ARIMA)

**Method.** AR(p) on the 600 s, 1 Hz history, p chosen by AIC (median 7), recursive forecast, and the covariance from its state space.

**Mean prediction.** At 120 s, AR / S2 (E2's two-slot law) is (paired HL, 95 % CI):
- light 1.10 [1.08, 1.11];
- moderate 1.11 [1.09, 1.12];
- strong 1.04 [1.02, 1.06].

AR is **worse** in every class. It is about as good as holding the 60 s mean.

**Honesty.** AR's ρ is 1.21 / 1.55 / 2.31 / 4.88 at 30 / 60 / 120 / 300 s. It reverts to the history's mean as if that mean were known.

An AR on the increments (ARIMA) swings to under-confident (ρ 0.16 at 300 s) and its drift is 30–44 % worse.

**Reading.** A generic data-driven forecaster does not beat the identified two-slot law, either in the mean or in the spread. This answers the reviewer's question with numbers.

## 2. Is the single-scale model honest on Dryden wind but not on real wind?

**Method.**
- 1500 dev segments (500 per class), each with a Dryden twin of the same mean wind and σ_u (MIL-F-8785C, L = 116 m at 20 m).
- Both run through the same stand-in estimate and the same predictors.

**ρ(120) of S1, the single-scale model as in E1h and the common filters:**

| class | real | Dryden |
|---|---|---|
| light | 1.40 | 0.74 |
| moderate | 2.03 | 0.81 |
| strong | 1.64 | 0.66 |

**All classes:**
- ρ real / ρ Dryden for S1 is 2.30 [2.04, 2.61] at 120 s and 4.18 [3.70, 4.69] at 300 s (bootstrap);
- the share outside the 95 % ellipse at 120 s is 22 % on real wind against 3.7 % on Dryden.

**E2's two-slot law (S2)** is near honest on real wind (1.08–1.23) and mildly under-confident on Dryden.

**Reading.** A filter tuned or validated on Dryden turbulence looks honest in simulation and is about 2× (120 s) to 4× (300 s) overconfident on measured wind. Real wind holds more slow (minutes) variability at the same σ_u than Dryden does.

This is a finding for the paper (C4), and the reason E2 learns the slow layer.

## Caveats

- **The stand-in estimate** is the main WS case only (τ_e 3 s, σ_n 0.5 m/s). WS.md shows S1's real-wind gap shrinks with a slow or noiseless estimate. The decisive check is the real filter (S3).
- **Short horizons.** At 30 s every model is about 1.2–1.4 on both winds: that comes from the stand-in estimate, not from real wind.
- **Heavy tails.** Even S2 is outside its 95 % ellipse in 12–17 % of real segments.
- **Taylor speed.** The Dryden twins use the vehicle's airspeed; the masts are fixed. A variant with V = |w̄| gives the same picture.
- **The AR covariance** ignores parameter and intercept uncertainty, as specified.
