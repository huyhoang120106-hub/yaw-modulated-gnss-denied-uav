# CE criteria: the ceiling on G3f's own flights. Is there room to win, and what blocks E1h?

Fixed before any CE flight beyond the pilot. The user, 2026-11-17: the algorithm must win; that is the core ("cái qtrong là thuật toán phải thắng … vấn đề cốt lõi ở đấy"). Before any change to E1h, measure where winning is possible and what makes E1h lose ("làm đi").

This stage is a **diagnosis, not a gate**. RT (`RT_criteria.md`) is on hold, and no RT flight has been run.

## Why

- G3f: E1h is behind IAE-R / VB at low vibration (−13 to −20 %) and ties in moderate wind.
- OHR measured E1h's ceiling, but on other seeds (block D), so it cannot be paired with the competitors.

The questions:
1. Per cell, is the best competitor below the ceiling (**room to win**), or at it (**nobody can win there**)?
2. Where E1h is behind, is it the **drag** or the **state at the loss** (wind, bias, tilt) that blocks it?
3. Does a competitor fly **beyond** E1h's ceiling? If so, something after the loss (not the information at the loss) is better in it.

## Flights (`ce_cells`, `ce_jobs`; set `ce`)

- The two OHR oracles, **unchanged** (`OHR_criteria.md`), fly G3f's 6 cells and **G3f's seeds 92401–92450** (dev block E):
  - `e1ho_d`: the truth drag law at the calibration time;
  - `e1ho_dwb`: the truth drag law plus the state at the loss (the best predictor of the coming wind, the truth accelerometer bias and tilt, with the covariance they imply).
- So each oracle flight is paired with E1h's and the nine competitors' G3f flights: same seed, cell, wind and vibration.
- 2 × 6 × 50 = **600 flights** on the user's MATLAB.
- The oracles use truth for the measurement only. They are never an estimator.

## Reading (`ce_summary`; fixed now)

**What is computed.**
- L*_W exactly as G3f, including the speed-fault rule. W = 20, 50 m.
- The best competitor per cell and W, as G3f: the largest median of the nine.
- Per cell and W, paired HL ratios with 95 % CIs.

| ratio | meaning |
|---|---|
| E1h / best | G3f's comparison, repeated |
| **ceiling / best** = L*(e1ho_dwb) / L*(best) | the room above the best competitor |
| ceiling / E1h | E1h's room |
| drag / E1h = L*(e1ho_d) / L*(E1h) | the drag's share |
| ceiling / drag = L*(e1ho_dwb) / L*(e1ho_d) | the state's share, once the drag is right |

**Labels per cell** (the 1.15 threshold as OHR):

| label | condition |
|---|---|
| **ROOM** | ceiling / best has its CI lower bound above 1.15 at both W |
| **AT CEILING** | its CI upper bound is below 1.15 at both W |
| **BEYOND E1h's CEILING** | its CI upper bound is below 1 at either W: the competitor does better than E1h with perfect information at the loss, so its advantage comes after the loss |
| **UNCERTAIN** | otherwise |

**Where E1h is behind** (E1h / best with its CI upper bound below 1, at that W), the blocking part:
- **DRAG** if drag / E1h has its CI lower bound above 1.15;
- **STATE** if ceiling / drag has its CI lower bound above 1.15;
- **AFTER THE LOSS** if neither, and the cell is BEYOND E1h's CEILING;
- **UNRESOLVED** otherwise.

**Also printed:**
- the medians of all twelve flyers;
- losses of control;
- the lost-control counts of the oracles.

**What follows.** A change to E1h is designed only against the part named here, and only where there is ROOM or BEYOND. It is fixed in its own criteria before any flight.

## Pilot (pilot seeds 92101–92102, light wind, mid vibration; `CE_pilot.txt`)

- The two oracles fly on the G3f pilot seeds and pair with the G3f pilot files (`g3fpilot_*`).
- Purpose:
  - no error;
  - `ce_summary` runs on real files;
  - the run time.
