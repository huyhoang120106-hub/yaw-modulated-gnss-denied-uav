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

## Khaghani & Skaloud, Robotics and Autonomous Systems 106 (2018) 152–164 (read in full, 2026-11-12)

*Assessment of VDM-based autonomous navigation of a UAV under operational conditions*, doi 10.1016/j.robot.2018.05.007. PDF supplied by the user (not in git).

**Method (what kdall follows):**
- EKF with the full vehicle dynamic model (fixed-wing, fed by the autopilot's control inputs) as the process model; IMU, GNSS and barometer are observations.
- **26 aerodynamic parameters are filter states, "modeled as constant parameters with initial uncertainties"**: no process noise, estimated from the start of the flight, no positivity bound stated. Initial parameter error 10 % (1σ).
- **Wind: a 3-axis random walk; no gust model.** The paper says that for gustier conditions the wind process noise can be raised, at the price of a larger navigation uncertainty during the outage.
- IMU errors: random walks (bias and long Gauss–Markov lumped).

**Evaluation:**
- Monte Carlo, 100 runs: **the same trajectory and the same real wind series in every run**; only sensor errors, initial values and parameter errors change. The flight is simulated through waypoints and the filter is passive.
- Real flight: a custom fixed-wing (2.5 kg, Pixhawk) flown by its autopilot with GNSS; **the outage is cut in post-processing** (100 s GNSS, then 3 min without). The filter does not fly the vehicle in either case: both are replay evaluations in our sense (ENV-D).
- Results: 3-min outage, maximum position RMS 38 m (simulation, INS 681 m) and maximum error 53 m (real flight, INS about 2 km by the 39× ratio). Filter 1σ close to the empirical RMS (simulation).

**What they report about the parameters:**
- Individual parameter errors level off at 5–6 %; strong correlations inside groups of parameters, so groups rather than single parameters are estimated.
- Real flight: the filter captured only about 40 % of the parameter error (against more than 80 % of the IMU errors).
- No report of a parameter drifting far from its true value. Their platform is a fixed-wing in stable cruise: air speed high against the turbulence intensity.

**Cost:** 2.68× an INS/GNSS filter with parameter estimation, 1.69× without.

**Consequences for our work:**
1. kdall's design matches theirs: parameter states constant, free from the start, no positivity. kdall's take-off failure (ENV-E) is therefore not a deviation from the published method. A kdall+ with a positivity bound and a delayed start is an engineering improvement **we** add, to be disclosed as such.
2. Their evaluation is replay with one trajectory and one wind series. The replay bias (ENV-D, ENV1d) and the turbulence dependence of the learnt scale (ENV1b/c, ENV-F) are outside what they tested.
3. A multirotor at 5 m/s has a turbulence-to-air-speed ratio several times a fixed-wing's in cruise. If the absorption of turbulence by the drag scale (ENV-F) is confirmed, this is a gap specific to multirotors that the VDM papers could not see.

## Crocoll, dissertation KIT 2015 (read, chapter 6; open access, publikationen.bibliothek.kit.edu/1000047229), 2026-11-15

*Robuste Navigation für Quadrokopter* (referee G. F. Trommer). It is the source of Crocoll & Trommer 2014 ("Quadrotor Inertial Navigation Aided by a Vehicle Dynamics Model with In-Flight Parameter Estimation", KIT 1000045391). **This is the quadrotor VDM, the right competitor for a multirotor** (user, 2026-11-15: the fixed-wing VDM of Khaghani & Skaloud is not comparable to a quadrotor).

**Model (§6.3, eq. 6.56–6.58).**
- Translational model only: §6.3.1.2 found that the rotational model "brings no notable benefit".
- Specific force = Σ motor forces m_i ω_m,i² − k_f |v| v. The drag is **quadratic**, with k_f (inverse mass × ½ C_D A ρ) per body axis (k_f1, k_f2, k_f3) interpolated by the flow direction (eq. 6.58).
- Fused with the INS by the "Unified Model" (§6.2). The propagation and the pseudo-measurement are combined (§6.2.2); in effect this is drag-model fusion inside the EKF.

**In-flight parameter estimation (§6.4).**
- *External* estimation: separate constrained Kalman filters, with k_f ≥ 0 enforced because negative k_f was observed with ordinary KFs, and with low-pass (IIR) filtering of the accelerometer "to account for unmodelled vibrations". Its best use: run the navigation filter without model aiding as long as the aiding sensors are there.
- *Internal* estimation: the parameters are **constant states (k̇_f = 0)** in the navigation filter, estimated **throughout** the flight.
- Reduced models:
  - "vertical motor forces" (7 parameters);
  - **"horizontal drag model"**: states p, v_b, q, b_ω, **k_fx, k_fy** only, needing **no motor-speed measurement**.
- Experiments (§6.4.2, 8 indoor flights; 3 outdoor GPS flights): all online methods were at least as good as offline identification. The internal ones were better than the external, and **the reduced models, the horizontal drag model in particular, were the best**. 30–40 s of aided flight with manoeuvres (velocity along body x and y) is enough for observability; with GPS, about 60 s.

**Wind (§6.5).**
- The drag uses the air velocity v_a = v − v_w.
- Wind model **"static + decaying"**: a static part with little or no process noise, plus a first-order Gauss–Markov gust part. It was chosen over pure random walk or pure GM in 100 Monte Carlo runs with recorded wind.
- "The process noise of the wind should be adapted at least roughly to the prevailing wind conditions; an adaptive estimation could be realised."
- In the wind flights, the initial parameters come from earlier flights with **±30 % (3σ) uncertainty**, and the parameter estimation stays active.

**Consequences for the competitor (2D and 3D).**
- Crocoll's recommended variant, the horizontal drag model, **needs no rotor speeds**. It can be implemented faithfully in 2D, and it is also the variant to use in 3D.
- What "as the source" means for the competitor:
  - quadratic drag k_fx, k_fy as constant states, starting from an earlier-flight value with 10 % 1σ, estimated throughout, no bound (the internal method states none);
  - wind static + GM, with E0's static random walk plus GM gust state;
  - IMU noise from the specification;
  - manoeuvres in the aided phase (the figure-eight).
- Remaining differences, to be disclosed:
  - k_f per axis instead of the direction interpolation of eq. 6.58 (identical for flow along an axis);
  - the Unified Model is replaced by E0's drag fusion. That is the same information, but not the same algebra.
- "Adapting the wind process noise to the conditions" is named by Crocoll as possible future work. E1g's measured gust model is exactly that.
