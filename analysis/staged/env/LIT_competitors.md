# Literature check (2026-11-09): which published algorithms compete with E0-kd, and is it new?

How far each source was checked is marked: **read** (full text read), **abstract** (abstract or conclusion read) or **snippet** (search result only; to be read before citing).

## Families

| family | representative work | what it does | relation to ours |
|---|---|---|---|
| Rotor-drag velocity estimation, fixed drag, still air | Abeywardena et al., IEEE RAM 20(4) 2013 (**read**, arXiv 1509.03388); Leishman et al., IEEE CSM 2014 (snippet) | 6-state EKF (roll, pitch, gyro biases, body velocity). The drag coefficient is calibrated offline (k1 = 0.57 for the AR.Drone) and assumed constant. There is no wind model. Validated in a 6 × 4 × 3 m Vicon room. The authors list online estimation of the drag coefficient as future work. | Our **A2**. It fails in wind (ENV1: ours 4–16× its D_50). |
| Drag fusion with wind states, fixed coefficients | PX4 EKF2 (EKF2_BCOEF_X/Y, EKF2_MCOEF; docs), ArduPilot EKF3 | The industrial standard. Drag specific force is fused to estimate wind. The coefficients are user-tuned constants. No peer-reviewed dead-reckoning evaluation was found. | Our **A1** (E0-std is this structure). ENV1: ours extends D_50 by 16–63 % in measured wind. |
| **Vehicle-dynamic-model (VDM) navigation with in-flight parameter estimation** | Khaghani & Skaloud, ISPRS Archives XL-3/W4 2016 (**read**) and NAVIGATION 2016; Crocoll & Trommer (KIT), quadrotor "Inertial Navigation Aided by a Vehicle Dynamics Model with In-Flight Parameter Estimation" ~2014, dissertation 2015 (snippet); Mueller et al. 2016, quadrotor with drag coefficients and wind in the state (snippet); "3D dynamic-model-aided navigation of multirotor UAVs" ~2019 (snippet) | The full dynamic model, fed by the control inputs, is the process model. Model parameters (incl. drag coefficients) and wind are filter states, estimated **throughout the flight, including the outage**. Khaghani & Skaloud (fixed-wing, Monte Carlo with real wind data): 5-min outage RMS position error 11.7 km (INS) against < 110 m (VDM); the parameters are "calibrated in flight … even if GNSS signal reception is not available". | **Closest prior art.** Online drag / parameter estimation during GNSS outage is **not new**. They need control inputs (fixed wing: throttle and control-surface deflections, NAVIGATION 2016 eq. 8; rotor speeds in the quadrotor works), so the model is richer. They did not report a safe-distance statistic or the parameter behaviour we found. |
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

*Modellbasierte Quadrokopter-Navigation mit Laserstützung* (referee G. F. Trommer; title corrected 2026-11-30 from the PDF's title page, it was given wrongly as "Robuste Navigation für Quadrokopter"). It is the source of Crocoll & Trommer 2014 ("Quadrotor Inertial Navigation Aided by a Vehicle Dynamics Model with In-Flight Parameter Estimation", KIT 1000045391). **This is the quadrotor VDM, the right competitor for a multirotor** (user, 2026-11-15: the fixed-wing VDM of Khaghani & Skaloud is not comparable to a quadrotor).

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

## Two more competitors: classic adaptive (noise-learning) Kalman filters (read, 2026-11-15)

**Why these two.** G3d's ablation shows that most of E1g's gain comes from noise awareness: the filter measures its own accelerometer white noise and raises the drag-fusion R (×1.1–6.9), whereas the gust model adds little. A reviewer's first question will therefore be whether this is just a standard adaptive Kalman filter. The two standard families are:
- covariance matching / maximum likelihood on the innovations, the navigation classic;
- Bayesian (variational) noise estimation, the modern standard.

Both are add-on blocks on a conventional EKF, which is exactly how their sources present them. Each therefore runs on E0-std, with E0's drag and wind model and nothing of E1g's (no calibration fit, no gust statistic, no Δacc noise measure). The key difference to test is this:
- E1g measures the noise from the raw sensor, (Δacc)²/2, which is blind to model error.
- IAE and VB learn it from the innovations, which also contain the wind and drag model error.

### C1: innovation-based adaptive estimation (IAE)

**Sources.**
- Mohamed & Schwarz, "Adaptive Kalman filtering for INS/GPS", J. Geodesy 73(4) (1999) 193–203, doi 10.1007/s001900050236 (abstract).
- **Full development read** in Mohamed's dissertation, Univ. Calgary 1999, UCGE 20127 (ucalgary.ca/engo_webdocs/KPS/99.20127.AMohamed.pdf), ch. 4–5 and 9.

**Algorithm (thesis §4.2).** The innovation covariance is the window mean Ĉ_ν = (1/N) Σ_{j=k−N+1..k} ν_j ν_jᵀ (eq. 4.15).
- R-only: R̂ = Ĉ_ν − H P⁻ Hᵀ (4.16). The numerically stable residual form is R̂ = Ĉ_r + H P⁺ Hᵀ, with r_k = z − H x̂⁺ (4.24).
- Q-only: Q̂ = Ĉ_Δx + P⁺ − Φ P⁺_{k−1} Φᵀ (4.34), with Δx = x̂⁺ − x̂⁻. The simplified form is Q̂ ≈ Ĉ_Δx (4.35).
- The thesis investigates diagonal and full matrices.

**Author's settings and conclusions (§5.2.3, ch. 9).**
- N must exceed the number of adapted variances, otherwise the filter diverges. A much larger N turns the filter back into a conventional KF.
- N = 20 epochs suited their 15-state filter.
- "It is safe to always use Q-only adaptation." R + Q together is numerically unstable with the full Q formula.
- R-only and Q-only perform alike in benign dynamics; Q-only is better in high dynamics.
- IAE is preferred over MMAE because it adds about 5 % of the computing time.

**Faithful 2D implementation (proposal).**
- Two variants, both from the source: R-only on the accelerometer drag-fusion R (residual form 4.24, diagonal), and Q-only (4.35, diagonal).
- The competitor's score is the **better of the two** on the same flights. This favours the competitor, so it is conservative for us.
- N follows the author's rule: just above the number of adapted variances, scaled as 20/15. Sensitivity at the author's other tested values (1 and 100 epochs) is reported, not chosen after seeing.

### C2: variational Bayesian adaptive Kalman filter (VB-AKF)

**Sources (read).**
- Särkkä & Nummenmaa, "Recursive noise adaptive Kalman filtering by variational Bayesian approximations", IEEE TAC 54(3) (2009) 596–600, doi 10.1109/TAC.2008.2008348; preprint users.aalto.fi/~ssarkka/pub/vb-akf-ieee.pdf.
- Särkkä & Hartikainen, "Variational Bayesian adaptation of noise covariances in non-linear Kalman filtering", arXiv 1302.0681 (2013), the EKF / Gaussian-filter version.

**Algorithm (2009, Algorithm 1).**
- The diagonal measurement noise variances are inverse-gamma (α_i, β_i).
- Predict: the standard KF prediction, plus α⁻ = ρα and β⁻ = ρβ, where ρ ∈ (0, 1] is the forgetting factor (ρ = 1 means stationary).
- Update: α = ½ + α⁻. Then a fixed-point iteration: Σ̂ = diag(β/α), followed by a KF update with Σ̂, then β = β⁻ + ½[(y − H m)_i² + (H P Hᵀ)_ii].
- For the EKF, H is the Jacobian and y − Hm becomes y − h(m) (2013, VB-AEKF).

**Author's settings.**
- 2009 example: ρ = 1 − exp(−4), N = 2 fixed-point iterations ("2 or 3 iterations are enough in practice").
- 2013 example: ρ = 1 − exp(−3), with a full covariance (inverse-Wishart).
- In the 2009 comparison, IMM (a bank of 111 models) tracked slightly better but cost at least 100× the CPU. VB-AKF therefore also stands in for the multiple-model (MMAE / IMM) family.

**Faithful 2D implementation (proposal).**
- Diagonal VB-AKF (2009) on the accelerometer drag-fusion measurement, with the EKF form of 2013.
- ρ = 1 − exp(−4) and N = 2, as in the source; ρ = 1 − exp(−3) is reported as sensitivity.
- The prior mean is the datasheet noise E0 uses.

### Checked and not taken

| candidate | reason |
|---|---|
| Abeywardena et al., IROS 2014, model-aided state estimation amidst wind (read) | Wind states, but the filter is MA-VIF with a **monocular camera** + IMU. Our setting has lost the camera. Its IMU-only predecessor (RAM 2013) is already A2. |
| Lyu et al., Sensors 2019 | Needs LiDAR. |
| Airflow-inertial odometry | Needs an airflow sensor. |
| DIDO 2022; Cioffi et al., RA-L 2023 (learned) | Need rotor speeds and/or training on real flights; cannot be reproduced faithfully in 2D. Revisit in 3D only if reproducible. |
| MMAE / IMM noise banks (Maybeck 1982) | Covered by C2: in Särkkä & Nummenmaa 2009 the IMM matched VB-AKF at ≥ 100× the cost. Mohamed also prefers IAE over MMAE. |
| Sage–Husa (1969) | The same covariance-matching family as C1, with known divergence; C1 is the navigation-specific, better-documented member. |

## Novelty check of the combination (2026-11-17; web searches, snippet level: to be read before citing)

The question checked is whether anyone combines, in one GNSS-denied multirotor navigator, the parts of E1h:
1. the filter's own vibration-noise estimate setting the drag-fusion noise in flight;
2. the gust model (intensity **and** time constant) identified in flight and used as the filter's wind process;
3. an honest, calibrated safe-distance prediction after the loss.

| part | closest found | gap |
|---|---|---|
| 1. vibration-noise awareness in drag fusion | **PX4 EKF2:** EKF2_DRAG_NOISE is a fixed parameter, and an experimental script suggests a value from logs. The PX4 manual's remedy for high vibration is raising the accelerometer noise parameter **by hand** (docs.px4.io, "Using PX4's Navigation Filter (EKF2)"). Adaptive KFs (IAE, VB-AKF) learn R from innovations | none found that sets the drag-fusion noise in flight from the vibration itself, or that treats the vibration as coloured. IAE / VB-AKF are flown as competitors (G3e) |
| 2. gust model identified online | adaptive KF with a mean + turbulence wind state (IEEE, doi 10.1109/…8832809, 2019); a learned covariance scale (GRU) for fixed-wing wind (Drones 10 (2026) 712); Dryden-tested UKF wind estimators (arXiv 2604.00343, 2604.20290); GP drag-model UKF wind estimation for quadcopters (2025) | none found that identifies the Gauss–Markov intensity **and** time constant in flight and uses them as the filter's wind process |
| 3. calibrated safe distance after the loss | conformal regression for GNSS positioning-error intervals in the RAIM literature (Frontiers in Physics 2025 survey); conformal prediction for aerial perception (ION GNSS+ 2026 abstract) | none found that turns a calibrated error bound into a safe distance after a GNSS loss for a drone |

**Reading.**
- No single work combining the three was found. Each part has neighbours, and part 1's idea (more noise when it vibrates) is PX4 practice done by hand.
- The contribution is therefore at the level of the system, plus the measured findings:
  - real vibration is coloured, and per-sample fusion with the right R fails (V3);
  - PX4-style fixed noise collapses under real vibration (×5–11);
  - the honest safe distance has a physical limit (G4b, `g4_spread`);
  - the wind error is hidden by the bias on a straight leg (OHR).
- **To be read in full before any claim:** the 2019 IEEE adaptive wind KF, the 2026 Drones GRU paper, and the PX4 drag-fusion source and tuning script.

## Full reads of the three flagged sources (2026-11-17)

### 1. Qu, Wang & Wu, "Wind Estimation with UAVs Using Improved Adaptive Kalman Filter", CCDC 2019, doi 10.1109/CCDC.2019.8832809

- **Read: full text (2026-12-02, PDF from the user via IEEE Xplore; 6 pages, pp. 3660–3665; not committed).**
- **Measurement (Sec. 2.2):** the wind triangle V_w = V_g − V_a, with V_g "derived by the measurements from GPS" and V_a from "Classical Hydrodynamics Bernoulli equation" (pitot, static pressure, temperature) plus attitude and aerodynamic angles (Fig. 4). Needs GNSS and an air-data sensor at every step.
- **Wind model (Sec. 2.1):** a random-walk constant wind (eqs. 1–3) plus a first-order Dryden turbulence per axis (eqs. 8–12), P_i = e^{−h/T_i}, Q_i = σ_i√(1 − P_i²), T = L/U₀. "For the values of σ and L, we can refer to the empirical formula of the relevant literature": **σ and L are set beforehand, not identified in flight.**
- **Adaptation (Sec. 3):** Sage–Husa form (eqs. 15–19); R through the windowed innovation covariance Ĉ_k = Ĉ_{k−1} + (e_k e_kᵀ − e_{k−N} e_{k−N}ᵀ)/N, K = P H' Ĉ⁻¹ (eqs. 28–29), R̂ = Ĉ − H P H' (eq. 30); Q̂ by a forgetting weight d_k, Q̂ = (1 − d_k) Q̂ + d_k K e eᵀ Kᵀ (eq. 31); a divergence test eᵀe ≤ γ tr(H P Hᵀ + R) (eq. 33), on failure the previous gain is kept. Values of N, d_k, γ are not given.
- **Evidence:** simulation only, one wind-speed series with planted "continuous outliers" (Figs. 6–8), compared with a KF and a Sage–Husa AKF by eye; no table of errors.
- **Not in it:** GNSS outage, multirotor drag, vibration, drag calibration, a safety bound, a safe distance.
- **Status:**
  - Part 2 (the wind law identified in flight from the filter's own wind estimate): **not pre-empted.** Qu adapts the noise covariances (R, Q) from innovations; the turbulence σ and time constant are fixed from empirical formulas.
  - As a competitor: it cannot navigate after a GNSS loss (its measurement is V_g − V_a). Its adaptive parts are the IAE-R we fly (`iaer`, `iaert`; Mohamed & Schwarz, eqs. 18–21) plus a Sage–Husa Q and a divergence gate. The IAE-Q family (`iaeq`) lost control at the loss in the G3f pilot (`G3f_criteria.md`, revision 1); Qu's divergence gate is the one part not yet flown.
  - Cite as related work for in-flight noise adaptation of a wind filter.

### 2. Tian, Song, Fu, Zhu & Zhang, "Local Three-Dimensional Wind Estimation for Fixed-Wing UAVs via a Physics-Informed GRU with Measurement-Noise-Adaptive Kalman Smoothing", Drones 10 (2026) 712, doi 10.3390/drones10090712

**Read: full text** (PDF via mdpi-res.com, extracted with pdftotext; www.mdpi.com refuses automated fetches).

**What it is:**
- A **fixed-wing** platform (JSBSim Rascal-110, PX4 SITL/HITL), with **GPS, pitot tube and IMU**: "GPS observes V_g,t, whereas a single-axis pitot tube provides only the scalar V_TAS,t".
- The wind is estimated **with GNSS available**, from the wind triangle. A GRU predicts the wind and "covariance scales q_scale, r_scale ∈ R³". A causal AKF uses that dynamic R, with a Mahalanobis gate of 9.
- Dryden turbulence is only the simulator's truth. **No gust intensity or time constant is identified.**
- The appendix finds that a dynamic Q "still coincides with the fixed covariance" under their stratification.
- Results are in simulation and HITL only: "real-flight accuracy and closed-loop control benefits remain untested".

**Not in it:** multirotor drag, GNSS-denied navigation, vibration, drag calibration, a safety bound, a safe distance, and a return decision.

**Status:** not prior art for parts 1–3. It can be cited as a learned measurement-noise adaptation, with GNSS and a pitot.

### 3. PX4 EKF2 drag fusion (PX4-Autopilot `main`, read 2026-11-17)

Files read:
- `src/modules/ekf2/EKF/aid_sources/drag/drag_fusion.cpp` (full);
- `params_drag.yaml`, `params_wind.yaml`, `module.yaml`;
- `EKF/python/tuning_tools/mc_wind_estimator/mc_wind_estimator_tuning.py` (full) and its readme;
- docs "Tuning the ECL EKF" and "GNSS-degraded or denied flight".

**Model.**
- Body x, y only.
- `pred_acc = -0.5 * bcoef_inv * rho * v_rel * |v_rel| - v_rel * mcoef_corrected`, with the air velocity = the ground velocity − the wind state.
- Measurement: the accelerometer minus the bias state.

**Noise.**
- `R_ACC = fmaxf(_params.ekf2_drag_noise, 0.5f)`: a fixed parameter (default 2.5 (m/s²)²), floored at 0.5.
- Nothing depends on vibration, air speed or innovation statistics.
- Gate: 5σ, hard reject.

**Wind.**
- EKF2_WIND_NSD is a fixed random-walk density (default 0.05): "When unaided, the wind estimate uncertainty … increases by this amount every second".
- No gust model and no time constant.

**Drag coefficients.**
- Fixed parameters in flight.
- The offline tuning script fits them from one ULog: "NOTE: this script currently assumes no wind".
- Its "EXPERIMENTAL" EKF2_DRAG_NOISE is the fit's mean squared residual, `J(res.x)/(len(v_body[0]) + len(v_body[1]))`. That is one value per log, offline.

**Dead reckoning.**
- EKF2_NOAID_TOUT (default 5 s): "Maximum inertial dead-reckoning time … before the EKF will report the horizontal nav solution as invalid". A fixed timeout.
- The position-accuracy failsafe parameters (COM_POS_FS_EPH, EKF2_REQ_EPH) were not found at the fetched paths. **Not verified.**

**Status:**
- Part 1: PX4 sets the drag-fusion noise by a fixed parameter, optionally from an offline per-log residual (with zero wind assumed). It is not estimated in flight from the vibration. **Confirmed.**
- Part 2: no gust model in PX4. **Confirmed.**
- Part 3: PX4 limits dead reckoning by a fixed timeout. No calibrated safe-distance prediction was found. The eph failsafe is unverified.

### 4. Return rule (④): search, snippet level

No work was found that turns a calibrated position-error bound into a turn-back decision for a drone after a GNSS loss. The nearest are:
- aviation protection levels and GPS/INS coasting time (MITRE, "lee_analysis");
- Time-to-Caution in UAS integrity (ICUAS 2015);
- a Univ. of Minnesota air-data dead-reckoning navigator that returns a small UAV home using cell-phone signals.

**Reading after the full reads.**
- Parts 1 and 2 hold against PX4 and the Drones paper.
- The CCDC 2019 paper, read in full on 2026-12-02 (above), fixes its turbulence σ and L from empirical formulas: part 2 holds.
- Parts 3 and 4 (calibrated safe distance, return rule) have no direct prior art found. The safety-map + return chain is the contribution to defend.

## Source status of the judged competitors (2026-11-30; what was and was not checked)

| competitor | peer-reviewed source (Crossref metadata checked) | what the implementation follows | journal text compared with it? | open access (OpenAlex, 2026-11-30) |
|---|---|---|---|---|
| IAE-R | Mohamed & Schwarz, J. Geodesy 73(4) 1999, doi 10.1007/s001900050236 | Mohamed's dissertation, UCGE 20127, ch. 4–5, 9 | **yes (2026-12-02, PDF from the user)**: R = C_nu + H P+ H' from the residual sequence (journal eqs. 18–21) as implemented; Q from the state corrections (eq. 23, steady-state form eq. 5) as `iaeq`. **Difference:** the journal's own test used a 100-epoch window (Sec. 4.1); the implementation uses the dissertation's 20 epochs (`akf_params`) | closed |
| VB | Särkkä & Nummenmaa, IEEE TAC 54(3) 2009, doi 10.1109/TAC.2008.2008348 | the authors' preprint (same title, authors, abstract) | **no** (published version not read) | closed |
| Crocoll (not judged; collapsed under vibration) | Crocoll et al., NAVIGATION 61(4) 2014, doi 10.1002/navi.68; Crocoll et al., NAVIGATION 60(3) 2013, doi 10.1002/navi.39 | Crocoll's dissertation, KIT 2015, ch. 6 | **no** | navi.68 closed; navi.39 green (mediatum.ub.tum.de node 1174296) |

- VB: the user accepted the authors' preprint as the source (2026-11-30: "cái bài vb file pdf là ổn rồi").
- IAE-R: the journal version was obtained by the user on 2026-12-02 (`refs/pdf/`, not in git) and compared; the equations match. The window differs (journal test 100 epochs, dissertation 20); the paper states which is used.

Until the journal texts are compared, "implemented as published" means "as in the dissertation / preprint".

## Bayesian / learned noise priors: prior-art check for the "learned wind-law prior" idea (2026-12-01; web search, snippet level only)

| work | what it does | relation |
|---|---|---|
| Särkkä & Nummenmaa 2009 (VB-AKF) | variational Bayes for the **measurement** noise, jointly with the state | already a competitor (VB); Bayesian, but neither the process / wind law nor a prior learned from data |
| Or & Klein, "A hybrid model and learning-based adaptive navigation filter", arXiv 2207.12082 | a deep network predicts the momentary **process-noise** covariance from inertial readings, inside a Kalman filter | the closest learned-noise approach; to be read; a possible competitor |
| "Learned Memory Attenuation in Sage-Husa Kalman Filters for Robust UAV State Estimation", arXiv 2605.18704 | a recurrent network learns the forgetting of a Sage-Husa filter; indoor tests, drag negligible | learned, not Bayesian; no wind |
| "Towards Robust Optimization-Based Autonomous Dynamic Soaring with a Fixed-Wing UAV", arXiv 2512.06610 | Dryden L and σ fitted **offline** to flight-data residuals after a GP mean wind | offline fit, not an in-flight prior |
| Tian et al., Drones 10 (2026) 712 | physics-informed GRU + noise-adaptive Kalman smoothing for wind | already listed (read) |

**Reading (snippet level; nothing to claim before the full texts are read):**
- Bayesian noise estimation is not new (VB-AKF).
- Learning the process noise with a network is not new (Or & Klein).
- No work found that learns a prior for the **wind law (σ, T, q) from measured-wind databases** and fuses it with the law **identified in flight**, for GNSS-denied dead-reckoning and its safety bound.

## Neural-Fly data (aerorobotics/neural-fly, commit 0ed5024, cloned 2026-12-01; README read)

**What it is:**
- Real flights of a custom PX4 quadrotor (and an Intel Aero) in the Caltech Real Weather Wind Tunnel.
- Steady fan winds: 0, 1.3, 2.5, 3.7, 4.9, 6.1 m/s for training (plus 4.2, 8.5, 8.5 + 2.4 sin t, 12.1 m/s in the experiments).
- About 2 min per condition at 50 Hz (6 training files of about 6000 samples each).
- Fields:
  - position and velocity from motion capture;
  - attitude;
  - thrust setpoint and PWM;
  - the aerodynamic residual force `fa`, computed from the numerically differentiated velocity. There is no raw accelerometer.

**Licence (README, verbatim):** "The data and code here are for personal and educational use only and provided without warranty; written permission from the authors is required for further use." **Any use in a publication needs the authors' written permission** (corresponding author: Soon-Jo Chung, Caltech).

**First check (no wind, custom drone, 120 s, horizontal speed ≤ 2.7 m/s, body frame, alternating 10 s holdout):**

| axis | form L (holdout RMSE) | form Q | form mixed |
|---|---|---|---|
| x | **0.522 N** | 0.558 N | 0.521 N |
| y | **0.425 N** | 0.437 N | 0.425 N |

- The linear (rotor) drag fits best and the mixed form adds nothing; the linear coefficient is about 0.8 N/(m/s).
- This is **consistent** with our truth law (84–91 % linear) at low speed. It says nothing above 2.7 m/s.

**What the data can and cannot do for this project:**
- **can:** test the drag form and the drag / wind separation on real flights with a known wind; train a DAIML-style aerodynamic representation as a learned drag prior;
- **cannot:** test GNSS-denied dead reckoning end to end (motion capture always on, small volume, steady fan wind, another vehicle).

## Neural-Fly supplementary materials (scirobotics.abm6597_sm.pdf, 17 pages, read in full 2026-12-01; supplied by the user)

- **S2: the representation theorem.** Any analytic f(x, w) splits into a wind-invariant part φ(x) times wind-dependent linear coefficients a(w), to arbitrary precision (Chebyshev argument). φ is a DNN; a is adapted online.
- **S3 and Table S3, DAIML:**
  - φ net 11 → 50 → 60 → 50 → 4 (ReLU, spectral norm ≤ 2);
  - a discriminator h, 4 → 128 → 6;
  - α = 0.1 (the adversarial term avoids over-fitting, fig. S1);
  - training on random-waypoint flights, validation on figure-8 flights.
- **S4: the online adaptation of a is a discrete Kalman filter** on the coefficients (eqs. 15–19): damping λ, process Q, measurement R, plus a tracking-error term that needs the position (motion capture).
- **S5:** exponential stability and robustness of the controller (control-specific).
- **S6, gains:** R similar to the measurement noise of the residual force, Q about 0.1, λ about 0.01.
- **S7:** the learned model reduces the adaptation lag, but shows **model mismatch at higher wind speeds (12.1 m/s) and in time-varying wind**: performance is limited by the representation error.
- **S8:** position precision about 1 cm (OptiTrack + PX4 EKF).
- **Table S1:**
  - custom drone: 2.53 kg, thrust-to-weight 2.2, rotors tilted 12° / 10°, wide-X4 85 × 75 cm, **Pixhawk 4 running PX4** (our sensor suite);
  - Intel Aero: 1.47 kg.
- **Table S2:** no motor-speed feedback (PWM only); motion capture at 100 Hz.

**For this project:**
- **Architecture fit:** f = φ(·) a with a estimated by a Kalman filter maps directly onto our EKF: a would replace our drag-scale states, estimated with GNSS and held after the loss.
- **What cannot be shown here:**
  - In our 2D simulation the truth drag is parametric, so a φ learned on another vehicle cannot show a gain without either real GNSS-denied flights or a truth model independent of φ (otherwise an inverse crime).
  - The data have no raw IMU, so GNSS-denied dead reckoning cannot be replayed on them faithfully.
- **Mismatch above the training range** (S7) is a warning for our strong-wind class: SK8 airspeeds reach 17 m/s.

## What the rivals did and won in their OWN papers (read again 2026-12-24, user: "check thử xem mấy thuật toán so sánh kia")

| source | task there | compared with | gain there | GNSS loss? wind? |
|---|---|---|---|---|
| IAE, Mohamed & Schwarz 1999 (Table 2) | INS/GPS surveying; platform on a 2 m track, at most 0.179 m/s, GPS always there | the same Kalman filter without adaptation | position 5 -> 3 mm, velocity 6 -> 3 mm/s, roll/pitch 40 -> 35 arcsec, azimuth 18 -> 12 (R) or 4 arcmin (Q) | none tested |
| VB-AKF, Sarkka & Nummenmaa 2009 (Fig. 3, read off the plot) | tracking a simulated resonator signal whose noise variance changes | fixed-noise Kalman filters; IMM | RMSE 1.147 against 1.1495 for the best fixed filter (0.2 %), about 1.163 for the worst drawn (1.4 %); IMM is slightly better (1.144) but needs 100 x the CPU time | none |
| PX4 EKF2 | autopilot, no paper | - | no peer-reviewed dead-reckoning result found | drag fusion exists, off by default |
| Crocoll et al. 2014 | quadrotor, real flights, no aiding sensor | INS alone, vehicle model alone | 27 m RMS after 120 s | yes; calm wind, none modelled (wind = future work) |
| Khaghani & Skaloud 2016 | fixed wing, simulation, 5 min outage | INS alone | under 110 m against 11.7 km | yes; wind estimated |

- IAE and VB solve another problem (unknown MEASUREMENT noise while GNSS is there). That E2 beats them says little by itself; the paper must call them adaptive-filter baselines, not outage methods.
- The closest published quadrotor method (Crocoll) is **not** among the S8 flyers: it was flown only in 2D (stage G3f), where it collapsed under real vibration on the OLD base, together with E0 and IAE-Q. It has never flown on the strapdown base. HYPOTHESIS: the constant-law flyers (`e0cm5`, `e0cm5_pool`) are close to it in structure (quadratic drag, wind as constant plus Gauss-Markov), but this has not been shown.
- Only the R version of IAE is in S8; the Q version lost control in the 2D pilot. The paper has to say so.
