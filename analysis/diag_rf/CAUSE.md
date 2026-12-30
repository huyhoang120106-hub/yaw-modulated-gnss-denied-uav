# Why is E2 about twice as far off on real recordings as in simulation? (2026-12-28, exploratory, development half only, nothing flown)
User: "Tìm nguyên nhân lệch". 287 outages, 103 vehicles of the RF development half; for comparison 40 recorded simulated flights (dev, strong wind, block of `rec5`). The RF test half and S8 were not touched, E2 v5 is unchanged. Scripts and output: `gap/`.

**Method.** The replay was ported to compiled Python (`gap/port.py`). Check: the constant-law twin gives the official 40 s errors with a median ratio of 0.999 (10-90 %: 0.97-1.02); E2 0.996 (0.84-1.21; its law is held at the last identified one). The drag fit equals the Octave function on 18 fits. Then one thing at a time is made known after the cut, taken from the same filter with GNSS left on (hindsight, diagnosis only).

| Known after the cut | Real: error at 40 s, ratio to E2 [90 %] | Simulation |
|---|---|---|
| nothing (E2) | 24.8 m | 11.4 m |
| heading | 0.96 [0.93, 0.98] | 0.93 |
| **roll and pitch** | **0.54 [0.50, 0.59]** (13.5 m) | 0.94 (10.7 m) |
| attitude and sensor biases | 0.33 [0.29, 0.36] (**8.1 m**) | 0.83 (**9.5 m**) |
| horizontal wind | 0.38 [0.35, 0.42] (9.5 m) | 0.33 (3.8 m) |
| no drag measurement at all | 1.93 [1.72, 2.17] | 2.50 |

1. **The extra error is in roll and pitch.** With attitude and biases known, real and simulated errors are alike. Gyro-only tilt error after 40 s: median 1.08 deg real, 0.55 simulated; at 10 s the worst tenth reaches 1.4 deg against 0.4. It grows after the cut (a one-time hindsight correction of tilt and gyro bias at the cut gives only 25.6 -> 22.5 m) and follows motion (rank correlation with largest tilt 0.67, rotation 0.60), not vibration (0.10). Caveat: the reference tilt can also absorb accelerometer errors, so this is "tilt or lateral accelerometer", not proof against the gyro alone.
2. **Real gusts are about 2.1 times stronger at the same mean wind** than in the S7 segments (learned sigma 0.73 against 0.34 m/s below 2 m/s, 1.11 against 0.54 at 6-9 m/s). Observed wind anomalies mostly stay fixed to the ground when the drone turns (real wind): about 3/4 in hover, 2/3 in motion; the rest turns with the airframe (false wind of the drag model).
3. **Simple cures do not lower the error** (one outage per vehicle, 103): gyro noise x 3 / 10 / 30: 1.01 / 1.04 / 1.14; GNSS velocity noise 0.3 m/s (PX4 default; E2 uses 0.058) 1.01 [0.94, 1.08]; accelerometer noise x 30 1.00 [0.94, 1.06]; also estimating gyro and accelerometer scale and cross-axis 0.96 [0.89, 1.04].
4. **The noise settings do repair the self-report:** 0.3 m/s GNSS velocity noise takes the share inside the own 95 % ellipse from 76 to 81 %, accelerometer noise x 30 to 82 %. A lead for a later version; it was looked for on these data and needs new ones.
5. **Learning the wind does not pay even when the tilt is right.** Constant / learned error: 0.99 [0.91, 1.07] as flown, 0.95 [0.89, 1.03] with roll and pitch known, 0.92 [0.87, 0.96] with attitude and biases known. **This refutes the hypothesis of `WHY_LEARNING.md` item 3** that the sensor error hides a benefit of the learned law.

6. **A drone cannot learn much of this from its own flight** (2026-12-29, `gap/learnimu.py`, 332 outages, 140 logs). Gyro bias, scale, cross-axis and acceleration sensitivity fitted on the minutes before the cut: gyro-only tilt error after 40 s 0.98 deg against 1.13 with the bias alone (median), better in 56 % of outages. Too little for a new main contribution.

**For the paper:** the real-recording part supports the whole filter against the published rivals and names roll and pitch drift as the main gap between simulation and reality; it gives no support to the learned law. The S8 gain of the learned law stays a simulation result. All of the above is exploratory: many looks, no correction, development data.

**The case below was tested on unseen stretches and did not hold (0.983 [0.872, 1.090]): `analysis/staged/env/SS.md`.**

## A specific case (user 2026-12-29: "neu xet 1 truong hop cu the thi sao"; exploratory, development half only)
Eleven kinds of flight at three times were looked at (`gap/case.py`, `gap/case_output.txt`). One stands out and has a reason: **flights that stay straight and steady after the cut** (heading change < 15 deg, velocity change < 1.5 m/s in 40 s; 60 outages, 42 vehicles). Error of the others over E2 at 40 s: no learning (S7 law) 1.12 [1.03, 1.23], IAE 1.40, Crocoll 1.60. When the drone turns and manoeuvres it is 0.93 [0.89, 0.98]: learning is harmful there.
- Why it could be real: it is the mission of the simulation (S8 flies straight after the loss), and the sensor errors that swamp the wind grow with motion (items 1 and 3).
- Why it is not yet a result: found after looking at 11 kinds x 3 times; at 20 s and 60 s it is 1.05 [0.94, 1.18] and 1.04 [0.96, 1.16], no clear gain.
- A test would need new vehicles, a rule for "steady" that does not look at any filter, and the rule written first. The RF test half was not looked at for this.

## Holding the last velocity (user 2026-12-30, from GateIO's residual idea; exploratory, development half only)
`gap/hold.py`, `gap/hold_output.txt`: position = last GNSS position + last GNSS velocity x time, on the outages where E2 was scored (287 outages, 103 vehicles). Pairing of the cut times, missing samples and the frame were checked.
- **All outages, 40 s:** median 109 m against 23.3 m of E2; hold / E2 2.34 [1.89, 2.89]. Turning or changing speed (227): 187 m against 24.8 m, 4.19.
- **Straight and steady (60):** 2.5 m against 17.3 m of E2; hold / E2 0.19 [0.15, 0.24]. This is so by construction: the group is defined by a velocity that stays the same, and it stays the same because the recorded autopilot still had GNSS and corrected every gust. After a real loss nothing holds the ground velocity (`../staged/env/ENVD.md`, cause hypothesis), so this rule cannot be flown and is not to be put into E2.
- **For the paper:** give it as the simplest baseline, and say that replays of logs flown with GNSS flatter every method that assumes an unchanged ground velocity. The SS test compared two laws inside the same filter, so its reading stands; but no claim about how well a drone could do in steady flight may be drawn from those cuts.
