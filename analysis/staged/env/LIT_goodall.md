# Gaps in Goodall & El-Sheimy (outage-drift Q tuning) and where this project stands (2026-11-28)

**Paper.** C. Goodall, N. El-Sheimy, "Intelligent tuning of a Kalman filter using low-cost MEMS inertial sensors", ISPRS proceedings (8 pages; year not printed, latest reference 2005).

**What it does.**
- Car, MEMS IMU + single-point GPS, a 21-state EKF.
- Five settings are tuned: GPS position scale, gyro and accelerometer bias std, ARW, VRW.
- The score is the mean position drift over eight 60 s simulated GPS outages on one trajectory.
- Traditional one-at-a-time tuning gives 135 m; SARSA reinforcement learning gives 126 m, in about 400 parallel steps (exhaustive search: 3125).

## Gaps, each from the paper's own text

| # | Gap in the paper | Where this project stands |
|---|---|---|
| 1 | **Statistics.** One trajectory and eight outages; tuned and scored on the same outages, no held-out set. The 126 vs 135 m (7 %) difference has no uncertainty. | Have: 50 seeds × 6 conditions, paired HL with 95 % CI, choice and verdict on separate halves (RC), decisions on new seeds. |
| 2 | **Not really in-mission.** About 400 replays of the logged data. The paper calls this "on-line … as navigation data is collected", but cannot do it within one unforeseen outage. | **Not yet: the main open piece.** Here only about 4 rehearsals exist inside the mission: a small-sample estimator is needed, not trial and error. |
| 3 | **Only sensor noise is tuned** (IMU biases and random walks, GPS scale). No environment model error; a car has no wind or drag model. | Have the evidence that this is the channel that matters here: OC (the error that accumulates is model error of wind and drag). |
| 4 | **One fixed setting for all conditions.** The claim that it adapts to time-varying parameters is not shown with any number. | Have the evidence that the right level changes with conditions: OC (the competitors' P is about 60 m at 60 s in every cell; their true error ranges from 51 to 232 m). |
| 5 | **Consistency anecdotal.** One number: P std above 250 m (traditional) and 105 m (RL), against a drift of 126 m. | Have: NEES per horizon, per condition and per filter (OC). |
| 6 | **Compared with hand tuning only.** No comparison with adaptive filters (Sage–Husa, IAE, VB). | Have: IAE-R, VB (both readings) and PX4 on the same flights. |
| 7 | **The score is the mean drift after 60 s.** It is not linked to what the vehicle must decide: how far it can go before the error leaves a corridor, when to turn back. | Have L* (corridor distance); the safety map is not yet done. |
| 8 | **Open loop.** A person drives; the estimate does not steer the vehicle. | Have the closed-loop variant (E1hdc). Measured: it changes little (E1hdc ≈ E1hd), so this is not a selling point. |
| 9 | **Where the simulated outages sit is not designed** (arbitrary cuts of a logged run). | Have: rehearsals placed just before the real re-entry, at the same speed and heading, after a designed calibration leg (NM). |
| 10 | **Identifiability.** R and Q trade off (the paper says so); RL finds a set with small drift that says nothing about the true values. | Not yet: a structured estimator on physically meaningful channels (mean wind, drag law), with a proof on a simple model, would answer it. |

## Caveats: the field is not the paper

- **Online Q from outages is not new for ground vehicles.** RL-AKF (Remote Sensing 2020, ground vehicles) learns the process noise online with deep RL, simulating outages by skipping GNSS updates (from the search summary; to be read in full before citing).
- **Wind estimation in drag- or model-aided quadrotor navigation exists:**
  - Crocoll et al. (in-flight vehicle-dynamics parameters; already a competitor here, CRC);
  - an ION paper on model-aided navigation with wind estimation.
  - None found tunes or learns the process noise from outage drift.
- **Recent UAV work adapts covariances from consistency signals or learned models.** None found uses rehearsed outages or drag and wind model error.
- **Not checked:** Goodall's later papers and thesis, which may close gaps 1–6 for INS/GPS.

## The candidate gap (only if RC shows room)

In-mission learning of the model-error process noise (mean wind, drag law) of a drag-aided multirotor, after an unforeseen GNSS loss, from a few rehearsed outages. With:
- consistency (NEES) and a mission metric (L*);
- a comparison against one-step adaptive filters and PX4;
- statistics on held-out seeds.

Gaps 2 and 10 are the research; 1 and 3–7 are where the evidence base is already stronger than the paper's.
