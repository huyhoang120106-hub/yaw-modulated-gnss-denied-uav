> **Report written by a literature helper agent on 2026-11-29. Checked so far:**
> - **DOIs:** three were spot-checked against Crossref (El-Sheimy et al. 2008, Lindemann et al. 2023, Khaghani & Skaloud 2016) and match.
> - **Not read in full:** RL-AKF, Grillo & Montano and Mueller et al.
> - **Novelty claims** rest on what was not found; confidence is moderate.
> - **Status:** no entry goes into `refs/` before it is checked by hand.

# Literature check: E2 (in-flight wind structure-function identification of Q) and the wind-class / safety-map layer

Date 2026-11-29. Search: OpenAlex (about 25 queries), Crossref, arXiv API, web search (about 15 phrasings). Semantic Scholar was rate-limited (HTTP 429) and contributed only one record. "Verified" below means the metadata was read back from Crossref `/works/<DOI>` or OpenAlex, or, for items without a DOI, from the full text or the publisher index named in each entry.

## 1. Closest prior work, ranked by overlap

**[G1] Goodall, C. L. (2009). *Improving Usability of Low-Cost INS/GPS Navigation Systems using Intelligent Techniques*. PhD thesis, Univ. of Calgary, Dept. Geomatics Eng., UCGE Report 20276.** Verified from the title page of the full-text PDF (ucalgary.ca/engo_webdocs/NES/09.20276.Chris_Goodall.pdf), which I read in its relevant parts.
- What it does: during normal GPS availability the system simulates GPS outages. It runs the navigator open-loop and records the actual drift D and the filter's predicted drift P. The tuning cost "minFunc" weights accuracy and consistency equally; when D = P it reduces to minimising D. The a-priori Q/R parameters (IMU noise and biases, R scale) are adapted online by SARSA reinforcement learning over a FIFO window of simulated outages.
- Platform: land vehicles. There is no wind and no dynamics model. The thesis says explicitly that the filter should "reliably estimate the position error drift" when GPS is lost.
- Overlap with E2: the goal is the same and the learning signal partly overlaps. Its idea is "learn Q online, while GNSS is present, from simulated outages, so that the covariance after a loss is honest". If PLAN_v5 frames E2 as "EKF learns process noise from practice outages", this thesis (and G2, G3) anticipates that framing. It does not identify a physical disturbance process and does not use a structure function. Safety map: none.

**[G2] Goodall, C., El-Sheimy, N., Syed, Z. (2008). "On-line Tuning of an Extended Kalman Filter for INS/GPS Navigation Applications." Proc. ION GNSS 2008, pp. 38–47 (OpenAlex record; ION abstract page 7930 returned 403, so the page numbers are not confirmed).** Also: Goodall, Niu, El-Sheimy (2007), ION GNSS 2007, pp. 2121–2128 (OpenAlex), and Goodall & El-Sheimy (2007), ISPRS Arch. XXXVI-5/C55 (MMT'07, Padua). I read the ISPRS full text, and the ISPRS index confirms the volume. Patent: US 9,593,952 (Goodall & El-Sheimy, Trusted Positioning). Its title and inventors were confirmed by search snippets; I did not read the grant. These are conference and patent versions of G1. Overlap is the same as for G1.

**[R1] Gao, X., Luo, H., Ning, B., Zhao, F., Bao, L., Gong, Y., Xiao, Y., Jiang, J. (2020). "RL-AKF: An Adaptive Kalman Filter Navigation Algorithm Based on Reinforcement Learning for Ground Vehicles." *Remote Sensing* 12(11):1704. doi:10.3390/rs12111704 (Crossref).**
- **I could not read the method section.** MDPI returned 403 to every fetch. Everything here comes from the abstract (Semantic Scholar) and second-hand descriptions.
- What it does: DDPG treats the integrated navigation system as the environment. The reward is the negative current positioning error, and the action is a continuous Q estimate (a later paper says the action is the change in the noise vector). It is tested on GNSS/INS, GNSS/INS/ODO and GNSS/INS/NHC with outages of 10–300 s.
- Overlap with E2: partial. Q is learned from data with outage-relevant reward, but the reward is accuracy rather than consistency, the platform is a ground vehicle, and there is no wind and no structure function. Safety map: none.

**[M1] Mueller, K., Crocoll, P., Trommer, G. F. (2016). "Model-Aided Navigation with Wind Estimation for Robust Quadrotor Navigation." Proc. ION ITM 2016, pp. 689–696. doi:10.33012/2016.13466 (Crossref).** I read only the abstract (OpenAlex); the full text was 403.
- What it does: a quadrotor model-aided INS with wind states. Including wind improves position accuracy during GPS outages, and wind stays observable in outages with a better MEMS IMU.
- Overlap with E2: same filter class. No adaptation of wind Q is reported in the abstract, and consistency is not mentioned. Safety map: none.

**[M2] Crocoll, P., Seibold, J., Scholz, G., Trommer, G. F. (2014). "Model-Aided Navigation for a Quadrotor Helicopter: A Novel Navigation System and First Experimental Results." *NAVIGATION* 61(4):253–271. doi:10.1002/navi.68 (Crossref).** Companion paper: Crocoll & Trommer, "Quadrotor Inertial Navigation Aided by a Vehicle Dynamics Model with In-Flight Parameter Estimation", ION GNSS+ 2014, Tampa, pp. 1784–1795. That metadata comes only from the KIT repository record via a search snippet; no DOI was found in Crossref. Full text read 2026-12-13: the journal paper has NO wind in its model ("no wind is assumed", p. 259; "no wind is estimated", p. 260; calm-wind flights, p. 264; wind estimation left as future work, pp. 264, 270); its 15 vehicle parameters are identified OFFLINE by least squares (pp. 265–266); real flights, 100 s without aiding: horizontal RMS 15.7 m (unified) vs 73.7 m (VDM) vs 922.3 m (INS), Table 2 p. 268; consistency judged by eye (p. 263), no NEES, no stop rule. In-flight parameter estimation belongs to the companion ION GNSS+ 2014 paper (not read). Overlap with E2: VDM-aided quadrotor navigation (must cite); no wind-law identification, no honest bound or stop decision.

**[K1] Khaghani, M., Skaloud, J. (2016). "Autonomous Vehicle Dynamic Model-Based Navigation for Small UAVs." *NAVIGATION* 63(3):345–358. doi:10.1002/navi.140 (Crossref).** Full text read 2026-12-13. Fixed-wing VDM (polynomial aerodynamics, 31 parameters, p. 349) is the process model; IMU is a measurement (Fig. 2, p. 350). EKF states: navigation, 26 model parameters (static, no process noise, initial 10 % 1-sigma error, pp. 350, 354), IMU biases (random walk), and 3-D wind. Wind is a pure random walk, dX_w/dt = white noise, "no deterministic part" (Eqs. 37-40, p. 351); its noise is set by hand to 0.1 m/s^2 per component (p. 354); the paper says "when gustier conditions are expected, higher values on this process noise can be used" (p. 357). No wind-process parameter (sigma, T, drift) is estimated or identified in flight; only the wind value and the model parameters are. Results: SIMULATION ONLY (100 Monte Carlo runs, real Cabauw 3-D wind data, p. 354; real flights are future work, p. 357); GNSS on for 100 s then 300 s outage; RMS position error under 110 m after 5 min vs 11.7 km for INS (p. 355). Consistency: empirical RMS vs predicted 1-sigma compared by plots, "slightly conservatively" for position and wind, filter "slightly optimistic" for parameters, up to 24 % (pp. 354-355); no NEES, no 95 % bound, no stop or turn-back decision. Overlap with E2: HIGH for VDM-aided navigation with wind and parameter estimation (cite it); LOW for in-flight wind-law identification; LOW for honest bound plus stop decision. Wind Q is fixed by hand.

**[W1] Allam, D. A., Agustinah, T., Nugraha, Y. E. (2026). "Wind Estimation for Fixed-Wing UAV Using Interacting Multiple Model Adaptive Unscented Kalman Filter." Proc. ISITIA 2026, pp. 660–665. doi:10.1109/isitia71267.2026.11642326 (Crossref).** I read only the abstract.
- What it does: ten UKFs over turbulence regimes, mixed by an IMM, with sliding-window maximum-likelihood adaptive Q and adaptive R. Wind comes from GPS ground speed minus airspeed (it needs an airspeed sensor), in simulation with Dryden turbulence.
- Overlap with E2: partial. It adapts turbulence intensity online through one-step residuals, but it does not identify a time scale, does not consider GNSS outages and does not test consistency.
- Overlap with the safety map: weak. Its regime bank is the nearest thing to "wind classes", but it is used for estimation, not for decisions.

**[W2] Grillo, C., Montano, F. (2019). "Wind component estimation for UAS flying in turbulent air." *Aerosp. Sci. Technol.* 93:105317. doi:10.1016/j.ast.2019.105317 (Crossref).** Abstract and full text not accessible (403). A search snippet says it tunes the EKF's Q and R automatically for wind estimation in turbulence. Overlap is unknown and probably partial (residual-based). This should be checked by hand.

**[W3] Qu, Y., Wang, K., Wu, X. (2019). "Wind Estimation with UAVs Using Improved Adaptive Kalman Filter." CCDC 2019, pp. 3660–3665. doi:10.1109/ccdc.2019.8832809 (Crossref).** Abstract only. Its wind state is mean plus turbulence, with an adaptive KF for outliers and unknown noise statistics. This is wind measurement, not navigation. Overlap: partial and minor.

**[C1] Wind-class identification:** Alwalan, A., Arana-Catania, M. (2024). "Wind Estimation in Unmanned Aerial Vehicles with Causal Machine Learning." arXiv:2407.01154 (arXiv API). It clusters constant, shear and turbulent wind from the UAV trajectory alone. The classification part is the same idea; there is no navigation or safety use.

**[S1] Conformal safety:** Lindemann, L., Cleaveland, M., Shim, G., Pappas, G. J. (2023). "Safe Planning in Dynamic Environments Using Conformal Prediction." *IEEE RA-L* 8(8):5116–5123. doi:10.1109/lra.2023.3292071 (Crossref). It is the method template for split-conformal safety regions, applied to agent prediction rather than navigation drift. Angelopoulos & Bates (2023), FnT ML 16(4):494–591, doi:10.1561/2200000101, is the standard tutorial.

**Industrial prior art (docs, not papers):** ArduPilot Copter has a "Dead Reckoning Failsafe" (FS_DR_ENABLE, FS_DR_TIMEOUT). On position loss it flies toward home using drag-based wind and lands after a fixed timeout that the user tunes from tests. It does not adapt to wind regime or covariance. This is the obvious baseline for the decision layer (ardupilot.org/copter/docs/deadreckoning-failsafe.html).

**Background that does not overlap:**
- Noise-identification methods E2 must cite, all Crossref-verified: Mohamed & Schwarz 1999; Särkkä & Nummenmaa 2009; Odelson et al. 2006; Duník & Šimandl 2008; Duník, Straka & Šimandl, IEEE TAC 62(2):967–972 (2017), doi:10.1109/tac.2016.2571899.
- Leishman et al., IEEE CSM 34(1):28–41 (2014), the drag-aided accelerometer model.
- Xu et al., *Electronics* 10(5):528 (2021), multicopter VDM during GPS outage, with online drag-parameter identification and fuzzy-adaptive R.
- Gallo & Barrientos, AST 120:107237 (2021), fixed-wing GNSS-denied drift under stochastic wind.
- El-Sheimy, Hou & Niu, IEEE TIM 57(1):140–149 (2008), doi:10.1109/tim.2007.908635. It uses Allan variance to fit Gauss-Markov and random-walk noise. This is the methodological ancestor of fitting D(τ) to OU + RW + white noise.
- Recent learned-Q work on UAVs, none of which identifies wind or tests post-loss NEES (abstracts only): arXiv 2605.18704, 2606.22456 and 2609.14806.

## 2. Answers

**(i) Is E2's core idea already published?** Partly, in two separate pieces that nobody has combined.
- (a) "Learn Q online during GNSS availability so that the post-loss covariance is honest" is published for land-vehicle INS/GPS: Goodall 2007–2009 and the US patent, using simulated outages and a cost that explicitly balances drift against predicted drift. RL-AKF does a similar thing with an accuracy reward. A paper that sells E2 as "learning process noise from (practice) outages" must cite these and cannot claim the framing as new.
- (b) Online adaptive wind Q from residuals is published for fixed-wing wind estimation (Allam 2026; probably Grillo & Montano 2019; Qu 2019).

I found no work that does any of the following, which is what remains new:
1. Identifying the wind process itself (mean-wind random-walk intensity q, plus gust σ and correlation time T) from the vehicle's **own filter wind estimates** with a multi-lag structure function (1–300 s). This is a long-horizon statistic, as opposed to one-step residuals, simulated outages or RL.
2. Doing so on a drag-aided multirotor with no airspeed sensor or camera, frozen at an unforeseen loss.
3. Evaluating NEES over the outage against one-step adaptive filters (IAE, VB) and against outage-replay or RL tuning.

The second-order fact that one-step-residual adaptation is overconfident at outage horizons is only analogous to Duník & Šimandl's use of multi-step prediction errors (an offline Q/R estimator; their paper makes no overconfidence or outage argument, full text read 2026-12-13), but I found no publication of it for wind or UAVs. Novelty here is a claim about what I did not find, made with moderate confidence: three paywalled full texts (RL-AKF, Grillo & Montano, Mueller et al.) were not read.

**(ii) The wind-class map and safety map.** No paper found combines own-estimate wind-regime classification with a per-class, covariance-aware, split-conformal safe distance or turn-back rule after GNSS loss. The pieces exist separately:
- regime classification (Alwalan 2024; the IMM regime bank in Allam 2026);
- conformal safety for planning (Lindemann 2023), though not for navigation drift;
- fixed-timeout dead-reckoning return in ArduPilot.

The layer appears new as a combination. Its validity hinges on exchangeability across wind segments, so the per-class calibration split matters.

**(iii) References to cite (verified BibTeX)**

```bibtex
@phdthesis{Goodall2009thesis,
  author = {Goodall, Christopher L.}, title = {Improving Usability of Low-Cost {INS/GPS} Navigation Systems using Intelligent Techniques},
  school = {University of Calgary, Department of Geomatics Engineering}, year = {2009}, month = jan, note = {UCGE Reports No. 20276}}
@inproceedings{Goodall2008online,
  author = {Goodall, Chris and El-Sheimy, Naser and Syed, Zainab}, title = {On-line Tuning of an Extended {Kalman} Filter for {INS/GPS} Navigation Applications},
  booktitle = {Proc. 21st Int. Tech. Meeting of the Satellite Division of The Institute of Navigation (ION GNSS 2008)}, year = {2008},
  pages = {38--47}, note = {Pages from OpenAlex; not confirmed against ION}}
@article{Gao2020RLAKF,
  author = {Gao, Xile and Luo, Haiyong and Ning, Bokun and Zhao, Fang and Bao, Linfeng and Gong, Yilin and Xiao, Yimin and Jiang, Jinguang},
  title = {{RL-AKF}: An Adaptive {Kalman} Filter Navigation Algorithm Based on Reinforcement Learning for Ground Vehicles},
  journal = {Remote Sensing}, volume = {12}, number = {11}, pages = {1704}, year = {2020}, doi = {10.3390/rs12111704}}
@article{Mohamed1999,
  author = {Mohamed, A. H. and Schwarz, K. P.}, title = {Adaptive {Kalman} Filtering for {INS/GPS}},
  journal = {Journal of Geodesy}, volume = {73}, number = {4}, pages = {193--203}, year = {1999}, doi = {10.1007/s001900050236}}
@article{Sarkka2009,
  author = {S{\"a}rkk{\"a}, Simo and Nummenmaa, Aapo}, title = {Recursive Noise Adaptive {Kalman} Filtering by Variational {Bayesian} Approximations},
  journal = {IEEE Transactions on Automatic Control}, volume = {54}, number = {3}, pages = {596--600}, year = {2009}, doi = {10.1109/TAC.2008.2008348}}
@article{Odelson2006,
  author = {Odelson, Brian J. and Rajamani, Murali R. and Rawlings, James B.}, title = {A new autocovariance least-squares method for estimating noise covariances},
  journal = {Automatica}, volume = {42}, number = {2}, pages = {303--308}, year = {2006}, doi = {10.1016/j.automatica.2005.09.006}}
@article{Dunik2008,
  author = {Dun{\'\i}k, Jind{\v{r}}ich and {\v{S}}imandl, Miroslav}, title = {Estimation of State and Measurement Noise Covariance Matrices by Multi-Step Prediction},
  journal = {IFAC Proceedings Volumes}, volume = {41}, number = {2}, pages = {3689--3694}, year = {2008}, doi = {10.3182/20080706-5-KR-1001.00623}}
@inproceedings{Mueller2016,
  author = {Mueller, Karsten and Crocoll, Philipp and Trommer, Gert F.}, title = {Model-Aided Navigation with Wind Estimation for Robust Quadrotor Navigation},
  booktitle = {Proc. 2016 International Technical Meeting of The Institute of Navigation}, pages = {689--696}, year = {2016}, doi = {10.33012/2016.13466}}
@article{Khaghani2016,
  author = {Khaghani, Mehran and Skaloud, Jan}, title = {Autonomous Vehicle Dynamic Model-Based Navigation for Small {UAVs}},
  journal = {NAVIGATION}, volume = {63}, number = {3}, pages = {345--358}, year = {2016}, doi = {10.1002/navi.140}}
@article{ElSheimy2008allan,
  author = {El-Sheimy, Naser and Hou, Haiying and Niu, Xiaoji}, title = {Analysis and Modeling of Inertial Sensors Using {Allan} Variance},
  journal = {IEEE Transactions on Instrumentation and Measurement}, volume = {57}, number = {1}, pages = {140--149}, year = {2008}, doi = {10.1109/TIM.2007.908635}}
@inproceedings{Allam2026,
  author = {Allam, Dharma Abiyyu and Agustinah, Trihastuti and Nugraha, Yurid Eka}, title = {Wind Estimation for Fixed-Wing {UAV} Using Interacting Multiple Model Adaptive Unscented {Kalman} Filter},
  booktitle = {2026 International Seminar on Intelligent Technology and Its Applications (ISITIA)}, pages = {660--665}, year = {2026}, doi = {10.1109/ISITIA71267.2026.11642326}}
@article{Lindemann2023,
  author = {Lindemann, Lars and Cleaveland, Matthew and Shim, Gihyun and Pappas, George J.}, title = {Safe Planning in Dynamic Environments Using Conformal Prediction},
  journal = {IEEE Robotics and Automation Letters}, volume = {8}, number = {8}, pages = {5116--5123}, year = {2023}, doi = {10.1109/LRA.2023.3292071}}
```
Also consider citing:
- Crocoll et al. 2014 (doi:10.1002/navi.68);
- Leishman et al. 2014 (doi:10.1109/MCS.2013.2287362);
- Duník et al. 2017 (doi:10.1109/TAC.2016.2571899);
- Angelopoulos & Bates 2023 (doi:10.1561/2200000101);
- the ArduPilot dead-reckoning failsafe documentation.

**Not read, so these claims are unchecked:**
- the RL-AKF method section, the Grillo & Montano and Mueller et al. full texts, and the patent claims;
- the ION page numbers for Goodall 2008 (from OpenAlex) and Crocoll & Trommer 2014 (from the KIT record).

## 3. Addendum 2026-12-04 (RN revision 9, "lm hết đi": systematic novelty check of E2 as frozen, e2cm)

Search: 5 web searches (extended), Crossref and OpenAlex lookups. Each DOI below was read back from Crossref or
OpenAlex on 2026-12-04; abstracts from OpenAlex; no full text was read (all closed). New items, ranked by overlap:

- **[RH25] Rhudy, M. B., Longenberger, M. (2025). "Identifying Stochastic Wind Speed Model Parameters Using
  Autocovariance." AIAA AVIATION Forum 2025. doi:10.2514/6.2025-3099.** Abstract: the parameters of a first-order
  autoregressive wind-speed model are determined from autocovariance, on measured wind at 12 locations, and the model is
  validated against the measurements. **Overlap with E2: the identification step itself** (a wind model's parameters
  from a lagged second-moment statistic). Differences: offline, from wind measured by stations, one model (AR1), for
  wind prediction; not in flight, not from the vehicle's own filter estimate, not fed back to a navigation filter, no
  GNSS loss, no consistency test.
- **[RH17] Rhudy, M. B., Gross, J. N., Gu, Y. (2017). "Determination of Stochastic Wind Speed Model Parameters Using
  Allan Deviation Approach." AIAA Modeling and Simulation Technologies Conference. doi:10.2514/6.2017-4153.** No
  abstract available (publisher elides it); from the title and a search snippet: random-walk / Gauss-Markov wind
  parameters from Allan deviation of measured wind. Same overlap and differences as RH25 (not read; unchecked).
- **[RH19] Rhudy, Gross, Gu (2019). "Stochastic Wind Modeling and Estimation for Unmanned Aircraft Systems." AIAA
  AVIATION Forum. doi:10.2514/6.2019-3111.** No abstract; a search snippet says random walk vs Gauss-Markov in a
  nonlinear KF on UAS flight data, small differences. Background (model choice), not identification in flight.
- **[KO19] Ko, N. Y., Choi, I. H., Song, G., Youn, W. (2019). "Three-Dimensional Dynamic-Model-Aided Navigation of
  Multirotor Unmanned Aerial Vehicles." IEEE Access 7:170715–170732. doi:10.1109/ACCESS.2019.2955756.** Abstract:
  multirotor DMAN (IMU, baro, propeller speed) for temporary navigation without GNSS; EKF and UKF; flight
  experiments. Overlap: platform and architecture (3D port); no wind statistics in the abstract. Follow-up: Ko et al.,
  IEEE Access 10:72717–72730 (2022), doi:10.1109/ACCESS.2022.3180769 (Lie group version).
- **[GA21] Gao, Z., Wang, H., Xiang, Z., Wang, D. (2021). "Flight Data-Based Wind Disturbance and Air Data
  Estimation." Atmosphere 12(4):470. doi:10.3390/atmos12040470.** Abstract: exponentially correlated prevailing wind
  + von Karman turbulence in a forward-backward filter, post-flight, fixed-wing. A search snippet says it estimates
  turbulence intensity and correlation time; the abstract does not say so (unchecked). Overlap: the wind model form;
  offline, not for a GNSS loss.
- Patent prior art (from a search snippet, not read): a dynamic-model navigation patent (USPTO 9978285) says higher
  wind process noise can be chosen when gustier conditions are expected, at the cost of a larger post-loss
  uncertainty. That is the manual version of what E2 does automatically.

**Updated answer (i).** The new boundary: identifying a wind model's parameters from a lagged statistic (Allan
deviation, autocovariance) is published (Rhudy 2017, 2025), offline and from measured wind. Learning Q from practice
outages is published (Goodall 2007–2009). Residual-based adaptive wind Q is published (Allam 2026; Qu 2019). Still not
found: (1) the identification **in flight, from the navigation filter's own wind estimate** on a drag-aided multirotor
without airspeed sensing, (2) **fed back** as the filter's mean-wind random walk and gust state so the covariance is
honest **after an unforeseen GNSS loss**, (3) tested on post-loss NEES and safe distance against one-step adaptive
filters (IAE, VB) on measured wind. The paper must cite RH17 / RH25 for the identification step and claim only the
in-flight, own-estimate, feedback-for-post-loss-honesty combination. Confidence: moderate (absence of evidence;
RH17, RH19, Grillo & Montano and RL-AKF full texts unread).

**What a reviewer will ask (to answer with RN / S7 numbers):** is the gain from E2's law, or from the 60 m loop and
the calibration? (answered by LAW: e2cm vs e0cm, same mission); would a one-step adaptive filter on the same mission
do as well? (METHOD60 / rnt sets); does it survive a wrong drag model form? (S7 model-form case).

## 4. Full texts read, 2026-12-05 (PDFs from the user, kept in `refs/pdf/`, not in git)

**[W2] Grillo & Montano 2019, AST 93:105317** (`refs/pdf/Grillo2019_AST.pdf`, read in full).
- Platform and problem: a 1:5 fixed-wing model (N3-PUP), longitudinal plane only, in simulation; wind
  identification for flight control. The measurements are airspeed (pitot), pitch rate, elevation, x_E and h. Position is
  available throughout: no GNSS outage.
- Wind model: the three body-axis wind components are random constants (u̇_g = ẇ_g = q̇_g = 0, Eq. 4): "no
  hypothesis has been made about wind dynamics".
- Tuning (§2.3): a rule-based loop. Ê⁻ = P⁻ · x̂⁻ is checked against fixed bounds a = 0.05 rad, b = 5 m, c = 1 m
  (Eqs. 13–18). When a bound is violated, the matching Q elements are decreased and R elements increased (R by × 10).
- **Overlap with E2: low.** They do adapt the EKF's Q online, but by a heuristic bound on P·x̂. They do not identify
  wind statistics (no q, sigma, T; no structure function, no lags), use no outage, test no consistency and build no
  safety map. They need an airspeed sensor. This was the most worrying unread item; it does not anticipate E2.

**[RH17] Rhudy, Gross & Gu 2017, AIAA 2017-4153** (`refs/pdf/Rhudy2017_MST.pdf`, read in full).
- Data and method: 8 h of a single weather station's wind SPEED (scalar, 2.9 Hz, 7 m mast). Allan deviation is
  computed and fitted separately to a rate random walk (the +1/2 slope, K at T = 3 s) and to a first-order Gauss-Markov
  model (nonlinear least squares, plus "2σ" and "overbound" variants). The aim is to SIMULATE realistic wind for flight
  simulators.
- Finding: GM represents the wind better than the random walk "often used within wind estimation algorithms". The
  overbound GM is closest in distribution.
- The conclusion says only that the model "could be used within … wind estimation algorithms … such as those using
  Kalman filter-based techniques" (future use, a-priori).
- **Overlap with E2: the identification idea** (a lagged second-moment statistic → RW / GM wind parameters).
  Differences: offline, from a ground station, scalar speed, one model at a time, not fed back, no vehicle, no GNSS loss.
  E2 fits RW + GM + white noise jointly, on the vehicle, in flight, from the filter's own estimate, and feeds them back.
  It must be cited as the method's ancestor for wind, with El-Sheimy 2008 for Allan variance in navigation. Their GM-over-RW
  finding supports E2 keeping both terms.

**[R1] Gao et al. 2020, RL-AKF, Remote Sensing 12:1704** (`refs/pdf/Gao2020_RLAKF.pdf`, method sections read).
- Ground vehicles (GNSS/INS, +ODO, +NHC). The action is the change of a 6-element IMU noise vector W (Q = E[e^{W+a}…],
  Eq. 15), chosen by DDPG.
- Reward (§2.4): m SIMULATED outage segments are cut from the last N s of data (no GNSS update in them). The reward is
  minus the RMS position error at their ends, computed against RTK fixed solutions taken as truth (the module runs only
  when RTK is available).
- **Overlap with E2: the framing only** ("learn Q online from practice outages"), the same as Goodall 2007–2009. This
  is the route E2 deliberately avoids (CLAUDE.md: no simulated outages). Further differences: it needs an RTK truth, its
  reward is accuracy not consistency, and it has no wind and no structure function.

**Updated answer (i), 2026-12-05.** The three most likely overlaps, now read in full, do not anticipate E2. The
boundary of §3 stands: cite RH17 / RH25 (identification from a lagged statistic, offline) and Goodall / RL-AKF
(learning Q from practice outages). Claim only the in-flight, own-estimate identification of the wind law, fed back
for post-loss honesty, with the wind-class → safety map and the measured-wind test against one-step adaptive filters.
Still unread: Mueller 2016 (ION), Rhudy 2025 and 2019 (AIAA), Allam 2026 (IEEE), and the patent US 9978285 (public).
Confidence: moderate-to-good. It is still an absence-of-evidence claim, but the most worrying item is now cleared.

## Added 2026-12-22 (review before S8)
Rhudy 2019 (10.2514/1.i010652, title only), Yoon et al. 2019 (10.1016/j.ifacol.2019.11.280, covariance-based escape time), Zhao, Fang, Li 2015 (10.1017/S0373463314000599, wind = constant + first-order process, fixed parameters, airspeed needed). Table and the defensible novelty sentence: `PRE_S8_REVIEW.md`.

## 5. Addendum 2026-12-24 (user: "có cái gì chưa có ai làm, và mình làm tốt hơn or cải thiện từ bài khác mà bài mình tốt hơn")
**The gap is named by others and left open.** Three independent sources say that the wind noise after a GNSS loss must fit the day's wind, and none of them does it:
1. **Crocoll, dissertation KIT 2015, Sec. 6.5.2** (read): "Das Prozessrauschen des Windes sollte zumindest grob an die vorherrschenden Windverhältnisse angepasst werden. Je nach Einsatzgebiet könnte auch eine adaptive
   Schätzung realisiert werden." (the wind noise should be matched at least roughly to the prevailing wind; depending on the use an adaptive estimate could also be realised). Not realised there.
2. **Khaghani & Skaloud, patent US 9,978,285 B2 (EPFL, 2018)** (passage read on Google Patents): "When gustier conditions are expected, higher values of process noise can be used [...] This may come at the price of increasing
   the uncertainty on the navigation solution during GNSS outage." Set by hand; the answer they offer is an airspeed sensor.
   **The same sentence stands in their peer-reviewed article** (Khaghani & Skaloud, NAVIGATION 2016, `refs/pdf/khaghani2016navigation.pdf`, read): cite the article, not the patent. There the wind noise is one fixed number,
   0.1 m/s^2 per axis, "to allow capturing moderate changes in wind velocity". Crocoll's remark is on p. 149 of the dissertation; his article (NAVIGATION 2014) flew in calm wind and leaves wind estimation to future work.
3. **Melmoth & Loewen, patent US 12,625,507 B2 (2026), tilt dead reckoning** (passage read): the methods "may not account for a change in wind speed after the loss of GNSS signal and such occurrence will directly affect the
   accuracy of navigation".

**Search of this date.** Five web searches (two extended); OpenAlex: 121 works that cite Crocoll 2014, Mueller 2016, Ko 2019, Rhudy 2017 / 2018 / 2025, filtered by abstract for wind + (adaptive, identification, noise,
turbulence, online, learning); works without an abstract are not covered. Abstracts or passages read of the hits:
- Gao et al. 2022 (J. Aerosp. Eng., 10.1061/(ASCE)AS.1943-5525.0001455): turbulence model fitted to flight data (Gaussian process + AR) with an adaptive smoother; AFTER the flight, civil aircraft with air data, no GNSS loss.
- Multicopter navigation reconstruction 2021 (Electronics 10:528): drag parameters identified online, measurement noise adapted by fuzzy logic; no wind statistics in the abstract.
- arXiv 2606.30581, 2606.30804 (ACC / CCTA 2026, quadrotor wind estimation): random-walk wind with fixed noise. arXiv 2604.20290: moving-average weights adapted, wind statistics not identified, no GNSS loss.
- Rigoni et al. 2024 (arXiv 2410.02442, self-rescue under GNSS attack): wind measured by an onboard anemometer; no filter, no error bound. ION 2026 (10.33012/2026.20768): fixed uncertainties, sensitivity study.
**Result:** nothing found that identifies the wind's statistics in flight from the filter's own estimate and uses them after a GNSS loss. The sentence in `PRE_S8_REVIEW.md` stands. Confidence moderate; full texts still
unread: Mueller 2016, Rhudy 2018 and 2025, Allam 2026.

**How the paper can say it:** gap named by [Crocoll 2015] and [Khaghani & Skaloud 2018] -> filled here -> tested on 600 unseen segments of measured wind against (a) the best hand-set constant wind law (S8: 1.084 at +-10 m,
1.256 at +-25 m; lost at equal distance 4.6 -> 2.5 % and 7.3 -> 2.5 %) and (b) Crocoll's own method (dev only so far, `CRC.md`: 1.126 and 1.276 against its strongest build; S7 and the S8 segments still to be flown).
