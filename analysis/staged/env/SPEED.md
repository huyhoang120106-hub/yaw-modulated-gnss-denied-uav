# SPEED: flying faster after the loss doubles the distance, but for every filter; STOP (2026-12-24)

Run 51490229246 (commit a160ea6, MATLAB R2022b), tag `spd`, 139 dev segments x 33 flyers = 4587 flights, 115 jobs, all green, 02:18-07:13 UTC. Criteria and evaluator committed before the run (1783c0b), unchanged since.
Full output: `SPEED_output.txt`. **Dev numbers: none of them goes into the paper as a result.**

## Verdict (W 20 = +-10 m, judged table)
Mechanics K0-K4, SP0-SP4 PASS.

| rule | value | |
|---|---|---|
| G0 E2's own choice at equal safety | 5 of 139 lost | MET |
| G1 gain over E2 at 5 m/s, lower bound >= 1.5 | 2.05 [1.87, 2.30] | MET |
| G2 lead over the best strategy, lower bound > 1 | IAE 0.975 [0.905, 1.116], VB 1.004 [0.903, 1.129], PX4 1.83 [1.31, 2.04] | **NOT MET** |
| G3 no calibration, at most 11 lost at c = 1 | 11 | MET (at the limit) |
| G4 own choice / E2's best fixed speed (14 m/s) | 0.921 [0.867, 1.023] | LEVEL: self-chosen speed is not a contribution |
| G5 own choice / best constant law | 1.031 [0.945, 1.150] | LEVEL: no claim that learning the law pays at speed |

**STAGE SPEED: STOP.** By the rule: the stage is closed, no speed version, the paper is written on S8.

## Numbers
Mean safe distance at equal safety [m]:

| | 5 m/s | 8 | 11 | 14 | own choice |
|---|---|---|---|---|---|
| E2, W 20 | 98 | 137 | 180 | 218 | 200 |
| best of IAE / VB, W 20 | 83 | 110 | 168 | 206 | 142 |
| E2, W 50 | 171 | 239 | 311 | 407 | 407 |
| best of IAE / VB, W 50 | 122 | 184 | 242 | 311 | 219 |

- W 50 (+-25 m, no rule, descriptive): E2's own choice is 1.31 [1.10, 1.38] / 1.32 [1.11, 1.40] / 1.35 [1.12, 1.44] of the best IAE / VB / PX4 strategy and 1.19 [1.00, 1.30] of the best constant law. It was not the judged width; it may not be promoted to one now.
- Where the lead goes (own code, scales in-sample): E2 / best of IAE and VB at the same speed is 1.17, 1.26, 1.06, 1.02 at W 20 (E2 stops 20, 17, 16, 15 s after the loss) and 1.41, 1.29, 1.29, 1.29 at W 50 (34, 29, 28, 29 s).

## What it means
- VERIFIED (dev): speed is a large lever, about 2 at +-10 m and 2.4 at +-25 m, and it belongs to every filter.
- HYPOTHESIS: E2's lead comes with the TIME since the loss. In the first 15 s or so the inertial sensors carry every filter and the wind law hardly matters; it matters from about 20-30 s on. At 14 m/s the +-10 m stop comes after 15 s, before the law can pay.

## Faults and limits
- **PX4 is not measured fairly here.** Its reference waited for it (PX4's own rule, 2 m error) for a median 30-53 s against 6-20 s for E2; at 5 m/s 41 of 139 flights (the same in `_cm` and `_hd`) waited 36 s or more still inside the GNSS zone, missed the mission's entry deadline (about 180 s after the speed decision; `reenter_max`, the mission's own value, not changed for this stage) and count as lost.
  At W 20 no PX4 strategy is at equal safety. The PX4 row of G2 must not be quoted. IAE and VB also waited longer (52-84 s) than E2.
  Likely cause (HYPOTHESIS): the simulated position controller has no integral action, so a filter that does not hand it the wind leaves a standing error; a real PX4 has a velocity integrator.
- These faults work against the rivals. The verdict (E2 not ahead) therefore does not depend on them.
- Fixed-point wind, drag extrapolated above 10 m/s airspeed, no battery model: as in the criteria, Section 8.

## Independent recheck
`analysis/diag_next/spd_indep.py` (own code, numpy, no import from the evaluator): the mean distance and the lost count at c = 1 are identical for the 17 strategies printed. With one in-sample scale per strategy the W 20 ratios are 2.06 (E2 at 5 m/s), 0.98 (IAE), 0.98 (VB), 1.03 (constant law): same reading.

## Debate: SPEED, result, 2026-12-24
- Optimist: E2 doubles its distance and keeps 1.3 at +-25 m, with its own bound uncorrected at the 5 % limit.
- Skeptic: the judged width was +-10 m, written first, and there the lead is gone. "Fly faster" is known and helps everybody. +-25 m was chosen by nobody beforehand as the judge.
- Methodologist: paired flights, same truth, scales cross-fitted by day, rivals at their best speed after the fact; the waiting reference hurt the rivals, which only strengthens the STOP.
- Supported: speed is a common lever. Not supported: any speed claim of E2's own. Decision input: close the stage.
