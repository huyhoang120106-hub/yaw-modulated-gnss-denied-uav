# M8 criteria: after the return, does a figure-eight in the GNSS zone separate wind from bias, and go farther?

Written before any M8 flight beyond the pilot. The user, 2026-11-23: "sau khi mất gnss thì quay về vùng có gnss quay số 8 để tách". This stage is **development on dev seeds, not a decision**.

## The question

MR showed that the second pass goes about as far as the first (L*₂ / L*₁ ≈ 1). The re-learning leg is a straight cruise, so it brings nothing new.

On a straight leg, an accelerometer offset can be the bias or the wind's drag: the two look the same. In a figure-eight the flight direction keeps changing. The drag turns with the flight direction while the wind stays fixed, so the two separate.

**Hypothesis:** after a figure-eight, each flyer's wind and bias errors at the entry are smaller, and the second pass goes farther.

## What is already known (disclosed before the run)

- **P2 (2026-11-01, FAIL):** a yaw sweep in hover before the re-entry halved the bias error, but did not lengthen the safe distance (`P2_diagnosis.md`). The binding limit was the wind's change after the loss, which nothing on board measures. Yaw excitation was dropped on 2026-11-16.
- **M8 is not that test.** The heading is held, and the flight direction changes instead. The flyers are adaptive. The vehicle enters after the figure-eight, as before the first loss.
- **Ceiling (CE2):** even a perfect state at the loss gives E1hd at most ×1.13–1.36 in moderate wind and about ×1 in light wind (first pass). No re-learning manoeuvre can exceed that for E1hd. The competitors may have more room.
- **Expectation, stated now:** a small gain at best, mostly in moderate wind.

## The mission (`wpn_simulate` RELEARN_MISSION / RELEARN_LEG)

1. **As MR up to the stop point.** GNSS is lost at an unforeseen point. The vehicle returns at once with the **nose held** (MR: as safe as or safer than turned). It stops 25 m before the edge it learned.
2. **From that same state, two re-learning legs**, each followed by its own re-entry and second pass:
   - **`cruise`:** MR's leg, unchanged (it must reproduce MR's files: check 0);
   - **`f8`:** loops of the **pre-loss figure-eight**, centred on the stop point (37.5 m before the edge the vehicle learned). Each loop starts away from the edge and reaches 10 m either side of the stop point along the course.
     - It is a Gerono lemniscate with half width 10 m and 45 s per loop, from rest to rest; peak ground speed 2.8 m/s.
     - The heading is held.
     - **"Enough":** the flyer's own wind estimate at a loop end moves by less than 0.3 m/s from the previous loop end. At least 2 loops (≥ 60 s), at most 4 (180 s). The same rule holds for every flyer.
     - Then the vehicle speeds up from rest to 5 m/s over 5 s, through the stop point into the zone.
3. **The second pass:** straight on from the entry to the 300 s horizon, every error logged (1 Hz).

**E1hd in the figure-eight (disclosed):**
- No rehearsal starts from the figure-eight's start to the end of the speed-up. Its rehearsals are of straight flight, and the vehicle knows its own plan.
- Its gust measurement abstains at low speed, as it always does.
- Its drag fit is not redone.
- At the second loss it chooses again from all its completed rehearsals, as in MR.

## Flyers and seeds (`m8_cells`, `m8_jobs`; set `m8`)

- As MR: E1hd, IAE-R, IAE-R(s), VB, VB(s), E0 (PX4). G3f's 6 cells.
- **Seeds: dev block H, 92551–92600, as MR.** It is the same mission's development. The two legs are paired inside each flight, and the cruise leg reproduces MR.
- 6 × 6 × 50 = **1800 flights**.

## Reading (`m8_summary`; fixed now; no gate)

0. **Check 0:** the cruise leg's L*₂ equals MR's in every flight (mismatches counted).
1. **Mechanism:** per flyer, the median errors at the entry after each leg (wind, accelerometer bias, tilt, velocity; truth for the log only). Did the figure-eight separate wind and bias?
2. **Per flyer, L*₂(f8) / L*₂(cruise)** (paired HL, 95 % CI), per cell and W (20, 50 m):
   - helps where the CI lower bound is above 1;
   - hurts where the upper bound is below 1.
3. **E1hd / best competitor and E1hd / E0 on L*₂, per leg.** Best = the competitor with the largest median in that cell and leg.
4. Entered shares and T_relearn per leg.

**What follows (to be confirmed by the user):**
- If the figure-eight helps and E1hd's lead over the best competitor is larger on `f8` than on `cruise`, `f8` becomes the re-learning leg of the decision run.
- Otherwise the cruise leg stays.

## Pilot (seed 92401, light wind, low vibration; E1hd and IAE-R(s); `M8_pilot.txt`)

Purpose:
- both legs run from the same regain;
- the cruise leg reproduces the MR pilot;
- the figure-eight flies its loops, stops by its rule and stays in the GNSS zone;
- no E1hd rehearsal starts during it;
- the run time.
