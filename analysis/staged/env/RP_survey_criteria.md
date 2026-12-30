# RP survey: are there enough public Pixhawk 4 logs to test the whole E2 on real flights? (user 2026-12-23, "Khảo sát log PX4")

Written before any log is opened. **Survey only: logs are counted and filtered. No estimator is run, no position error of any filter is read.**
Source: PX4 Flight Review public logs (index `https://cdn.logs.px4.io/dbinfo.json`, 2026-12-23, 505638 logs; uploads are "publicly available under CC-BY PX4 license", `https://review.px4.io/upload`).
The user has no vehicle. The Matrice 100 set (`RL.md`) is logged at 10 Hz and cannot run E2. These logs have the platform's sensors (Pixhawk 4) at about 200 Hz.

## 1. Candidates and split
- Index fields: `sys_hw` PX4_FMU_V5, `mav_type` Quadrotor, estimator EKF2, at least one GNSS mode (nav_state 2-5), duration >= 300 s, airframe name without HIL / SIH / SIMUL and autostart id not 1001 / 1100-1102, `vehicle_uuid` present.
- The 150 Pixhawk 4 logs of stage P1 are left out (`P1_rules.md` R5; the sample is rebuilt from the index up to 2026-10-31, 6702 logs, seed 92101).
- **Split by vehicle, before any log is opened (rule R4):** SHA-256 of `rp1:<uuid>`, first byte even = dev, odd = test. A vehicle is never in both.
- Sample: `random.Random(92102)`, 60 dev and 60 test vehicles among those with at least 2 candidate logs, 2 random logs each = 240 logs. A log above 300 MB is skipped and counted. Logs are deleted after parsing.

## 2. A usable flight (all of U0-U6, in one window of the log)
| rule | content | why |
|---|---|---|
| U0 | the file parses; topics for IMU, GNSS, attitude, velocity, landed state, barometer, magnetometer present | E2's inputs |
| U1 | window: in the air, GNSS fix >= 3D, eph <= 2.0 m, no GNSS gap > 1 s, length >= 240 s | 180 s to learn, 60 s after the cut; the truth is small against 10 m |
| U2 | GNSS rate >= 4 Hz in the window | the filter's GNSS updates |
| U3 | IMU (`sensor_combined`) median rate >= 190 Hz in the window, no gap > 0.1 s, at most 1 % of samples missing | E2 runs at 200 Hz |
| U4 | ground speed >= 3 m/s during at least 60 s of the window | the drag cannot be separated from the wind in hover |
| U5 | no accelerometer clipping in the air (not evaluable = kept, counted) | rule H2 of RV1b (healthy vehicle) |
| U6 | GNSS position agrees with its own velocity: largest step mismatch <= 3 m | no jump in the truth |

All numbers above are CHECK values. They are not changed after the counts are seen; if a rule removes most logs, the report says which.

## 3. Verdict
p = share of sampled vehicles with at least one usable flight; N = number of vehicles with >= 2 candidate logs in the index.
- **ENOUGH:** N x (lower end of the 95 % Wilson interval of p) >= 80 vehicles, i.e. about 40 in the test half (the unit of the later bootstrap is the vehicle), and usable vehicles in both halves of the sample.
- **NOT ENOUGH:** otherwise. Then the paper keeps the Matrice 100 result and states the limit.

## 4. Reported, not judged
Counts per rule; window lengths (240 / 300 / 420 / 600 s); speeds; share of usable vehicles with both logs usable (drag from the other flight). For DEV vehicles only: a least-squares fit of a constant wind, a linear drag and
an accelerometer offset over the window (size of the wind, share of variance explained): a first look whether drag and wind are visible. It selects nothing.
Published per log: `log_id`, the counts and these numbers. No coordinates, no descriptions, no names.

Code: `experiments/rp/rp_survey.py` (`--selftest`). A later test of E2 on these logs needs its own criteria and the user's go-ahead.
