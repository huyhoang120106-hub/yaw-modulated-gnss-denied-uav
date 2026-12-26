# RH criteria: E1hr, E1h with rehearsed outages that choose its gust model

Written before any RH flight beyond the pilot. It follows AB (`AB.md`). The user, 2026-11-17: fix it at the root, test it fairly on new seeds, and the rehearsal must be clean ("oke làm đi").

## The root cause it addresses (AB, ab_diag)

**What helps and when.**
- E1h's whole lead over the competitors is its gust model measured in flight.
- The same measured model helps when the vibration is large: +13–39 % against the nominal model.
- It hurts when the vibration is very small: 0.71–0.72 in the lowest vibration quintile.

**Why the measurement cannot see this.** The structure function measures the wind. It does not measure which model makes the dead reckoning drift least, and that depends on the noise as well.

## E1hr (bank member `e1hr`; `wpn_simulate` REH_STEP, REH_CANDS, REH_GUST, REH_CHOOSE)

**Up to the loss, E1hr is E1h exactly.** It flies on E1h's state, with E1h's measured gust model.

**Beside it, in the GNSS phase, rehearsed outages.**
- **When:** every 30 s from the start of the straight-leg gust window (e.t0 = 65 s), at a GNSS fix step.
- **The clones:** the member's state (x, P) and filter state are copied once per candidate gust model. Each copy runs as the member would after a loss, for 30 s.
- **Scoring:** at 10, 20 and 30 s, a clone's position is compared with the GNSS fix. Its score is the mean of log(max(error, 1 m)).

**Candidates** (σ, τ), fixed now:

| # | model |
|---|---|
| 1 | E1h's measured model |
| 2 | the geometric middle of measured and nominal |
| 3 | the nominal (the competitors' model) |
| 4 | the nominal intensity × 2, nominal τ |

**At the real loss.**
- The candidate with the lowest mean score over the **completed** rehearsals is chosen, and its gust model is applied from the loss on.
- If there is no completed rehearsal, or on a tie, candidate 1 is kept (that is, E1h).

**The user's four requirements, and how each is met.**

1. **A clone receives no GNSS for its 30 s.**
   - Its step is called with an empty GNSS measurement, the same call the member gets between fixes and after the loss.
   - It runs no gust measurement and no calibration: E1G_POST, the only consumer of the GNSS velocity, is never called for a clone.
2. **The real GNSS is used only for scoring.**
   - The fix enters only the score line, never a filter.
   - A clone's state is never written back into the member.
   - The member's state x, P and its own filter state are not changed by REH_STEP (checked below).
3. **The clones start fairly from one state.** All candidates of a rehearsal copy the same x, P and filter state at the same step. Only the gust model differs.
4. **No future data.**
   - A rehearsal counts only if its last checkpoint is reached before the loss; one still running at the loss is discarded.
   - The vehicle does not know when the loss will come, so the rehearsals run regardless.
   - The choice at the loss uses only completed rehearsals.

**Disclosed limit.** In a rehearsal the vehicle is still flown by the GNSS-aided filter, so a clone drifts passively along the true path. In a real outage the controller follows the drifting estimate (closed loop). The rehearsal therefore measures the estimator's drift, not the closed-loop flight.

## Development on the G3f seeds (block E 92401–92450; set `rh`)

- E1hr flies G3f's 6 cells × 50 seeds = 300 flights, paired with E1h and the competitors' G3f flights.
- These seeds have been looked at (CE, AB). So this run only develops and checks the design. **It decides nothing.**
- A change made after it is disclosed here before the decision run.

**Checks** (`rh_summary`):
- **(i) Identity.** A flight in which E1hr keeps candidate 1 must equal E1h's G3f flight at every logged value. This shows the rehearsals change nothing in the member.
- **(ii) Counts.** The number of completed rehearsals at the loss must be floor((t_loss − 65)/30) or one fewer (the alignment of the first start).
- **(iii) The choices** per cell and vibration group.
- **(iv) Reported:** E1hr / E1h and E1hr / best competitor per cell and W.

## The decision, on NEW seeds (block G 92501–92550; fixed now, before any block-G flight)

These seeds were never used, and their purpose (this decision) is written here before use.

**Flyers:** E1hr, E1h, IAE-R, IAE-R(s), VB and VB(s), each on its own flight, closed loop.
- In every G3f cell the best competitor was one of these four.
- E0, A2, Crocoll and IAE-Q / IAE-Q(s) collapsed there (losses of control, speed faults), so they are not flown.

**Size:** G3f's 6 cells × 50 seeds × 6 flyers = 1800 flights.

**Rules.** L*_W as G3f (speed-fault rule included), W = 20, 50 m. The best competitor is the one of the four with the largest median L* per cell and W.

**DECISION RH: PASS** if:
- in **every one of the six cells** (low vibration included), E1hr / best competitor has its paired HL 95 % CI **above 1** at both W;
- no file is missing.

This is the user's goal: the algorithm wins everywhere.

**Reported tiers, not the decision:**
- "not below anywhere": the CI upper bound ≥ 1 in every cell and W;
- E1hr / E1h per cell and W.

**Wind data.** The seeds are new, but their wind is drawn from the same calibration and development days as before. The frozen test days are used only at P6.
