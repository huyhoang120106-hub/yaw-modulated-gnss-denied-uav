# KC result: the KS anomaly's mechanism on more segments (diagnosis)

Run: Octave in this session, 2026-12-02. `kc_run` / `kc_eval`, rules in `KC_criteria.md` (fixed before any flight).
- Segments 92751–92758 have all four variants: 32 flights.
- The batch hit the session's 2-hour background limit (after a container restart) before 92759–92760, and was not restarted.
- In two flights the cut variants did not enter the final pass (92754, kcn1 / kcn8).

## Verdict by the fixed rules: **not confirmed**

| set | G > 3 | median G | median e30 / e60 / e200 [m] | median L\*100 / L\*200 [m] | median NEES60 |
|---|---|---|---|---|---|
| kcs1 (1 %) | 1 / 8 | 0.92 | 22.5 / 38.4 / 337.5 | 324 / 507 | 0.98 |
| kcs8 (8 %) | 2 / 8 | 1.00 | 38.6 / 73.4 / 243.0 | 236 / 453 | 2.10 |
| kcn1 (1 %, path cut) | 0 / 7 | 0.60 | 25.2 / 36.5 / 342.5 | 306 / 436 | 0.64 |
| kcn8 (8 %, path cut) | 0 / 7 | 0.67 | 32.0 / 38.1 / 338.4 | 283 / 441 | 0.81 |

- **M-gust: not met.** kcs8 routes the wind into the gust (G > 3) on 2 of 8 segments (92754: 6.0; 92757: 7.3). The rule needs ≥ 6 of 10. The two missing segments cannot reach it.
- **M-claim: not met.** Median L\*200 kcs1 / kcs8 = 1.20 (the rule needs ≥ 1.3); kcn1 / kcn8 = 1.00.
  - MATLAB's KS on these 10 segments gave 1.41. Octave and MATLAB differ per flight.
- Logged:
  - kcn8 / kcs1 = 0.96;
  - cutting the path helps where the gust routing happens (92757: L\*200 265 / 305 vs 110 / 195);
  - it hurts elsewhere (92756: 348 vs 1522 / 1066).

**Reading (hypotheses only):** the gust routing found on seed 92781 is real but occasional, about 2 of 8 strong segments at 8 %. It is not the general explanation of KS's claim effect. `KS_debug.md`'s "the claim effect is mostly this structural flaw" is withdrawn as a general statement.

## The stale-bias defect IS general (logged; kcs1 flights, filter bias at the final entry)

| seed | filter bias | truth | error [m/s²] | claimed sd | calibration's own bias (cal.b) |
|---|---|---|---|---|---|
| 92751 | −0.27 / 0.59 | 0.64 / 0.00 | 1.09 | 0.053 | 0.65 / 0.06 |
| 92752 | −0.39 / −0.49 | −0.14 / −0.52 | 0.25 | 0.051 | −0.10 / −0.52 |
| 92753 | −0.77 / 1.2 | −0.80 / −0.32 | 1.55 | 0.053 | −0.79 / −0.17 |
| 92754 | −1.0 / 0.52 | 0.06 / −0.18 | 1.31 | 0.025 | 0.20 / −0.15 |
| 92755 | 0.22 / 0.54 | −0.20 / 0.46 | 0.43 | 0.053 | −0.07 / 0.22 |
| 92756 | 0.32 / 0.12 | 0.31 / 0.07 | 0.05 | 0.052 | 0.41 / 0.11 |
| 92757 | −0.76 / −0.82 | −0.71 / 0.17 | 0.99 | 0.042 | −0.79 / 0.07 |
| 92758 | −1.0 / −2.0 | −0.63 / −0.56 | 1.51 | 0.043 | −0.69 / −0.43 |

- In 7 of 8 segments the filter's bias at the final entry is off by 0.25–1.55 m/s², 5–60× its own claimed sd.
- The calibration's own fit is off by only 0.04–0.27 (median about 0.15).
- The calibration step discards that value and keeps the stale, over-confident bias (`KS_debug.md`, second defect).
- With a drag slope of about 0.4 /s, a 1 m/s² bias error is about 2.5 m/s of air-velocity error after the loss.

## Next (to the user)

Stage **BR** (bias re-initialisation at the calibration):
- set the bias state from the calibration's fit;
- give it an honest covariance (e.g. from the fit's two-half spread, as the drag);
- zero its cross-covariances.

Criteria first, then an Octave pilot and the user's MATLAB run on the 150 segments.
