# XSITE: is a safety scale found in the wind of ONE place still safe in another place? (2026-12-24, written before any S8 number of this kind was computed)

User: "Kiểm vùng gió lạ" (2026-12-24), to "write the rules first, then check it on the 6000 flights of S8 already flown, no new flight".
**Status of the result: secondary, after the fact.** S8 has been opened for its main test; the idea came from an exploration on S7. The paper must say both. Nothing of E2, the scales or the rivals changes.

## 1. Known before this analysis
- S8 main results, among them: E2 at its frozen scale 2.5 % lost, at c = 1 5.2 % (all sites together); the main ratios per site. **Not known:** any S8 loss at a scale found at one site only.
- S7 -> S7 (exploration, whole days, never the same site; `scale c`, lost at the worst home, W 20 / W 50): E2 5.4 / 6.0 %; published IAE 16.5 / 27.5, published VB 15.4 / 25.5; the constant law e0cm5 7.1 / 9.4 and pooled 9.6 / 14.9;
  the strengthened IAE (`_q10`) 10.1 / 12.9 and VB (`_q05`) 7.1 / 13.4; PX4 `_cm` 2.8 / 2.5, `_hd` 3.1 / 4.3 but shorter.
- **Two facts against the idea, found while preparing this file:** (1) the strengthened rivals transfer much better than the published ones; (2) the bad home is MoTUS (a city roof, light wind, 48 segments on 9 days): a calibration on 48 segments drawn from ALL sites also misses:
  the 95th percentile of its loss is 8-11 %. Only the published IAE and VB are clearly beyond that at W 20. So a "PASS" at W 20 is not expected for the strong version of the claim.

- Rehearsal of the committed program on S7 against itself: W 20 WEAK (C1 met at 5.4 %, C3 not met for any of the four), W 50 NONE (C1 6.0 %). The rules below were not changed after it.

## 2. Data and quantities
- Calibration: the 600 S7 flights per flyer (`s7v5d_features.csv`). Judged: the 600 S8 flights per flyer (`s8_features.csv`). The days of S7 and S8 are disjoint. Ten flyers of S8. Sites = first part of `source`: wfip2, asit, motus (S7: 276 / 276 / 48 segments).
- Home h: the scale c_h = smallest grid c (0.1:0.1:4) with at most floor(17/600 x n_h) S7 flights of site h lost, the rate of the frozen margin. No scale does it -> c = 4 (as `pick_global`).
- Away flights of home h: the S8 flights of the two OTHER sites. Lost and safe distance S as at S8 (non-entry = lost, S = 0 when lost).
- `loss(f)` = the largest lost share over the three homes. `dist(f)` = mean over the homes of the mean S on the away flights.
- Intervals: 2000 bootstrap replicates; the S7 days (within the site) AND the S8 days (within the site) are resampled, every scale is re-chosen, loss and dist are recomputed; 90 % percentile interval; the same draws for all flyers (paired).

## 3. Claims, each with its rule (per width; W 20 is the main one, W 50 is always reported next to it)

| | claim | rule |
|---|---|---|
| C1 | E2 stays safe wherever it was calibrated | loss(E2) <= 21/369 = 5.69 % (the limit of P2) |
| C2 | the published IAE and VB (`iaer1005`, `vb5`) do not | each: loss > 5.69 % and the lower end of loss(rival) - loss(E2) > 0 and dist(E2) >= dist(rival) |
| C3 | neither do the constant laws and the strengthened rivals (`e0cm5`, `e0cm5_pool`, `iaer1005_q10`, `vb5_q05`) | as C2, each of the four |
| C4 | E2 flies farther than PX4 (`e0p_def`, `e0p_def_cm`, `e0p_def_hd`) | lower end of dist(E2) / dist(PX4) > 1, each of the three |
| C5 | the cause is the other wind, not the small home sample | published IAE and VB, home MoTUS: loss on the S8 away flights above the 95th percentile of the control; E2: not above. Control = 2000 calibrations on whole S7 days drawn from all sites until 48 segments, same away flights |

**Verdict per width:** CONTRIBUTION = C1 and C2 and C3 and C4. WEAK = C1, C2, C4 met, C3 not. NONE otherwise.
- CONTRIBUTION at W 20: it may be the paper's second main message (labelled secondary). Only at W 50: it may be written with the W 20 result beside it in the same sentence.
- WEAK: one paragraph; it must say that a larger constant drift chosen beforehand repairs most of the published filters. NONE: a table in the supplement at most.
- C5 not met: no sentence about the cause.
- Whatever comes out, the text must say whether PX4 loses fewer flights than E2 away from home.

## 4. Checks before any number (a FAIL prints nothing)
X0: 600 seeds 94001-94600 and 93201-93800, no day in both, three sites in both. X1: the ten flyers in both tables. X2: loss never increases with c (`FlyerData`). X3: with home = all 600 S7 segments the scale of every flyer equals the frozen one in `S7_calib_v5d.json`.

## 5. Also printed, no rule
Every home -> away pair; calibration in one wind class, flown in the others; each site and class make-up. Recheck afterwards with separate code.

## Debate: XSITE, hypothesis, 2026-12-24
- Innovator: a filter whose own bound means the same thing in a new climate is worth more than a few per cent of distance; nobody has a calibration set for the place where GNSS is lost.
- Pragmatist: no flight, minutes of work, and the result decides what the paper leads with.
- Contrarian: only three sites and one bad home of 48 light-wind segments. "Inflate q" is a one-line fix for the rivals, and PX4 is already safe everywhere. C3 and C5 exist for this.
- Main risk: selling a small-sample effect as a wind effect. Decision input: Proceed, judge by C1-C5.
