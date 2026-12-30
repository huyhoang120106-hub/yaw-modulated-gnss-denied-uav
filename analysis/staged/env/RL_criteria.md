# RL: E2 on real flight data (DJI Matrice 100; user 2026-12-22, "Kiểm dữ liệu bay thật")

Data: Rodrigues et al., Scientific Data 8:155 (2021), doi 10.1038/s41597-021-00930-x; files doi 10.1184/R1/12683453, CC BY 4.0. 209 flights, 18 days, one field near Pittsburgh.
On board: 3DM-GX5-45 GNSS/INS (IMU + fused navigation, recorded at 10 Hz), FT205 ultrasonic anemometer (10 Hz). The raw files are not committed (150 MB, public).

## 1. Split (written before any flight file was opened)
By day, `experiments/rl/m100_split.py`, `data/m100_flights.csv`: dev 9 days, test 9 days. Test-day flights are not opened, plotted or summarised before Section 3 is committed.

## 2. RL-0: feasibility, dev days only (no pass / fail claim about E2)
Questions: (a) does the raw IMU topic hold specific force with gravity, at what rate, and is it independent of the GNSS-aided filter; (b) does the navigation velocity agree with the
derivative of position; (c) what the anemometer measures (frame, bias near the rotors) and whether a ground-frame reference wind can be formed; (d) can the drag be calibrated from the flight itself;
(e) how long are the usable cruise parts, and which lags of the wind law they support.
Outcome: either Section 3 (claims, metrics, thresholds, test days) or "the data cannot answer it", with the reason.

Findings (dev days, 85 of 87 flights have a raw file; 2026-12-22):
- (a) `/imu/data` holds raw specific force with gravity (|f| 9.81 at rest) and body rates at 10 Hz. Axes: logged frame = (y, x, -z) of FRD / NED, found by testing the axis permutations: residual of
  R f + g against the derivative of the navigation velocity 0.1 m/s^2, every other choice >= 0.4. No time offset.
- (b) navigation velocity = derivative of position to about 0.1 m/s.
- (c) the anemometer angle is a compass angle; its own error is 1.5-7 m/s in fast legs (the data paper reports a magnitude bias), so it is NOT the reference. Flight-mean wind from drag against the
  anemometer: correlation 0.83 (N), 0.86 (E), whole-flight fit.
- (d) k m = 0.76 kg/s over 72 flights (0-500 g, one 750 g); fitted only from the short part before a cut, k is poorly known and the bound is several times too small at 20-60 s. The drag and mounting bias are
  therefore taken from the airframe (median of the dev flights), as a user who has flown the drone before would.
- (e) 60-130 s before a cut: lags 1-60 s only, so the slow part of the law (q) is poorly seen. Strapdown at 10 Hz drifts (median 66 m in 30 s), so the full v5 filter cannot be replayed on this log.

**What RL can and cannot show.** It tests the core idea on real flights: wind law learned from the drone's own observed wind before the cut -> size of the position error after it. It does not test the full
E2 v5 filter, IAE, VB or the PX4 filter, a 10 m stop, or long outages.

## 3. RL-1: claims on the test days (committed before any test-day flight is opened)
Code `experiments/rl/m100_eval.py` (tests `test_m100_eval.py`: law = `estimator/e2_wind_law.m`, no logged horizontal velocity or attitude used after the cut, planted failures). Frozen dev values
`analysis/diag_rl/m100_cal_dev.json` (drag, bias, dev law, scales). Data: all route-R flights of the 9 test days with >= 90 s above 10 m and no gap > 0.5 s; cuts every 20 s from 60 s after 10 m height;
errors at 10, 20, 30, 60 s. **Main horizon 30 s.** 90 % intervals: bootstrap over days (cuts of a flight overlap).

- **P1 (it knows today's wind):** Spearman correlation between E2's own predicted sigma and the real error: lower bound > 0.2. (Dev: 0.47 [0.28, 0.54].)
- **P2 (honest, no tuning):** the real error inside E2's own 95 % ellipse in >= 80 % of cuts, and median NEES/2 in [0.35, 1.40] (0.69 is ideal, factor 2). (Dev: 84 %, 0.93.)
- **P3 (against a fixed wind setting):** mean log score of the own law minus that of a fixed random walk with PX4's default density 0.05 (not PX4's filter): lower bound > 0. (Dev: 54 [33, 77].)
- **RL-1 PASS = P1, P2 and P3 at 30 s.** Thresholds were set after the dev numbers above and before any test number.
- **P4 (reported, not gating):** own law against one fixed law tuned on the dev days, each with one dev scale. (Dev, in-sample: 0.16 [0.01, 0.35].) Also reported: the plain standard deviation of the last 60 s of observed wind
  as a predictor, which on dev is as good as the law (rho 0.47); if it is as good on test, the report says so.
- FAIL: hypotheses only, no re-tuning, the test days are spent.
