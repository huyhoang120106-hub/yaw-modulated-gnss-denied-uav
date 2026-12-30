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
