# EK audit: is E0 ("PX4-style") faithful to PX4 EKF2? (2026-11-30)

**Source.** PX4-Autopilot `main` at 70c74cb (2026-11-30): `src/modules/ekf2/params_drag.yaml`, `params_wind.yaml`, `module.yaml`, and `EKF/python/tuning_tools/mc_wind_estimator/readme.md` (sparse clone, read in full).

## PX4 EKF2's horizontal wind / drag setup (defaults)

| parameter | default | meaning (from the source) |
|---|---|---|
| EKF2_DRAG_CTRL | **0 (off)** | drag-based multirotor wind estimation is disabled unless the user enables it |
| EKF2_DRAG_NOISE | 2.5 (m/s²)², range 0.5–10 | specific drag force observation noise variance; "increasing this makes the wind estimates adjust more slowly" |
| EKF2_BCOEF_X / _Y | 100 kg/m², range 0–200 | bluff-body (quadratic) drag |
| EKF2_MCOEF | 0.15 1/s, range 0–1 | momentum (linear) drag |
| EKF2_WIND_NSD | 0.05 m/s²/√Hz | "when unaided, the wind estimate uncertainty (1-sigma) increases by this amount every second": a random walk, **no gust state** |
| EKF2_ACC_NOISE / EKF2_GYR_NOISE | 0.35 m/s² / 0.015 rad/s | IMU noise for the covariance prediction |
| EKF2_NOAID_TOUT | 5 s | dead-reckoning time before the horizontal solution is declared invalid |

**Tuning (PX4's own script).** BCOEF_X/Y, MCOEF, and (experimental) DRAG_NOISE are fitted from a flight log. The script assumes no wind.

## Our E0 (`e0p`) against it

| item | PX4 EKF2 | our E0 | faithful? |
|---|---|---|---|
| drag fusion | on only if enabled; linear + quadratic law | on; law calibrated on the figure-eight (as from a log) | yes, if "enabled and tuned" is the baseline |
| wind model | mean wind random walk, NSD 0.05 | mean wind random walk **plus a Gauss–Markov gust state** (σ 1.5 m/s, τ 16.6 s) and a coloured accelerometer-model error (`sk8_px4_params.m`, c.e0x) | **no**: E0 has more structure than EKF2 |
| drag noise | 2.5 (m/s²)² or tuned | its own design | **not checked to match** |

## Consequence

**E0 is a PX4-*style* filter, not PX4 EKF2.** A claim against PX4 needs a member built to EKF2's structure and defaults:
- **ekf2_def:** drag fusion enabled; law from the calibration; DRAG_NOISE 2.5; WIND_NSD 0.05; no gust state.
- **ekf2_tun:** as ekf2_def, with DRAG_NOISE set from the calibration residual, as PX4's tuning script does.
- **The competitor's score** is the better of the two (favours PX4).

PX4 as shipped (drag fusion off) would be pure inertial dead-reckoning. It is not used as the baseline, because it would be an unfair straw man.
