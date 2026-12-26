# G1c criteria: E1g's gust measurement at real vibration levels, E1g flying

Committed with the code before any G1c flight. This is step 2 of the user's order of 2026-11-14 ("làm đi", after RV1c and the pilot on the pilot seed), with points (a)–(c) of that message.

## Why

- RV1–RV1c measured the per-sample accelerometer noise of real Pixhawk 4 vehicles. For **healthy** vehicles (PX4's own vibration rules) it is 0.01–2.16 m/s², median 1.17. The core levels are now **0.15, 0.85 and 2.2 m/s²** (user).
- E1a / G1b passed at 0.15 and 0.85 m/s² with **E0 flying**. Pilot flights at 2.2 m/s² on the pilot seeds 92101–92102 (development, disclosed below) showed two things:
  1. **With E0 flying,** E0, which is not told its noise, mis-estimates the air velocity by up to 12 m/s. The vehicle then wanders 1.6–4 m/s, four to ten times the gust, and the gust reading is 1.6–4.9× high. A real PX4 vehicle at that noise flies steadily, so this set-up is not realistic.
  2. **With E1g flying,** the vehicle's own motion is 0.4–1.0 m/s and the readings centre on 1 (0.52–1.76), but they scatter widely from flight to flight.

## What changes (a, b of the user's approval)

- **(a) E1g flies the vehicle** (main `e1g`, `opt.env.main`; G3 code). E0 is a passive member. That is the system of the paper.
- **(b) The lag-1 statistic.** σ_i² = C_1 replaces 2C_1 − C_2 (`e1g_gust`, `g.est = 'lag1'`).
  - The white noise of the GNSS velocity and of the block-averaged accelerometer still has no lag-1 covariance.
  - Dropping the extrapolation roughly halves the scatter, because 2C_1 − C_2 carries about five times the noise variance of C_1.
  - The cost is a bias low by 1 − ρ(0.2 s): about 1–2 % at the gust time scales flown (L/V of about 10 s), not corrected.
  - Unit test (`tests/test_e1g.m`, synthetic, vibration 0.85): lag-1 0.458, lag-1/2 0.465, truth 0.467.
- Everything else in E1g is as in E1a:
  - the drag scale is from calibration and held;
  - the noise-aware R;
  - the online gust model.
- **(c) Fairness for G3**, recorded for G3's re-specification and not tested here: E0, kdall and khgm will be given the vehicle's measured accelerometer noise, as PX4 users tune EKF2_ACC_NOISE.

## Flights (`g1c_cells`, `g1c_jobs`)

- **Core** (63 cells): 7 turbulent winds × path speed 3, 5, 8 m/s × vibration `vp015`, `vp085`, `vp220`.
- **Robust** (21 cells): 5 m/s, the 7 winds, vibration `vp085`, × `sh08` (truth drag law with a linear share), `dp15`, `dm15` (calibration off by +15 % / −15 %). Models are combined with '+' in `env_run`.
- Bank `{e1g}`, main `e1g`, GNSS velocity logged, GNSS-phase log as G1.
- **New dev seeds 92191–92198** (never flown), 8 per cell: **672 flights**, on the user's MATLAB.

## Rule and decision (`g1c_summary`; G1 / G1b's, unchanged)

- Reading: E1g's own gust intensity at the loss (log row 30; abstention row 31).
- Per cell:
  - median s_true ≥ 0.3 m/s: PASS if the median ratio is in **[0.77, 1.30]**;
  - otherwise: PASS if the median |err| ≤ 0.1 m/s;
  - NOT MEASURABLE at ≥ 50 % abstentions;
  - MISSING or NO READING count as FAIL.
- **PASS (G1c)** if no core cell FAILs and ≤ 20 % of the flown core cells are NOT MEASURABLE. **PASS and ROBUST** if, in addition, no robust cell FAILs. Otherwise **FAIL**.
- References printed (not decision): the G1 statistic from the passive E0's quantities on the same flights; the mean air-velocity error of E1g and of E0 along body x.

A FAIL is reported with hypotheses only.

## Pilot and smoke (disclosed; development, not results)

| pilot seed 92101 / 92102, vp220, 5 m/s | E0 flying: E1g ratio | E1g flying: E1g ratio (lag-1/2 statistic) |
|---|---|---|
| dry05 | 2.73 / 2.01 | 0.71 / 1.54 |
| dry10 | 1.62 / 1.89 | 0.98 / 1.23 |
| light | 1.70 / 4.85 | 0.52 / 1.76 |
| moderate | 2.24 (abst.) / 3.42 | abst. / 1.36 |

One smoke flight (seed 92101, dry05, `sh08+vp085`, E1g flying, lag-1) checks only the plumbing: `G1c_smoke.txt`.

## Limits

- 8 seeds per cell.
- White vibration.
- The gust correlation time stays nominal.
- E0 passive here; the comparison with the competitors is G3.

## Pilot 2 (after this file was committed, before any G1c flight; pilot seeds 92101–92103, not G1c seeds; disclosed)

The user asked to check that the fix works before the MATLAB run ("fix vấn đề đấy chưa thì mới chạy"). E1g flies, vp220, 5 m/s, lag-1 statistic (as committed). Ratio ŝ / s_true:

| wind | seed 92101 | 92102 | 92103 | same seeds with lag-1/2 (pilot 1) |
|---|---|---|---|---|
| dry05 | 1.01 | 1.37 | 0.95 | 0.71, 1.54 |
| dry10 | 1.03 | 1.18 | 0.99 | 0.98, 1.23 |
| light | 0.82 | 1.40 | 1.01 | 0.52, 1.76 |
| moderate | abstained | 1.15 | abstained | abstained, 1.36 |

- The scatter is clearly smaller than with lag-1/2, and the readings centre near 1.
- Seed 92102 has the shortest window (184 s) and reads highest.
- The two moderate abstentions are crosswind seeds (truth V_x about 1.6 m/s < 2), the correct outcome under the rule.
- The vehicle's own motion is 0.4–1.2 m/s.

Nothing in the criteria or the code was changed after this pilot.
