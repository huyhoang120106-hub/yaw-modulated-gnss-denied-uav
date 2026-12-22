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

## 3. RL-1: claims on the test days
To be written and committed after RL-0, before any test-day flight is opened.
