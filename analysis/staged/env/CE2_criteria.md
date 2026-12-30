# CE2 criteria: E1hd's ceiling on the G3f seeds. Where is E1hd still short, and why?

Written before any CE2 flight beyond the pilot. The user, 2026-11-18: there is still a ceiling to reach, so improve up to it before the decision run, and find the problems so the algorithm has no flaw ("dành tgian cải tiến hết kịch trần … phải tìm được vấn đề"). This stage is a **diagnosis, not a gate**. The block-G decision run waits.

## Why again

CE measured the ceiling for E1h. Since then E1hd added two things:
- the rehearsal choice of the gust model;
- the learned drift correction.

The remaining gap, and its split between the drag and the state at the loss, must be measured for **E1hd itself**.

## The oracles (truth for the measurement only; never an estimator)

| flyer | oracle |
|---|---|
| `e1hdo_d` | E1hd, with the truth drag law at the calibration time, as OHR's drag oracle. The rehearsals and the learned drift then run with the true drag |
| `e1hdo_dwb` | E1hd, with the truth drag, and at the loss the wind (10 s low-pass, gust 0), accelerometer bias and tilt set to the truth, with the covariance they imply (as OHR's `e1ho_dwb`) |

For `e1hdo_dwb`:
- its rehearsal choice of the gust model is kept;
- its learned drift correction is **off**, since the state it would correct is then known;
- disclosed: its gust-state covariance at the loss uses the measured intensity, not the chosen candidate's.

## Flights (`ce2_cells`, `ce2_jobs`; set `ce2`)

- G3f's 6 cells × seeds 92401–92450, paired with E1hd (set `rd`) and the nine competitors' G3f flights.
- 2 × 300 = **600 flights** on the user's MATLAB.

## Reading (`ce_summary` with E1hd as the flyer under test; fixed now)

**Ratios.** Exactly CE's, with E1hd in place of E1h:
- E1hd / best;
- ceiling / best;
- ceiling / E1hd;
- drag / E1hd;
- ceiling / drag.

**Labels.** CE's labels and 1.15 threshold:
- ROOM / AT CEILING / BEYOND / UNCERTAIN per cell;
- where E1hd is behind: DRAG / STATE / AFTER THE LOSS / UNRESOLVED.

**What follows.**
- The part with the largest remaining share (drag / E1hd, or ceiling / drag) in the cells where E1hd does not win is the next target. A change against it gets its own criteria.
- A cell where ceiling / E1hd has its CI upper bound below 1.15 is **at the ceiling for E1hd**: nothing more is sought there.

## Pilot (seed 92401, light wind, low vibration; `CE2_pilot.txt`)

Purpose:
- both oracles fly;
- `e1hdo_dwb`'s drift correction is off and its state is reset at the loss;
- the run time.
