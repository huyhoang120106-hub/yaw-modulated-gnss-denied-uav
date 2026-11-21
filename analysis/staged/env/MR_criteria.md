# MR criteria: lose GNSS, return at once, re-learn, re-enter. How far does each algorithm get?

Written before any MR flight beyond the pilot. It is the direction agreed with the advisor (user, 2026-11-21):
- GNSS is lost at a point not known in advance; the vehicle turns back at once ("mất gnss phát quay về luôn").
- In the GNSS zone it does whatever lets it estimate enough ("quay vòng số 8 hay quay như nào cũng đc hay làm gì để đủ ước lượng").
- It re-enters once and sees how far it gets ("vào lại … xem xa đến đâu"), against the other algorithms. The competitors may be chosen as appropriate.
- Turning the nose on the return is to be tested ("xoay mũi … xem hướng nào khả thi").

This stage is **development on new dev seeds, not a decision**. The return rule, the safety map and a decision on fresh seeds follow with their own criteria. It replaces YR's large run, which is not flown (`YR_pilot.txt`).

## The mission (`wpn_simulate` RELEARN_MISSION; P2's S1/S3 mission, made to work for any flyer)

1. **The outage.** GNSS is lost at t_loss, drawn uniformly in 120–600 s, unknown to the vehicle, on the straight leg. The GNSS zone ends at the true position at the loss, so GNSS is there again whenever the vehicle is back behind that edge.
2. **The immediate return.** At the detection (the first missing fix) the vehicle reverses its speed from +5 to −5 m/s over 10 s (minimum jerk), as P2's return. It then decelerates to a stop **25 m before the edge it learned** (its own estimate at the detection). Two manoeuvres:
   - **0:** the nose is held and the vehicle flies backwards;
   - **1:** the nose turns by 180° over the same 10 s.
3. **Re-learning in the GNSS zone (manoeuvre 0 only).** P2's stage C2 cruise leg (S3): back along the course at 5 m/s for about T_cal/2, reversed, then forward at 5 m/s through the stop point into the zone again. **T_cal = 90 s.**
   - **Why a cruise leg, not a hover or a figure-eight:**
     - E1h's gust measurement abstains when the vehicle is not moving (|V_x| < V_min);
     - E1hd's rehearsals are only representative when the vehicle flies as it will in the zone.
   - The same leg for every flyer.
   - While GNSS is back, **every flyer's own blocks run again**: E1hd's noise estimate, gust measurement and rehearsals (`S.kl`; unchanged before the first loss, so earlier stages are unaffected). At the second loss E1hd chooses its gust model and its drift correction again, from all its completed rehearsals.
4. **The second pass.** From the entry, straight on to the 300 s horizon, every error logged (1 Hz).

## Flyers and seeds (`mr_cells`, `mr_jobs`; set `mr`)

- **E1hd.**
- **The four strongest competitors:** IAE-R, IAE-R(s), VB, VB(s).
- **E0 as PX4's manual sets it up** (`e0p`): the practice baseline.
- Each flies its own flight, closed loop. G3f's 6 cells.
- **Seeds: dev block H, 92551–92600.** New; their purpose is written here before use (the YR pilot used pilot seed 92101 only).
- 6 × 6 × 50 = **1800 flights**.

## Reading (`mr_summary`; fixed now; no gate)

All distances are the true distance from the loss point. L*_W is as G3d (first 1 Hz error > W/2), W = 20, 50 m. Per cell and W:

1. **The return** per manoeuvre:
   - the share of flights back in the GNSS zone **safely** (the flyer's largest error before the regain ≤ W/2);
   - manoeuvre 1 against 0.
2. **The first pass** (the straight branch, S0): L*₁, the safe distance had it gone on, as before.
3. **The second pass:** L*₂ from the entry.
4. **Per flyer, L*₂ / L*₁** (paired HL, 95 % CI): did returning and re-learning make the second pass go farther?
5. **E1hd / best competitor on L*₂** (paired HL, 95 % CI), and **E1hd / E0 (PX4)**.

**What follows.** The return rule and the safety map for this mission, then a decision on fresh seeds, each with criteria fixed before its flights.

## Pilot (seed 92401, light wind, low vibration; E1hd and IAE-R(s); `MR_pilot.txt`)

Purpose:
- the mission runs end to end: return, regain, re-learning leg, re-entry, second pass;
- E1hd's blocks resume in the GNSS zone and choose again at the second loss;
- the run time.
