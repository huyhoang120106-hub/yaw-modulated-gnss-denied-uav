# G3 criteria: does E1g fly farther without GNSS than the existing estimators? (closed loop)

**WITHDRAWN by the user on 2026-11-14, before any result was seen** ("dừng g3 lại, phải đúng nhiễu thực tế mới chạy"). RV1 showed the simulated vibration levels are 3–8× below real Pixhawk 4 vehicles (`RV1.md`). G3 will be re-specified after RV1b and the improved gust measurement. No G3 number is reported.

Committed with the code before any G3 flight. The user asked for this step on 2026-11-14 ("làm đi", after E1a / G1b PASS). The gate is G3 of `E1_gates.md`, with its threshold unchanged. All flights run on the user's MATLAB R2022b.

## Flights (`g3_cells`, `g3_jobs`)

- **Closed loop:** every estimator flies its own flight from take-off, with the same seed, wind, vibration and path. Heading held, 5 m/s (PX4 MPC_XY_CRUISE), branch of 300 s after the loss (1500 m, far beyond the safe distances of P2), e_stop 1000 m.

| flying | bank on its flight |
|---|---|
| E0-std (`std`, PX4-style, drag scale fixed) | none |
| kdall (A4, drag scale estimated over the whole flight; the published VDM-style design) | none |
| khgm (drag scale held, gust intensity chosen from the GNSS-phase likelihood, ENV-G) | its components khg025 … khg4 |
| **E1g** (ours: drag scale from calibration and held; measured gust intensity; noise-aware R; `E1a_criteria.md`) | E1g; E0 passive |

- **Cells:** light (MoTUS) and moderate (WFIP2) × vibration `base`, `vp015`, `vp085`.
- **Core:** the `vp015` and `vp085` cells (4 cells). These are the post-filter vibration range of the 20 real PX4 vehicles of B2a. A vehicle without vibration (`base`) does not exist in practice ("mọi thứ thực tế", user, 2026-11-13). The 2 `base` cells are reported only. This choice is made now, before any flight.
- The GNSS velocity is in every flight's sensor stream. Its draws come after all others, so it does not change the other estimators' flights. Only E1g reads it.
- **Seeds:** dev 92133–92182, N = 50. They were never flown: reserved for the withdrawn E1a set K.
- **Size:** 6 cells × 4 flying estimators × 50 seeds = 1200 flights.

## Safe distance (`g3_summary`)

**L*_W** is the true ground distance flown from the position at the loss until the flying estimator's position error first exceeds **W/2**, with W = 20 and 50 m (the P2 corridors).
- The 1 Hz log is linearly interpolated, as ENV1d's D_ε. P2's L*_cross reads the same quantity on a 1 Hz grid.
- A flight with no violation within the branch is censored at its end.
- A divergence after the loss ends the safe distance there (ENV1d revision 1).
- Seeds where any of the four flights diverged before the loss are left out of that cell (as ENV-G).
- Infeasible flights (airspeed > 14.7 m/s) are counted and leave their pairs out.

## Decision (fixed now)

Per core cell and per W:
1. The **best competitor** is whichever of E0, kdall and khgm has the largest median L*_W in that cell.
2. Compute the paired Hodges–Lehmann ratio L*_W(E1g) / L*_W(best), with its 95 % CI (Wilcoxon signed-rank on the log ratios, `wsr_hl`). Pairs censored in both flights are left out.
3. **PASS (cell, W)** if the CI lower bound is above 1.

**DECISION G3: PASS** if all 4 core cells pass at both W = 20 and W = 50 m and no file is missing. Otherwise **FAIL**.

Also printed (reference): the medians of all four, and E1g's ratio against each competitor, in every cell including `base`.

A FAIL is reported with hypotheses only. Nothing is fixed and re-run.

## Smoke (disclosed; not results)

Before this commit, one flight per flying estimator on the pilot seed 92101 (light, vp085) checked that each one flies and logs its own error row. The numbers are in `G3_smoke.txt`. Seed 92101 is not a G3 seed.

## Limits

- Dev seeds; the official test (P6) comes later.
- Heading held. A straight path is the hardest case for drag-based dead reckoning, and the only one tested here.
- khgm's components and kdall are not told the vibration level. Neither is E0 (as in PX4 without tuning). Only E1g estimates it, which is one of its contributions.
- E1g's gust correlation time is nominal.
- The prediction of the safe distance (G4) and robustness (G5) are separate gates.
