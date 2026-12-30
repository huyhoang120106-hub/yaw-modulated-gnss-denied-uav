# REH: rehearsed outages set the stop, stage 1 (rules written 2026-12-30, before any rehearsal is replayed)
User, 2026-12-30: "nhung da du manh chua ..." and, after the proposal, "Chay tap mat GPS". Exploration that led here: `../../diag_rf/REHEARSE.md` (one or two earlier outages per flight, development vehicles).

## 1. Question
While GNSS is still there, a copy of the filter runs for a while without it, several times. Does what the drone learns about **its own bound in this flight** let it fly longer after the real loss, at equal safety, than one safety scale for all drones?
The filters are not changed. The rehearsals only set the scale of the stop rule. (Goodall 2009 uses simulated outages to tune the filter; this is another use.)

## 2. Data: development half of RF only
- **Real losses (targets):** the 287 outages of 103 development vehicles that calibrated `RF_scales.json` (rules R7, R8, V3 as there). Their rows are the committed `RF_dev_outages.csv.gz`; they are not chosen again.
- **Rehearsals of a target at time c:** cuts at c - 60 s - 30 s i, i = 0 ... 7, as long as the flight before the cut lasts at least 150 s (half of R7's 300 s). Each lasts at most 60 s, so every one has ended when the target begins. 4 to 8 per target. Two may overlap: the drone runs two copies.
- A rehearsal of a filter counts when the filter followed GNSS before it (V3: 95 % of the errors within 3 m) and the compass was usable (R8). The drone can check both itself.
- Replay: the frozen RF code (`RF_freeze.json` must match), another table of cuts (`experiments/rp/reh_fetch.py`). No log that no filter has seen is opened; the RF test half stays closed.
- Filters: E2 and the variant of each family that was stronger on the development half (`RF_scales.json`, +-10 m): `e2cm5, e0cm5_dev, iaer1005, vb5_q05, e0p_def, crc5x_pool`.

## 3. The rule that uses the rehearsals (fixed now, the same for all filters)
- **Needed scale** of an outage: the smallest scale 0.1 ... 10 of the filter's own 95 % radius from which on it would have stopped before the error passed W/2.
- Target with n rehearsals: z = n/(n + 1.4) x (mean of ln(needed scale) over them - mu), mu = mean of ln(needed scale) over the calibration outages. 1.4 = (1 - 0.42)/0.42 from the share of the spread that belongs to the flight in the exploration. Nothing else is tuned.
- The drone stops when c x exp(z) x own radius reaches W/2. One scale for all = the same with z = 0. c is the only calibrated number in both.

## 4. Measure
- For an allowed loss p, c is the smallest value with at most floor(p n) lost outages. Mean safe time = mean of the stop time, 0 for a lost outage, 60 s at most.
- **Primary: E2, +-10 m: G = mean safe time with rehearsals / with one scale, both averaged over p = 2, 3, 4, 5 %** (one level would hang on one or two outages). 90 % interval: 400 bootstrap samples of vehicles, c found again in each.
- **Safety out of sample:** 10 folds of vehicles, 20 times, c and mu from the other nine at p = 3 %; share lost in the fold left out.

## 5. Checks (any FAIL: nothing is judged)
| | |
|---|---|
| C1 | the replay code is the frozen one; the targets of the first 5 logs, replayed again, equal the committed RF rows (e20, e40, g20, g50) |
| C2 | no GNSS sample reached a filter after a cut |
| C3 | every planned (cut, filter) has one row; every target has at least 3 usable rehearsals of E2 in 95 % of the cases |
| C4 | control: rehearsals taken from other vehicles (20 random assignments) give G < 1.05 on average, else the evaluator leaks |

## 6. Reading
- **GO:** G >= 1.15 and its lower bound > 1.00, and at most 5 % lost out of sample. Then stage 2 is written: the same rule, frozen, judged once on vehicles no filter has seen, as a **primary** result. The user is asked before it.
- **STOP:** anything else. Rehearsals are then no main contribution; the paper is written with what there is.
- Why 1.15: a blind test with about 100 vehicles has an interval of about +-0.10 to 0.12 (the exploration), so a smaller gain could not be shown there.

## 7. Printed beside it, no reading
+-25 m; the other filters; G with only the last 1, 2, 4 rehearsals; rehearsals of the same vehicle's other flight in place of this one's; a stop after c x the geometric mean of the times inside W/2 (no covariance used); E2 with rehearsals against each rival with rehearsals.

## 8. Limits known now
- In the recorded flights the autopilot still had GNSS, during the rehearsals and after the "loss".
- Development vehicles: the result decides whether stage 2 is worth it. It is not a result of the paper.

## 9. Amendment of check C1 (2026-12-30, user: "Sửa C1 rồi chấm"; written after C1 failed and before any G was computed)
- Why: C1 asked for equality to 1e-9 m between replays on different GitHub machines. Another processor type moves the position error by millimetres (at most 0.017 m); every value used to judge was identical (`REH.md` Sections 2 and 3).
- C1 now: `g20`, `g50`, `tout20`, `tout50`, `pre95`, `mag_sd` of the 78 rows are **identical** (new: before, only the first two were compared) and `e20`, `e40` agree within **0.05 m** (0.5 % of the 10 m tolerance).
- Planted tests: 0.02 m passes; 0.10 m, a missing value, one stop time moved by one epoch, and any change of the other exact columns fail.
- Nothing else changes: same table, same measure, same GO and STOP. It is judged once.
