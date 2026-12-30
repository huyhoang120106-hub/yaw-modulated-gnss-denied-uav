# RP2 survey of public Pixhawk 6C / 6X flight logs (2026-12-23): **NOT ENOUGH**, direction closed

Criteria: `RP2_survey_criteria.md` (commit 9453b85, before any of these logs was opened). User: "Khảo sát 6C và 6X". Counts only: no estimator was run. Per log: `RP2_survey.csv`.

**Verdict.** 23 of 240 sampled vehicles have a usable flight: 0.096, 95 % [0.065, 0.140]. Pool 792 vehicles (double uploads removed): at least 51, about 76 expected; the rule asks for at least 80.

- 480 logs opened (3 above 300 MB skipped): 30 usable, 7 of 208 on Pixhawk 6C and 23 of 272 on 6X; dev 14 vehicles, test 9; 343 minutes of usable flight; median speed 3.0 m/s.
- Reasons (a log can fail several; U0 and U1 hide the later ones): U4 hover 145, U0 topic missing 139, U3 IMU rate or gaps 106, U1 no 240 s with good GNSS 88, U5 clipping 84, U2 GNSS rate 80, U6 GNSS jump 6.
- Dev vehicles, 18 usable logs: a constant wind with a linear drag explains 84 / 91 / 96 % of the measured horizontal acceleration; wind 0.8 / 2.3 / 8.4 m/s (p10 / median / p90).

## Check of the tool (after the counts were seen)
The 132 logs rejected for a missing GNSS or compass topic were opened again.
- **GNSS: correct.** The 100 logs hold no raw GNSS topic (10 of them only a fused global position).
- **Compass: the tool was too strict (bug L41).** It read only instance 0 of `vehicle_magnetometer`; some logs hold another instance or `sensor_mag`. The barometer and the other topics had the same weakness.
- All logs rejected for a topic other than GNSS were read again with every instance accepted (34 here, 10 in the first survey; `experiments/rp/rp_recheck_topics*`): one more usable log here, none in the first survey.
  **Both verdicts stay NOT ENOUGH:** here 24 of 240, at least 54 vehicles; Pixhawk 4: 14 of 120, at least 35.

## What is not done
The two pools together would pass 80 (lower ends 35 + 54). The criteria say in item 1, written before the counts, that Pixhawk 4 vehicles are not added; the rule is not changed after the numbers are known.

**Consequence.** This direction is closed. The paper keeps the Matrice 100 result (`RL.md`: real flights, wind law only) and states that the whole filter is compared with its rivals only in simulation driven by measured wind.
A small study with these logs, labelled as an illustration and not as a comparison, stays possible if a reviewer asks for it; it would need its own criteria, the noise values of three boards and the user's go-ahead.
