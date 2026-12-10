# YR criteria: how far can each flyer go after an unforeseen GNSS loss and still come back? Is turning the nose workable?

Written before any YR flight beyond the pilot. It is step 1 of the direction agreed with the advisor (user, 2026-11-21):
1. GNSS is lost at a point not known in advance.
2. The vehicle returns to the GNSS zone.
3. It re-enters once, to see how far it gets, against the other algorithms.
4. A safety map covers both passes.

On the return, both ways to turn are to be tried ("xoay mũi thì cần phải làm xem hướng nào khả thi"). The path may be whatever serves the test.

This step is **development, not a decision**. Steps 2 (the re-entry) and 3 (the return rule and the safety map, then a decision on new seeds) follow with their own criteria.

## Flights (`yr_cells`, `yr_jobs`; set `yr`)

**Flyers.** E1hd, and the four strongest competitors IAE-R, IAE-R(s), VB and VB(s). Each flies its own flight, closed loop.

**Cells.** G3f's 6 cells (light / moderate wind × low / mid / high vibration), G3d's path.

**Seeds: dev block H, 92551–92600.** New; their purpose is written here before use. Total: 5 × 6 × 50 = **1500 flights**.

**Out-and-back trials** (RT's mechanism, `wpn_simulate` return mode `tgrid`).
- From the loss, the vehicle turns at time τ after it, on the grid 0, 2, 4, 5, 6, 8, 10 … 140 s.
- Trials are run per W (20, 50 m) and **per manoeuvre**, and stop at the first failure:
  - **manoeuvre 0:** the nose is held and the vehicle flies **backwards**. The speed reference goes from +5 to −5 m/s in 10 s (minimum jerk);
  - **manoeuvre 1:** the same speed reversal, and the **nose turns by 180°** over the same 10 s (minimum jerk), then holds. The vehicle flies back nose first.
- **Success:** the true position is back in the GNSS zone with the flying filter's own error never above W/2 in the denied zone (1 Hz), within 2τ + 20 + 60 s.
- Every trial also logs its true heading change at the end: a check that manoeuvre 1 turned (≈ π) and manoeuvre 0 did not (≈ 0).

## Reading (`yr_summary`; fixed now; no gate)

**Per flight, W and manoeuvre:**
- the latest safe turn τ* = the last success before the first failure;
- the **depth reached** = the true distance from the loss at τ*, on the straight branch;
- "lost" if even τ = 0 fails.

**Per cell and W:**
- the median depth of every flyer and manoeuvre, and the lost shares;
- **manoeuvre 1 / manoeuvre 0** per flyer (paired HL, 95 % CI): is turning the nose workable, better or worse?
- **E1hd / best competitor**, each flyer on its better manoeuvre in that cell (the best by median), paired HL with CI.

**The heading check:** the median true heading change at the trial's end per manoeuvre.

**What follows.** The manoeuvre each flyer uses in step 2 (the re-entry) is the better one by this reading. It is written into step 2's criteria before any step-2 flight.

## Pilot (pilot seed 92101, light wind, mid vibration; E1hd and IAE-R(s); `YR_pilot.txt`)

Purpose:
- both manoeuvres run;
- manoeuvre 1 turns the nose;
- the run time.
