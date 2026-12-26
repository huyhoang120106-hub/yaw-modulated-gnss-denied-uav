# RP survey of public Pixhawk 4 flight logs (2026-12-23): **NOT ENOUGH**

Criteria: `RP_survey_criteria.md` (commit 71b2a79, before any log was opened). User: "Khảo sát log PX4". Counts only: no estimator was run. Per log: `RP_survey.csv`.

**Verdict.** 14 of 120 sampled vehicles have a usable flight: 0.117, 95 % [0.071, 0.186]. With 496 vehicles in the pool that is at least 35 vehicles, about 58 expected; the rule asks for at least 80.

| | |
|---|---|
| index | 505638 public logs; 3724 candidate Pixhawk 4 logs of 803 vehicles; 496 vehicles with >= 2 logs |
| opened | 240 logs of 120 vehicles (60 dev, 60 test); none failed to download or parse |
| usable | 23 logs (17 different files): dev 8 vehicles, test 6 vehicles |
| length of the usable windows | >= 300 s: 22, >= 420 s: 17, >= 600 s: 15 of 23; median speed 4.9 m/s |

**Why logs fail** (a log can fail several rules; U0 and U1 hide the later ones):
- U0, a topic is missing: 45. In 35 of them GNSS is not logged at all. All 35 were opened again and their topics listed: only a local position or camera odometry, so they were flown without GNSS, not misread.
- U1, no 240 s in the air with good GNSS: 54.
- U4, less than 60 s above 3 m/s: 82 (mostly hover). The largest single reason among the logs that reach it (26 fail only this).
- U2, GNSS logged below 4 Hz: 61. U3, IMU rate or gaps: 37. U5, clipping: 34. U6, GNSS jumps: 0.

**Also seen**
- 43 of the 120 vehicles have the same file uploaded twice. "At least 2 logs" in the index therefore overstates the vehicles with two flights. The verdict counts vehicles and does not depend on it.
- Dev vehicles, 14 usable logs: a constant wind with a linear drag explains 62 / 91 / 96 % (p10 / median / p90) of the measured horizontal acceleration; wind 1.2 / 3.0 / 6.1 m/s, drag 0.10 / 0.20 / 0.24 1/s.
  Where a log is usable, wind and drag are visible. This selects nothing and says nothing about E2.
- The tool's count and an independent recount agree (23 logs, 14 vehicles).

**Consequence (criteria Section 3).** With Pixhawk 4 logs alone there is no real-flight comparison of the whole E2 with PX4. The paper keeps the Matrice 100 result (`RL.md`, wind law only) and states the limit.

**Possible next step, needs the user.** A new survey with its own criteria: the same rules U0-U6 and the same threshold on Pixhawk 6C and 6X logs (index: 495 and 561 vehicles with >= 2 logs). Price: another IMU than the simulated drone's,
so the noise values must come from those sensors. At the same share of usable vehicles (HYPOTHESIS, not surveyed) about 120 more vehicles would be expected.
