# RV2 criteria: is the real post-filter vibration white? (check of E1h's noise estimate)

Fixed before the logs are downloaded again and measured (user 2026-11-16: "phần 5 … định xử lý như nào").

## Why

- E1h's noise awareness estimates the accelerometer noise from E[(a_k − a_k−1)²]/2. That equals the noise variance only if the noise is white.
- The simulator's vibration is white per sample.
- RV1 already recorded, per log, the lag-1 correlation of the first differences (`rho_diff`; −0.5 for white noise). Among the 11 healthy vehicles it held, it ranges from **−0.94 to +0.10**. That suggests real vibration is not white. Low-passed noise makes (Δa)²/2 too small, and near-Nyquist noise makes it too large.

## Data

- The 14 healthy vehicles of RV1b / RV1c (PX4's own vibration rules), their logs from PX4 Flight Review.
- They are downloaded again (the files were not kept) into the session's scratchpad.
- No new log is selected.

## Measurement (`experiments/rv1/rv2_white.py`)

**Series.** RV1's steady in-air segments (GNSS fix ≥ 3, eph ≤ 5 m, |v_z| < 1 m/s, ≥ 60 s) and `sensor_combined` accelerometer x and y. In each contiguous run (no sample gap > 1.5× the median interval), a centred 1 s moving average is removed (the flight's own slow motion). This leaves the high-passed series h.

**Per axis:**
- ρ1, ρ2: the autocorrelation of h at lags 1 and 2;
- w = mean((a_k − a_k−1)²)/2: E1h's statistic;
- v_B = B × var(block means of h over B samples), for B = 40 (the 0.2 s block of the filter) and B = 8: the long-run noise variance that a filter fusing every sample effectively faces;
- q = v_40 / w: the factor by which E1h's estimate misses that variance.

## Rule (fixed now)

- **WHITE** if every healthy vehicle has |ρ1| ≤ 0.1 on both axes. E1h's estimate stays.
- **COLOURED** otherwise. Step 2 follows:
  - a multi-scale (Allan-type, block-mean) noise estimate in the estimator;
  - a coloured-vibration mode in the simulator, built from the measured correlation of these vehicles;
  - each step with its own criteria.
- Also printed: q per vehicle, its median and range, and the share of vehicles with q outside [0.5, 2] (a factor of 2 in variance).
