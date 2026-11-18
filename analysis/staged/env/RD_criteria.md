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

**At the loss.**
- From the last 5 completed rehearsals, take the chosen candidate's drift-rate samples: its error vector at 30 s divided by 30 s (clone minus GNSS fix, NED).
- Compute their mean v̄ and sample covariance S.
- **Correction** v_d = f · v̄, with f = max(0, 1 − tr(S)/n / |v̄|²).
  - f is the Wiener (positive-part empirical-Bayes) factor: the estimated share of |v̄|² that is signal and not sampling noise. It has no tuned threshold.
  - With fewer than 2 rehearsals, no correction.

**After the loss.**
- The position estimate is moved by −v_d per second (x(1:2) −= v_d dt each step). The controller flies on the corrected estimate (closed loop).
- No other state is changed.

**Disclosed limits.**
- The position covariance is not widened for the correction (it matters for the safety map, not for L*).
- The drift is learned on the straight leg. For a turn (the return rule) the body-fixed part of the drift would rotate. That is not handled here.

**Checks.**
- **(i)** A flight with v_d = 0 must equal E1hr's flight on the same seed exactly.
- **(ii)** The counts, as RH.

## Development on the G3f seeds (block E 92401–92450; set `rd`; no decision)

- 300 flights of E1hd, paired with E1h, E1hr (set `rh`) and the competitors' G3f flights.
- `rh_summary('rd')` prints:
  - checks (i)–(ii);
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
