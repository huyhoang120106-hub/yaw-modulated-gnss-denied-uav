# Literature check (2026-11-09): which published algorithms compete with E0-kd, and is it new?

How far each source was checked is marked: **read** (full text read), **abstract** (abstract or conclusion read) or **snippet** (search result only; to be read before citing).

## Families

| family | representative work | what it does | relation to ours |
|---|---|---|---|
| Rotor-drag velocity estimation, fixed drag, still air | Abeywardena et al., IEEE RAM 20(4) 2013 (**read**, arXiv 1509.03388); Leishman et al., IEEE CSM 2014 (snippet) | 6-state EKF (roll, pitch, gyro biases, body velocity). The drag coefficient is calibrated offline (k1 = 0.57 for the AR.Drone) and assumed constant. There is no wind model. Validated in a 6 × 4 × 3 m Vicon room. The authors list online estimation of the drag coefficient as future work. | Our **A2**. It fails in wind (ENV1: ours 4–16× its D_50). |
| Drag fusion with wind states, fixed coefficients | PX4 EKF2 (EKF2_BCOEF_X/Y, EKF2_MCOEF; docs), ArduPilot EKF3 | The industrial standard. Drag specific force is fused to estimate wind. The coefficients are user-tuned constants. No peer-reviewed dead-reckoning evaluation was found. | Our **A1** (E0-std is this structure). ENV1: ours extends D_50 by 16–63 % in measured wind. |
| **Vehicle-dynamic-model (VDM) navigation with in-flight parameter estimation** | Khaghani & Skaloud, ISPRS Archives XL-3/W4 2016 (**read**) and NAVIGATION 2016; Crocoll & Trommer (KIT), quadrotor "Inertial Navigation Aided by a Vehicle Dynamics Model with In-Flight Parameter Estimation" ~2014, dissertation 2015 (snippet); Mueller et al. 2016, quadrotor with drag coefficients and wind in the state (snippet); "3D dynamic-model-aided navigation of multirotor UAVs" ~2019 (snippet) | The full dynamic model, fed by the control inputs, is the process model. Model parameters (incl. drag coefficients) and wind are filter states, estimated **throughout the flight, including the outage**. Khaghani & Skaloud (fixed-wing, Monte Carlo with real wind data): 5-min outage RMS position error 11.7 km (INS) against < 110 m (VDM); the parameters are "calibrated in flight … even if GNSS signal reception is not available". | **Closest prior art.** Online drag / parameter estimation during GNSS outage is **not new**. They need control inputs (rotor speeds), so the model is richer. They did not report a safe-distance statistic or the parameter behaviour we found. |
| Online system identification | Böhm, Scheiber, Weiss, RSS 2021 (**read**) | Mass, inertia, thrust and drag-moment coefficients, with a pose sensor (GNSS / VIO) and rotor speeds. | Not GNSS-denied navigation; not a baseline. |
| Learned inertial odometry | Cioffi et al., IEEE RA-L 2023 (abstract): EKF + learned displacement, beats TLIO by 54 % in drone racing; TLIO (pedestrian); DIDO (needs rotor speeds) | IMU-only, learned. | A possible modern baseline (PLAN_ENV Abl-3). It needs training data, and its racing setting differs. Add it only if it can be reproduced faithfully. |
| Model-aided or IMM variants | Semi-aerodynamic invariant KF (arXiv 2310.01844), IMM INS / drag-model filters, drag-model + LiDAR (snippets) | Combine drag models in different filter structures. | Related work only. |

## What is (and is not) new in ours

- **Not new:** estimating the drag coefficient (or a scale on it) and the wind online during a GNSS outage. The VDM and model-aided navigation literature does this.
- **Possibly new, to be shown:**
  1. **Timing.** The drag scale is held (Schmidt consider) while GNSS is available, so it cannot absorb wind error. It is released only at loss detection. The VDM works estimate it throughout.
  2. **Mechanism.** The released scale does not identify the drag. It settles 1.4–1.8× high and acts as a biased-high damping gain. That explains why it helps (D_ε for small ε) and why it hurts at long range (deviation ≫ ε).
  3. **A statistical safe-distance envelope** in measured wind (MoTUS, WFIP2), with a fair shared-data benchmark against PX4-style, Leishman / Abeywardena and hold-wind. No such envelope was found in the papers checked.
- **Needed so the claim survives review:** a **VDM-style baseline** in which the drag scale (and the wind) is estimated throughout the flight, not only after the loss. If ours beats it, the timing is a contribution. If not, the claim reduces to the envelope and the mechanism.

## To read before citing

- Leishman 2014 (IEEE CSM).
- Crocoll & Trommer 2014 / dissertation 2015 (KIT repository 1000045391, 1000047229).
- Khaghani & Skaloud NAVIGATION 2016 and the 2019 multirotor paper.
- Mueller et al. 2016.
- Svacha et al. RA-L 2019.
- Cioffi et al. RA-L 2023 (full text).
- PX4 EKF2 drag-fusion source.
