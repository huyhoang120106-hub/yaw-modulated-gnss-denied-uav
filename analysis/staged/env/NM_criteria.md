# NM criteria: normal mission before the loss; everything special only after the return; judged on the final pass only

Written before any NM flight beyond the pilot. It follows the advisor's review of PR #15 (2026-11-24, reviewer `nxbnxb513`), adopted by the user ("theo hướng của comment đi").

**The advisor's principle:**
- Before GNSS is lost, the UAV flies its mission normally.
- Every special information-gathering or calibration activity happens only after the loss, once the UAV is back in the GNSS zone.
- The only criterion is the error path / L* of the **final pass** into the GNSS-denied zone, over many wind conditions.

This stage is **development on new dev seeds, not a decision**. It replaces M8, which is not flown (its figure-eight came after a pre-loss figure-eight and pre-loss rehearsals).

## What changes, and why (the review's comments)

| comment | was | now |
|---|---|---|
| `DR_criteria.md` l. 13, `PLAN_v4.md` l. 75 | a figure-eight at 5–50 s, before the loss; every flyer's drag calibration (E1h's block 3, PX4's EKF2_BCOEF for E0 and the competitors) fitted on it | **no figure-eight before the loss** (hover, then the mission's straight leg). Every flyer flies the nominal drag (the ±15 % estimator D2) until the return. The drag is calibrated on a figure-eight **after the return**, in the GNSS zone, for every flyer by its own fit |
| `RH_criteria.md` l. 18 | E1hd's rehearsals ran through the GNSS phase before the loss, open loop (the clone drifts along the GNSS-flown path) | **rehearsals only after the return**, on a straight forward leg. A new variant **E1hdc** flies them **closed loop**: during each rehearsal the vehicle is flown by the clone's estimate (no GNSS), GNSS kept for the score only. The ablation E1h / E1hd / E1hdc answers the question asked |
| `MR_criteria.md` l. 14 | two return manoeuvres compared; "safe return" reported | **one fixed return for every flyer: nose held** (MR: as safe as or safer than turned). No return metric |

**What still runs before the loss:** each filter's passive estimation that changes nothing in the flight. That is E1h's noise estimate and gust measurement, and the IAE / VB adaptation; every filter does this in normal flight.

**Supersedes:** the 2026-10-13 rule "quỹ đạo trước t_loss phải có cơ động" (CLAUDE.md, user decisions). The bias is now estimated in normal flight before the loss, and its residual at t_loss stays a logged output.

## The mission (`wpn_simulate` RELEARN_LEG 'nm')

1. **Before the loss:** hover to 50 s, speed-up to 5 m/s (50–55 s), straight on. GNSS is lost at t_loss, uniform in 120–600 s, unknown to the vehicle.
2. **Return (fixed):** at detection, speed reversal over 10 s with the nose held, then a stop 25 m before the edge the vehicle learned (as MR).
3. **Back leg:** from the stop point, backwards at 5 m/s for T_fwd = 150 s, then a stop. This places the vehicle 750 m back, so the final run-up is long enough for the rehearsals.
4. **Figure-eight (calibration):** loops of the pre-loss figure-eight of the earlier design (Gerono lemniscate, half width 10 m, 45 s per loop, heading held) on that point.
   - The number of loops follows MR's settling rule on the flyer's own wind estimate at the loop ends (change < 0.3 m/s), at least 2 loops, at most 4.
   - **Calibration window:** the **last** loop, the speed-up after it and 10 s of the forward leg. This is the window validated in stage DR before the loss (one loop + speed-up + 10 s). At its end every flyer fits its drag (E1G_DRAGFIT) and applies it, as before.
5. **Forward leg and final pass:** from rest up to 5 m/s, straight on through the stop point into the zone and on to the 300 s horizon. The leg in the GNSS zone lasts about T_fwd + 10 s.
   - E1h's gust measurement runs on it (not during the figure-eight).
   - **E1hd / E1hdc rehearsals start only after the calibration window**, and none starts later than its own length (30 s) before the planned crossing of the edge the vehicle learned. Every 30 s, each 30 s long: about 4 complete before the second loss. Plus the real first outage, as in MR.
6. **The second loss** happens when the vehicle crosses the edge; it is not announced to the flyer. E1hd / E1hdc choose the gust model and the drift correction from their post-return rehearsals.

The plan is the same for every flyer. Only E1hdc's own flight differs during its closed-loop rehearsals.

## Flyers, seeds and steps (`nm_cells`, `nm_jobs`; set `nm`)

- **Step 1 (ours, the ablation the review asks for):** E1h (no rehearsals), E1hd (open-loop rehearsals), E1hdc (closed-loop rehearsals). G3f's 6 cells × **dev block I, 92601–92650** (new; purpose written here before use) = **900 flights**.
- **Step 2 (only after step 1 is read and the user agrees):** the four strongest competitors (IAE-R, IAE-R(s), VB, VB(s)) and E0 (PX4) on the same seeds, paired with step 1. 1500 flights.

## Reading (`nm_summary`; fixed now; no gate)

Only the final pass counts. L*_W = the true distance from the loss point at the first 1 Hz error > W/2 after the final entry (censored at the horizon: the last distance). W = 20 and 50 m.

Per cell and W:
1. median L* of every flyer, and the share of flights that entered;
2. **E1hd / E1h and E1hdc / E1h** (paired HL, 95 % CI): what the rehearsals add on the final pass;
3. **E1hdc / E1hd**: does flying the rehearsals closed loop matter?
4. step 2 only: **each E1 variant / best competitor** and **/ E0 (PX4)** (best = the competitor with the largest median in that cell);
5. logged, not judged: the number of figure-eight loops, the drag fit's success, the number of rehearsals at the second loss, and the residual bias at the first and the second loss.

**What follows (to be confirmed by the user):** the E1 variant for step 2 is the one with the larger median L* over the 12 (cell, W) pairs, E1h if neither rehearsal variant is above it in a majority. Then the safety map for the final pass, and a decision on fresh seeds with N = 200.

## Revised after the first pilot (before any run; `NM_pilot.txt`)

1. **Calibration window = the last loop + speed-up + 10 s** (was: all loops + speed-up + 10 s). With 4 slow loops (≤ 2.8 m/s) and only 8 % of the data at 5 m/s, the fit was degenerate: the quadratic form mimicked a linear drag with a wind of −10 m/s and a bias of 1.8 m/s². DR validated the fit on one loop + speed-up + 10 s; the window is now that.
2. **No rehearsal from the detection** (was: from the stop point). One had started at the regain, during the return.
3. **No rehearsal starts later than its length before the planned crossing of the learned edge.** E1hdc was still flying on a clone at the entry, so its controller jumped back to the member's estimate at the start of the final pass.
4. **The drag fit takes the filter's own wind estimate per fix** instead of a free constant wind (the user's choice, 2026-11-24; every flyer). With the heading held, the free wind let the quadratic form mimic a linear law with an unphysical wind (−10 to −17 m/s), and the filter, which applies the coefficient with its own wind, got a drag about 8× too small. The fit and the form choice now use the law as the filter will (E1G_DRAGFIT with W; test in `tests/test_e1g_dragfit.m`). The fit before the loss in the earlier design used the free wind; how often it was hit there is not yet known.

## Revised after step 1 (disclosed: after its results were seen; `NM.md`, user 2026-11-25)

**What step 1 showed.** 16–22 % of the light-wind flights (and 9 % in moderate wind at mid vibration) had no final pass, for all three flyers alike. All of them stopped at the planned stop point **without GNSS**: the flyer's error was already 33–52 m (one 151 m) within about 20 s of the loss, beyond the 37.5 m between the stop point and the edge it learned. Without a drag calibration before the loss every flyer flies the nominal drag, which is far from the (mostly linear) truth law, so the first outage drifts fast.

**The change (mission mechanics only; the reading and its rule are unchanged).** If the vehicle reaches the planned stop point and still sees no GNSS fix, it flies on backwards at 5 m/s until the fixes return (at most 120 s). 2 s after the regain its reference is re-anchored on its own GNSS-aided estimate and it stops. The edge it uses from then on is the regain point. The vehicle knows when its fixes return, so this uses nothing it would not have.

**Effect on step 1.** Flights that regained before the stop point run exactly as before (the change acts only when there is no fix at the stop point; checked by re-running the pilot seed). Only the flights without a final pass are flown again; the step-1 reading is then repeated on all flights, by the same rule.

## Pilot (seed 92401, light wind, low vibration; E1h, E1hd, E1hdc; `NM_pilot.txt`)

Purpose:
- no figure-eight, calibration or rehearsal before the loss;
- the mission runs: return, back leg, figure-eight, calibration applied for every flyer, forward leg, rehearsals, final pass;
- E1hdc flies on its clone during rehearsals;
- the run time.
