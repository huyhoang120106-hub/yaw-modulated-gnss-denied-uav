# G3d criteria: E1g against the competitors, each exactly as its source defines it

Committed as final with the code before any G3d flight, after a pilot on pilot seeds (below). The user set the principle on 2026-11-14:

> each competitor runs its own algorithm as its paper or manual does; ours runs ours; then all are compared on the same new set of flights.

That replaces G3c, which mixed sources:
- khgm is our own earlier candidate, not a published method;
- kdall did not follow its paper's initialisation;
- E0 was calibrated while kdall and khgm were not.

The gate and its threshold are those of `E1_gates.md` G3, unchanged.

## Competitors (sources in `LIT_competitors.md`)

| id | source | what the source does | how it is implemented here |
|---|---|---|---|
| **E0** (`e0p`) | PX4 user guide, "Using the ECL EKF", drag fusion (read 2026-11-14) | wind from drag fusion. EKF2_BCOEF_X/Y and EKF2_MCOEF are **tuned from a log** before use (fly forwards / backwards / left / right, run PX4's script). Accelerometer noise and the wind process are parameters at their defaults | E0-std (PX4-style 33-state drag-fusion EKF) with the drag **calibrated by the batch fit** (`e1g_dragfit`, standing in for PX4's script) and held. Noise and gust parameters at their defaults |
| **A2** (`linc`) | Abeywardena et al., IEEE RAM 20(4) 2013 (read); Leishman et al., IEEE CSM 2014 | a **linear** drag coefficient **calibrated offline and held constant**; **no wind model** | E0-std's core with the drag form forced linear, calibrated by the same fit, held. Wind states held at zero. Noise at defaults |
| **kdall** (`kdv`) | Khaghani & Skaloud, Robotics and Autonomous Systems 106 (2018) 152–164 (read in full; the user's PDF) | aerodynamic parameters are **filter states, constant (no process noise)**, starting from the identified values with **10 % (1σ) initial uncertainty**, estimated **throughout**, **no positivity bound**. Wind a random walk, no gust model. IMU noise from specifications | E0-std's core. The drag scale is a free state with no process noise, starting from the calibration with σ 0.10, from the moment that prior exists (the calibration, t = 65 s), with no bound. Noise at defaults |
| **E1g** (`e1g`) | the user's estimator | calibration; noise awareness; measured gust intensity | as in G1c / DR |
| E0+noise (`e0c`) | ablation | E0 plus E1g's accelerometer-noise awareness, no gust measurement | **reported only** |

**Deviations from the sources** (all in the competitors' favour or neutral, and disclosed):
- **kdall's process model.** The paper's model is a full vehicle dynamic model driven by control inputs (rotor speeds). The 2D simulator has no rotor speeds, so kdall here is "VDM-style": E0's drag model with parameter learning. **In 3D (B3a has rotor speeds), kdall is implemented as the full VDM of its paper** (PLAN_v4).
- **kdall's wind model** is E0's (random walk plus a Gauss–Markov gust state), not a pure random walk. This is at least as good for it in turbulence.
- **E0's calibration** uses the same fit as E1g, not PX4's own script.
- **A2's calibration** is done in flight (figure-eight), not in a Vicon room.

The drag-scale states now scale the linear term as well (G3b code). This is inactive for E0-std's own default model (D1 = 0).

## Flights (`g3d_cells`, `g3d_jobs`)

- **6 core cells:** light (MoTUS) and moderate (WFIP2) × vibration 0.15 / 0.85 / 2.2 m/s², all with the per-seed realistic truth drag law (`tdb2a`). Speed 5 m/s, heading held, branch 300 s after the loss, e_stop 1000 m.
- Every estimator flies its own flight with the same seed, wind, vibration and drag law.
- **Seeds 92133–92182, N = 50.** These are the seeds of the withdrawn G3 / G3b / G3c; no result of any of them was read.
- 6 × 5 × 50 = **1500 flights** on the user's MATLAB.

## Safe distance and decision (`g3d_summary`; fixed now)

- **L*_W** is the true ground distance flown from the loss until the flying estimator's error first exceeds W/2, for W = 20 and 50 m. The 1 Hz log is interpolated, and a flight with no violation is censored at the branch end.
- A loss of control after the loss ends L* there. **A loss of control before the loss gives L* = 0 for that estimator only.** For the log ratio, L* = 0 is floored at 1 m.
- Per core cell and W:
  1. the **best competitor** is whichever of **E0, A2 and kdall** has the largest median L*_W;
  2. compute the paired Hodges–Lehmann ratio L*_W(E1g) / L*_W(best), with a 95 % CI (Wilcoxon signed-rank on the log ratios);
  3. **PASS** if the lower CI bound is above 1.
- **DECISION G3d: PASS** if all 6 cells pass at both W and no file is missing. Otherwise **FAIL**.

Also printed:
- the medians of all five;
- E1g's ratio against each competitor;
- the ablation ratios E0+noise / E0 and E1g / E0+noise;
- the losses of control per estimator.

A FAIL is reported with hypotheses only.

## Pilot (disclosed; pilot seeds 92101–92104, not G3d seeds; `G3d_pilot.txt`)

40 flights: 5 flyers × light, moderate × 4 seeds at 0.85 m/s². Their purpose is to see the process before the large run:
- each estimator flies;
- the calibration forms;
- kdall's scale;
- losses of control;
- the summary on real files.

**Nothing in this file or the code was changed after the pilot.**

### Pilot findings (development; `G3d_pilot.txt`)

| finding | detail |
|---|---|
| every estimator flies | E0, A2, E1g and E0+noise never lost control |
| calibration form | linear in most flights, quadratic in a few |
| **kdall (as published)** | its free drag scale **collapses to about 0 (−0.02 … 0.17) during the GNSS phase in all 8 flights**; it then lost control 7–14 s after the loss in 5 of 8. This is the published method's behaviour here (constant parameter states, no bound, default noise), not a coding fault. The scale moves only through the filter's updates, and the code path is the one that ENV1b / ENV1d exercised. It counts as is, under the rule above |
| **A2** (no wind model) | fails within a few metres in moderate wind (median L*_20 1 m), as expected for a still-air method |
| E1g and E0+noise | the longest safe distances in the pilot; the ablation suggests both new parts contribute |
| `g3d_summary` | runs on the real files; it gives an HL ratio only from 5 pairs, so the 4-seed pilot prints NaN |
