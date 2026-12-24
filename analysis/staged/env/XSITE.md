# XSITE: a safety scale from one place, flown in another: **WEAK at +-10 m and at +-25 m** (2026-12-24)

Rules: `XSITE_criteria.md`, committed with the evaluator (d8ccb29) before any S8 number of this kind was computed. No flight: 6000 flights of S8, scales from S7. Full output: `XSITE_output.txt`.
**Secondary, after the fact** (S8 had been opened for its main test; the idea came from S7). Checks X0-X3 PASS.

| | claim | +-10 m | +-25 m |
|---|---|---|---|
| C1 | E2 stays within 5.69 % lost wherever it was calibrated | 5.4 % MET | 5.3 % MET |
| C2 | the published IAE and VB do not | 17.0 / 15.8 % MET | 25.0 / 21.6 % MET |
| C3 | nor the constant laws and the strengthened IAE and VB | **NOT MET** | **NOT MET** |
| C4 | E2 flies farther than every PX4 variant | 1.17-1.52 MET | 1.37-1.76 MET |
| C5 | the other wind is the cause, not the small home sample | MET | MET |

## Numbers (worst of the three home sites; mean distance over the homes)

| | lost, +-10 m | distance | lost, +-25 m | distance |
|---|---|---|---|---|
| **E2** | 5.4 % | 87.5 m | 5.3 % | 158 m |
| PX4, perfect compass | 4.0 % | 74.9 m | 4.3 % | 115 m |
| PX4, E2's heading sample | 4.3 % | 67.0 m | 4.0 % | 102 m |
| constant law e0cm5 / pooled | 6.7 / 8.7 % | 78 / 80 m | 8.3 / 10.9 % | 123 / 133 m |
| IAE / VB strengthened (`_q10` / `_q05`) | 9.1 / 6.9 % | 75 / 74 m | 11.6 / 12.9 % | 113 / 115 m |
| IAE / VB as published | 17.0 / 15.8 % | 71 / 72 m | 25.0 / 21.6 % | 105 / 108 m |

- The bad home is MoTUS (city roof, light wind) for every filter except two PX4 variants. Calibrated at WFIP2 or ASIT every filter stays below 5 % at the other sites.
- C3: every one of the four loses more than E2 (by 1.3-3.6 points at +-10 m, 3.1-7.6 at +-25 m), but only the pooled constant law at +-25 m is proven (+5.6 [+0.2, +14.9]). The home sample is 48 segments on 9 days, so the intervals are wide.
- The S7 rehearsal had given nearly the same numbers (E2 5.4 / 6.0 %).
- E2's own interval is wide as well: 5.4 % [2.7, 13.4].

## What the paper may say (by the rule)
- One paragraph, labelled secondary: "Of the ten filters only E2 and PX4 stayed within the limit at every home site; E2 flew 17 % (+-10 m) and 37 % (+-25 m) farther than the best PX4 variant, which lost slightly fewer flights (4.0 against 5.4 %; difference not significant)."
- It must add: a larger constant drift, chosen beforehand, repairs most of what the published IAE and VB lose; that E2 beats those repaired versions in safety is not proven.
- Three sites only, all measured on masts; simulation.

## Recheck
`analysis/diag_next/xsite_indep.py` (own code, own bootstrap, 400 replicates): the same lost shares, distances and ratios; interval ends within 0.03 (ratios) and 3.5 points (loss differences), every C-reading the same.

## Debate: XSITE, result, 2026-12-24
- Optimist: rules first, unseen days, E2 within the limit from any home and the longest distance of all ten.
- Skeptic: C1 passes by 0.3 points; the strong version (C3) fails; the limit is exceeded by nobody unless the home is one light-wind roof with 48 segments.
- Methodologist: paired, both sets resampled, small-sample control; but S8 was open, so it can never be a primary result.
- Supported: C1, C2, C4, C5. Open: C3. Decision input: Proceed to the paper with this as the second message in one paragraph, not as the headline.
