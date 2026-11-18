# RD criteria: E1hd, the drift learned in the rehearsals removed after the loss

Written before any RD flight beyond the pilot. It follows the RH development (`RH.md`): E1hr repaired the low-vibration deficit, but it only ties there.

**The user's go-ahead, 2026-11-18.** The GNSS errors measured in past rehearsals may be used to correct the estimate after the loss ("oke làm đi").
- This widens RH's rule 2 ("GNSS only for scoring"). The clones still never receive GNSS, and only completed rehearsals are used.
- The user asked: will the drift go another way on other seeds? Yes. The direction differs from flight to flight (`RH_drift_explore.txt`: −7°, 33°, −106°, 168° …). So **no direction is assumed**: each flight learns its own drift from its own rehearsals.

## The exploration that motivated it (development seeds, already seen; `RH_drift_explore.txt`)

**At low vibration.**
- The rehearsal drift within a flight mostly keeps one direction: consistency 0.71–0.98 in light wind.
- Removing it lengthened L* in most flights (offline, open-loop approximation).

**At mid vibration.**
- The direction wanders, and removing it can hurt (280 → 145 m).

**The Wiener shrinkage below**, checked offline on the same 11 flights:
- it switches the correction off at mid vibration (factor 0.00–0.04, L* unchanged);
- it keeps most of the low-vibration gain: 48→119, 32→63, 89→158 m;
- 2 of 7 low-vibration flights got shorter at W 20.

## E1hd (bank member `e1hd`; `wpn_simulate` REH_DRIFT)

**Up to the loss, E1hd is E1hr exactly** (rehearsals, scores and choice included).

**The correction (revised after the first pilot, before any RD run beyond it; see below).**
- **The curve.** Each completed rehearsal gives the chosen candidate's error vectors (clone minus GNSS fix, NED) at 10, 20 and 30 s, and 0 at its start. The mean curve D is taken over the last 5 rehearsals.
- **The factor.** D is scaled by a **predictive** factor f. Every rehearsal i ≥ 2 is predicted by the mean curve m_i of up to 5 earlier rehearsals, and f = Σ⟨v_i, m_i⟩ / Σ|m_i|² over all points, clipped to [0, 1].
  - f is the least-squares weight with which **earlier rehearsals predicted a later one**. Each rehearsal is a real period without GNSS that the earlier ones did not see.
  - f = 0 with fewer than 3 rehearsals.
- **After the loss.** The position estimate is moved by the rate of f·D on the checkpoint segment the time since the loss falls in (0–10, 10–20, 20–30 s), and at the last segment's rate after 30 s. The controller flies on the corrected estimate (closed loop). No other state is changed.

**Why revised.** The user, 2026-11-18: the correction must be right after the loss, not in the rehearsal ("khi mất mà nó đúng mới là cái cần làm").

The first design (a constant rate f·v̄ with the Wiener factor f = max(0, 1 − tr(S)/n/|v̄|²)) had two faults:
- **Pilot 92101 (mid vibration).** It reduced the error at 30 s by 37 % but crossed 10 m sooner (70 → 47 m). The drift grows slowly at first, so a constant rate over-corrects in the first seconds.
- **The Wiener factor measures consistency within the rehearsals, not prediction.** On the 11 exploration flights it hurt 2 of 7 low-vibration flights (144 → 85, 71 → 43 m at W 20).

The curve with the predictive factor, checked offline on the same 11 flights:
- shortened no flight by more than 9 % against no correction (80 → 73, 144 → 133 m at W 20);
- kept gains at low vibration: 48→123, 71→97, 32→42 m at W 20.

These flights were already seen, so this only motivates the design.

**Disclosed limits.**
- The position covariance is not widened for the correction (it matters for the safety map, not for L*).
- The drift is learned on the straight leg. For a turn (the return rule) the body-fixed part of the drift would rotate. That is not handled here.

**Checks.**
- **(i)** A flight with no correction (f = 0) must equal E1hr's flight on the same seed exactly.
- **(ii)** The counts, as RH.
- **(v) Was it right after the loss?** Per corrected flight (open-loop approximation: the error without the correction is the logged error plus the correction applied up to then):
  - the error at 30 s with and without it;
  - L* with and without it: how many flights got shorter and how many longer.

## Development on the G3f seeds (block E 92401–92450; set `rd`; no decision)

- 300 flights of E1hd, paired with E1h, E1hr (set `rh`) and the competitors' G3f flights.
- `rh_summary('rd')` prints:
  - checks (i), (ii) and (v);
  - the share of flights corrected and the shrinkage per cell;
  - E1hd / E1hr, E1hd / E1h and E1hd / best per cell and W.

## The decision, on NEW seeds (block G 92501–92550)

**Revised before any block-G flight. It supersedes the decision in `RH_criteria.md`.**

**Flyers.**
- E1hd, E1hr, E1h, IAE-R, IAE-R(s), VB and VB(s): 7 × 6 cells × 50 seeds = 2100 flights.
- E1hr stays in the run to show what the drift step adds.

**DECISION RD: PASS** if:
- in every one of the six cells, **E1hd** / best competitor (the best of the four by median L*, per cell and W) has its paired HL 95 % CI **above 1** at both W;
- no file is missing.

**Reported:**
- "not below anywhere";
- E1hd / E1hr and E1hd / E1h per cell and W.

**Rules, unchanged from RH.**
- L*_W as G3f, with the speed-fault rule. W = 20, 50 m.
- The wind days come from the development pool. The frozen test days are used only at P6.
