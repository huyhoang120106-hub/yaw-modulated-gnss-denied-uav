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
3. **Re-learning in the GNSS zone (manoeuvre 0 only), until enough is estimated.** P2's stage C2 cruise leg: back along the course at 5 m/s, then reversed (10 s) and forward at 5 m/s through the stop point into the zone again.
   - **"Enough" (revised before any run beyond the pilot; user 2026-11-21, fix 2):** the leg back lasts until the flyer's **own** wind estimate (static + gust state) moves by less than 0.3 m/s over 20 s, with a minimum of 60 s and a maximum of 180 s.
   - The same rule holds for every flyer. Its time is logged as T_relearn.
   - **Why a cruise leg, not a hover or a figure-eight:**
     - E1h's gust measurement abstains when the vehicle is not moving (|V_x| < V_min);
     - E1hd's rehearsals are only representative when the vehicle flies as it will in the zone.
   - The same leg for every flyer.
   - While GNSS is back, **every flyer's own blocks run again**: E1hd's noise estimate, gust measurement and rehearsals (`S.kl`; unchanged before the first loss, so earlier stages are unaffected). At the second loss E1hd chooses its gust model and its drift correction again, from all its completed rehearsals.
4. **The second pass.** From the entry, straight on to the 300 s horizon, every error logged (1 Hz).

## E1hd changes for this mission (revised before any run beyond the pilot; user 2026-11-21, fixes 1, 3, 4)

These apply to E1hd only; the competitors are unchanged.

**1. Learning from the real outage.**
- When GNSS comes back, E1hd keeps the real outage's drift: its estimate just before the first fix minus that fix, plus the correction it applied during the outage.
- At the next loss this real drift is one more **predicted sample** in the drift correction's predictive factor. It is predicted by the mean curve of the rehearsals that ended before the outage began, at the outage's length, with the weight of one rehearsal.
- So a learned drift that failed to predict the real outage is trusted less, and one that predicted it is trusted more.
- The real drift is **not** added to the curve itself: that outage was short (about 10 s) and included the reversal, so it is not shaped like a straight pass.

**3. Heading gate.** The learned drift correction applies only while the heading stays within 30° of the heading at the loss (`reh_psi_tol`). In a turn, or after the nose-turned return, the drift learned on the old heading no longer applies, so the correction stops.

**4. Covariance.** While the correction applies, the position covariance grows at the rate of f² × the rehearsals' variance about the learned curve (per axis, per checkpoint segment).

**Disclosed.**
- Fixes 3 and 4 also hold outside this mission, so they change E1hd from the version flown in the RD decision.
- For a straight flight, fix 3 never triggers. Fix 4 changes only the position covariance, and with it the weight of the first fix at a regain.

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
- the real outage is kept, and enters the factor at the second loss;
- the re-learning leg stops by its settling test;
- the run time.
