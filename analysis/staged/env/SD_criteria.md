# SD criteria: farther and safer, each flyer stopping by its own uncertainty (PLAN_v5 S4 baseline; no new flights)

Written 2026-11-30, before any SD number is computed.

**The scope (the user and the advisor, 2026-11-30, verbatim in `decisions.md`).**
- An area with nothing in it, a UAV without a camera, random wind, a straight flight.
- The research question: how long can the other algorithms last after the GPS is lost. Our algorithm should track as well as possible.
- **The criteria: fly farther, and more safely (less danger).**

**What SD measures.** On the final pass (the straight flight into the denied zone; NM mission), every flyer decides **by itself** when to stop: it stops as soon as **its own 95 % position bound** reaches the corridor half-width W/2. This is PLAN_v5 ③'s baseline "the flyer's own covariance alone", before any wind-class map. A flyer that knows its error stops in time; an overconfident one flies on while already out of the corridor.

## Data

S3's files (150 measured dev wind segments, block J 92651–92800; `S3_criteria.md`), already on the user's MATLAB. Plus the S3b files (E2 v2) and the s3d files (e2d) where present. **No new flight.** The segments have been seen in S3 (L\*, ρ), but this metric has not been computed on them; it is a development result, not a claim.

## Definitions (per flight, flyer j, W = 20 and 50 m)

- **Samples:** the final-pass log at 1 Hz from the entry on (`t > t_entry − t_loss`), as L\* (`s3_summary`'s `lfin`).
- **Own 95 % bound:** r95 = √(5.991 · λ_max(P)), with P the flyer's 2×2 position covariance (`Pp`). 5.991 is the 95 % quantile of χ² with 2 degrees of freedom (SOURCE: the χ² distribution); λ_max makes the circle conservative.
- **Stop:** the first sample with r95 ≥ W/2. **D_stop** = the distance `d` at that sample (the same distance as L\*). If no sample reaches it, the flyer completes the logged pass: D_stop = the last `d`.
- **Danger:** the true error |e| > W/2 at any sample from the entry up to and including the stop, or the flyer's log ends (it left the e_stop corridor) before its stop. The flyer was out of the corridor without knowing it.
- **Safe distance S** = D_stop if no danger, else 0 (a flight that left the corridor unknowingly counts as lost).
- **Timeout baseline (PX4 / ArduPilot style):** E0 (PX4-style filter) stops a fixed time T_to after the entry, whatever its covariance. T_to = the autopilots' default dead-reckoning limits (filled 2026-11-30 before computing; from the source code, as the documentation pages could not be read in full):
  - **PX4: 5 s.** `EKF2_NOAID_TOUT` "Maximum inertial dead-reckoning time … before the EKF will report the horizontal nav solution as invalid", default 5000000 µs, range 0.5–10 s (`src/modules/ekf2/module.yaml`, PX4-Autopilot `main` at b5f21ea).
  - **ArduPilot Copter: 30 s.** `FS_DR_TIMEOUT` "DeadReckoning is available for this many seconds after losing position and/or velocity source. After this timeout elapses the EKF failsafe will trigger in modes requiring a position estimate", default 30, range 0–120 (`ArduCopter/Parameters.cpp`, ardupilot `master` at 3bcbc4c); `FS_DR_ENABLE` default RTL.
  - Danger and S as above.

## Flyers

- **Ours: E2** (S3's flyer). **E2 v2 takes its place only if S3b PASSES** (fixed now, before either result).
- **Competitors:** E0 (PX4), IAE-R, IAE-R(s), VB, VB(s), each with its own-covariance stop.
- **Logged, not judged:** E1h q ×10, E1hd, E1h, e2d, E2 v2 (if not judged), the timeout baselines.

## Reading (`sd_summary`; `env_matlab_run('summarysd')`)

Per class and W:
- the danger rate (share of flights in danger), per flyer;
- the median D_stop and the mean S, per flyer;
- ours − best competitor in S (best = the largest mean S among the 5 competitors): paired Hodges–Lehmann shift with 95 % CI (`wsr_hl`), and the ratio of means.

## Rules (fixed now)

- **R1, safer:** ours' danger rate ≤ 10 % (twice the nominal 5 %) **and** lower than every competitor's, in at least 5 of the 6 (class, W) points.
- **R2, farther safely:** ours' mean S / the best competitor's mean S ≥ 1.10 **and** the HL shift's lower 95 % bound > 0, in at least 4 of the 6 points.

**SD PASS = R1 and R2** → this is the first number of C1; then the full S4 (class map, calibration, held-out check).

**SD FAIL** → STOP; hypotheses only; the user decides.

## Logged, not judged: every flyer may be less (or more) confident (added 2026-11-30, before any number)

- **The user's question:** what if the drone is made deliberately less confident than reality?
- **Sweep:** each flyer scales its own bound by c ∈ {0.5, 0.75, 1, 1.5, 2, 3, 4} (c > 1 less confident).
- **Printed:** per flyer, class and W, the largest mean safe distance among the c with danger ≤ 5 %, and that c.
- **Status:** in-sample (c chosen on the same segments), so it gives every flyer the same fair chance but is not a claim. S4 chooses c on calibration segments and tests on held-out ones. R1, R2 are unchanged.

## Pilot

`sd_summary` is run on the pilot files (S3b's Octave pilot, under S3's names) before it goes to the user, to check it reads and computes; no number from it is reported.
