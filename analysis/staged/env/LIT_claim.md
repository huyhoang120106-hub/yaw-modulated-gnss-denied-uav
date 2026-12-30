# What can the paper claim as new after SS? Focused look, 2026-12-30
User: "the phai xu ly sao" (what is new, how to settle it). About 30 queries in OpenAlex (titles and abstracts) and a web search, abstracts only. **Not a systematic review; full texts still to be read before the claim is printed.**

## Proposed claim (not decided by the user)
**When must a drone stop after it loses GNSS without a camera? A stop rule calibrated on recorded flights of some real drones holds on real drones it has never seen; the same rule calibrated in simulation does not.**
Evidence already in hand, no new run:
- Scale from simulation, +-10 m: E2 13.4 % lost, the others 14.0-22.0 %, where 5 % was meant (`RF.md`).
- Scale from 103 real drones, tried once on 115 others, +-10 m: E2 4.3 % lost, limit 5.1 %: SAFE (`RF.md` F4; pre-registered as a side result, `RF_criteria.md` Section 14).
- 600 segments of measured wind in 3D simulation, E2 ahead of four published filters (`S8.md`); error at 40 s on 115 real drones 19-53 % smaller (`RF.md`).
- What limits the drone: tilt drift and wind (`analysis/diag_rf/CAUSE.md`, development half, exploratory).

Limits that go with it: +-25 m NOT SAFE by one flight; mean safe time 9.7 s only; ahead of IAE and VB by 3 % there, 1.4 % behind the constant law; F2 of RF NOT CONFIRMED (own bound 78 %, 80 % needed): this is the reason for the calibration, and is printed as such; recorded flights, replayed, whose autopilots still had GNSS; learning the wind is a simulation result.

## Nearest work
| Work | Has | Does not have (from the abstract) |
|---|---|---|
| Yoon et al. 2019, IFAC, 10.1016/j.ifacol.2019.11.280 ("escape time") | **the same question**: time within which the error stays tolerable with high probability; a lower bound | real flights; wind; a check that the bound holds |
| Mueller, Crocoll, Trommer 2016, ION ITM, 10.33012/2016.13466 | quadrotor, wind and model aiding in GPS outages, outdoor flights | stop rule, many vehicles |
| "Enhanced Model-Based Dead Reckoning via Disturbance Estimation" 2026, Trans. KIEE, 10.5370/kiee.2026.75.10.2583 | multirotor, disturbance estimated before the outage and used in it | real flights (simulation only), stop rule |
| Adaptive confidence scheduling, ASCC 2026, 10.1109/ascc70886.2026.11702277 | learned velocity with covariance in an EKF, real DJI M350, 70 s outage | many vehicles, stop rule |
| Ko et al. 2019 / 2022, IEEE Access, 10.1109/access.2019.2955756, 10.1109/access.2022.3180769 | dynamic-model-aided multirotor navigation, experiments | wind law, many vehicles, stop rule |
| GateIO 2026, Zenodo, 10.5281/zenodo.22853977 (not peer reviewed) | whole flights held out | uncertainty; five flights of one platform |
Calibrating a bound on data (conformal prediction, integrity overbounding) is known in general; nothing found that does it for a drone's dead reckoning across vehicles.

**So the paper may not say** "first to ask how long a drone can fly without GNSS" (Yoon 2019 asked). **It may say, if the full texts agree:** first check on many real drones that a stop rule keeps its promise, and first evidence that calibrating it in simulation does not.

## Yoon et al. 2019, full text read (arXiv v1, 8 pages, 2026-12-30)
- **Problem:** GPS spoofing. A chi-square CUSUM test finds the attack, the filter drops GPS and runs on the IMU alone; "escape time" = the time in which the error stays in a tolerable region with a chosen probability, computed from the filter's covariance (Algorithm 1), with a closed lower bound (Theorem 4.3).
- **Shown on:** one 2D double-integrator simulation, step 0.01 s, white Gaussian noise that the filter knows exactly, 10 sample paths; threshold 2, 99 %: 290 steps (2.9 s), lower bound 257. No wind, no drag, no sensor bias, no attitude, no recorded flight.
- **What it takes for granted and we tested:** that the filter's covariance is right. In its simulation the filter's model is the simulated one, so it must be. On 115 real drones E2's own 95 % bound held 78 %, and no filter reached 95 % (`RF.md`).
- Later works of the same group that use escape time: 10.1109/cdc42340.2020.9304304, 10.1007/978-3-031-39767-7_7, 10.2514/6.2021-2463 (abstracts of the first and the third: control and path planning, no real flight mentioned; no abstract found for the second). 20 works cite it in OpenAlex; by title none checks the time on recorded flights.
- **Must be cited** as the origin of the question; use its word ("escape time") beside "safe time".

## Learned inertial odometry for quadrotors, found 2026-12-30 (abstracts only)
- AirIO, IEEE RA-L 2025, doi 10.1109/LRA.2025.3581130, arXiv 2501.15659: IMU only, network + EKF with its own uncertainty, says it generalises to unseen data. AI-IO, ICRA 2026, doi 10.1109/ICRA57385.2026.11697557: IMU + rotor speed, transformer + EKF.
- Not compared with ours. A reviewer will ask. To read in full before writing: length of the sequences, wind, whether their uncertainty was checked on other vehicles, whether code and weights are public.

## Own bound used as it is (development half, exploratory, `../../diag_rf/gap/own_bound_asis.py`)
At +-10 m the filters that trust their own 95 % bound pass the tolerance before stopping in 9.8 % (PX4, heading) to 28.9 % (IAE) of the outages, E2 18.5 %, Crocoll 21.3 %, VB 25.4 %. Scaled on real drones: 4.0 to 4.6 % on 115 other vehicles for E2, IAE, VB and Crocoll, PX4 6.5 % (`RF.md` F4), at the price of stopping earlier.
At equal safety E2 is only 3 to 4.5 % ahead of IAE, VB and Crocoll: "our filter is better" is a weak claim, "no filter's own bound can be trusted on real drones, and this repairs any of them" is the stronger one.

## Speed sensors on drones: how much is published (user's question, 2026-12-30; OpenAlex, words in title or abstract, 2010 on)
- "Radar(-)inertial odometry": 83 works, e.g. Doer and Trommer 2020 (10.1109/MFI49285.2020.9235254, 179 citations), 4D iRIOM RA-L 2023 (10.1109/LRA.2023.3266669). On aerial vehicles: IEEE Sensors J. 2022 (10.1109/JSEN.2022.3229421), ICRA 2025 (10.1109/ICRA55743.2025.11128496).
- Optical flow with GNSS-denied or outage on drones: 119 works. It needs a camera: outside this topic.
- Radar with wind and dead reckoning or inertial (8 hits), radar with drag or aerodynamic model (8 hits), on drones: by title none joins a speed radar with a wind or drag model to bridge radar gaps. Titles only; not a proof that nobody did it.
- Reading: a speed sensor alone is no contribution. The open part (bridging its gaps) rests on learning the wind, which gave no gain on real recordings (`SS.md`), and there is no such data at hand.

## What published work uses when a drone has no GNSS (user's question, 2026-12-30; OpenAlex, words in title or abstract, 2010 on; the groups overlap)
All 2579: camera 1487 (58 %), lidar or laser 375, UWB or beacons 207, radar 99, vehicle or aerodynamic model 78 (3 %, ours), signals of opportunity 38, magnetic map 23; "wind" in 84.
Review: Satellite Navigation 2025, 10.1186/s43020-025-00162-z (abstract): vision is named the most effective, no single sensor is enough.

## Three papers for the user to read before deciding on the main claim (2026-12-30)
User: "t nghĩ t cần đọc thêm mấy bài theo hướng này trước khi đưa ra qdinh, tầm 2-3 bài". The decision waits for the user. Yoon et al. 2019 is already in their hands.
1. **Luo et al., Sample-efficient safety assurances using conformal prediction, IJRR 43(9) 1409-1424, 10.1177/02783649231221580, arXiv 2109.14082** (key passages of the full text read). An alarm threshold set on few recorded cases, with a promised rate of missed alarms; car warnings and a robot gripper.
   For us: **the calibration method is known**, and they already write that data pairs from the real system are needed when the simulator is not trusted. Open there: a drone without GNSS, dead reckoning, vehicles never seen. Their promise needs exchangeable data.
2. **Cucci, Voirol, Khaghani, Guerrier, On Performance Evaluation of Inertial Navigation Systems: The Case of Stochastic Calibration, IEEE TIM 72, 2023, 10.1109/TIM.2023.3267360** (**abstract only**, no free copy could be fetched). Monte Carlo framework for comparing navigation set-ups.
   For us: the abstract says real experiments are costly and typically too few to estimate "the correctness of the estimated uncertainty", so it simulates. We have more than 200 real vehicles for that check, and a scale from simulation did not hold on them.
3. **Qiu et al., AirIO, IEEE RA-L 2025, 10.1109/LRA.2025.3581130, arXiv 2501.15659** (key passages of the full text read). Learned velocity from the IMU, with an EKF. Blackbird: mean ATE 0.40 m on paths seen in training, 1.31 m on paths not seen (Table I, EKF). Indoor motion-capture room for Blackbird; the words wind and outdoor do not occur.
   For us: the rival to answer if the claim stays "E2 drifts least". It has a learned uncertainty; in the passages read there is no check that it holds, and "unseen" means new paths, not new drones.
