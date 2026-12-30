# SS criteria: does learning the wind lower the drift when the drone flies straight and steady after the loss? (user 2026-12-29: "Kiểm bay thẳng đều")

Written before any filter has seen a cut or a log used here. E2 v5, all rivals, the replay code, the start setting and the constants are those of RF, unchanged (`RF_criteria.md`, `RF_freeze.json`). Recorded flights, replayed: never called a flight test.

## 1. Why, and what is already known
- On the RF test half learning did not help (constant law / E2 = 0.94). A look at the RF **dev** half (11 kinds of flight, 3 times each; `analysis/diag_rf/CAUSE.md`) showed one kind with a gain: flights that stay straight and steady after the cut, 1.12 [1.03, 1.23] at 40 s, 60 outages of 42 vehicles, but 1.05 and 1.04 at 20 and 60 s.
  Found by looking, so it is a hypothesis only. The RF test half was not looked at for it.
- Why it could be real: the attitude error that swamps the wind grows with manoeuvres, and the mission of S8 is straight flight after the loss.

## 2. The outage
- **Steady, a rule on the drone's own log, no filter output:** in the 40 s after the cut the logged heading stays within **15 deg** of its value at the cut and the logged horizontal GNSS velocity within **1.5 m/s** of its value at the cut (the two limits of the look on dev; not moved). Hover counts; hover and moving (mean speed below / from 1 m/s) are also printed apart.
- Rules U0-U7, R7 (300 s before the cut, movement, 60 s after it) and R8 (compass, 20 deg) as in RF; no gap above 0.5 s between fixes in the 40 s.
- **Cuts by rule:** the candidates are every second of the usable window; from the earliest steady one on, the next at least 100 s later. If a flight has more than three: the first, the middle one and the last. At most 2 flights per vehicle.

## 3. Stage D, development vehicles (first; can end the idea)
- The dev logs of RF again, only steady cuts **at least 60 s away from every old cut** (their outage was never looked at). All ten filters on GitHub.
- **Measure, one:** error at 40 s, constant law / E2, mean of logs, every vehicle once; the constant law is the better of `e0cm5_pool` and `e0cm5_dev` on these outages.
- **GO if the ratio is at least 1.05, otherwise STOP:** no new log is given to a filter and learning the wind is dropped as a main contribution. (Vehicle spread 0.37 in the log, about 41 vehicles: a true gain of 1.12 passes with probability 0.87, no gain at all with 0.20.)
- The same vehicles as in the look, at other times: this step can end the idea, not prove it.

## 4. Stage T, the judgement, once
- **Vehicles, all judged, no dev half:** (A) every vehicle of the index of 2026-12-23 that no filter has seen, and (B) the vehicles of the RF test half, **only with logs that were never opened**. B's flights are new, but its vehicles gave the 0.94 of Section 1; both groups are also printed apart. Vehicles of the RF dev half are out.
- Logs of at least 360 s, not opened before, per vehicle in the order of `random.Random(92106)`, until two flights have a steady cut or 20 logs are opened.
- **At least 60 vehicles after R8 and V3, otherwise STOP** and no comparison is printed (80 % power for a gain of 1.13; for 1.07 only 40 %).
- V2, V3 (3 m, at most 10 % dropped) and complete tables as in RF. Code, this file and the counted table are frozen (`SS_freeze.json`) before the first judged log reaches a filter.

## 5. Reading, fixed now (90 % bootstrap over vehicles)
| the measure of Section 3 on Stage T | reading |
|---|---|
| lower limit above 1 | **LEARNING HELPS** in straight and steady flight on recorded real flights; the paper gives the ratio, this rule, and the 0.94 of all flights beside it |
| upper limit below 1 | **LEARNING HURTS** |
| otherwise | **NOT SHOWN**; learning the wind is not a contribution on real flights and the paper says so |
- Printed beside it, no reading: 20 and 60 s; hover and moving; groups A and B; without R8; E2 against IAE, VB, PX4 and Crocoll; share of outages inside E2's own 95 % ellipse; both constant laws.
- One judgement. No second definition of steady, no second pool, no change of E2 after it.

## 6. What it cannot show
The owners chose to fly steadily; the filter did not steer. Nobody measured the wind. A gain here says nothing about turning flight, where the look on dev had 0.93.

## 7. Expected (HYPOTHESIS)
A gain found by looking at 33 numbers usually shrinks: 1.00-1.08 on new flights. NOT SHOWN is the more likely end.
