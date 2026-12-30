# RL: the wind law of E2 on real Matrice 100 flights: RL-1 PASS

Criteria, code and dev values committed in eab2832 before any test-day flight was opened (`RL_criteria.md`). Data doi 10.1184/R1/12683453 (CC BY 4.0). Test: 99 flights, 8 days (10 flights of 113 too short or
with a gap; one test day lost that way), 258 cuts at the main horizon. Full table: `analysis/diag_rl/m100_test_report.txt`.

| at 30 s without GNSS, test days | value | threshold | |
|---|---|---|---|
| P1 rank correlation of E2's own sigma with the real error | 0.43 [0.35, 0.48] | lower > 0.2 | PASS |
| P2 real error inside E2's own 95 % ellipse; median NEES/2 | 86 %; 0.77 | >= 80 %; 0.35-1.40 | PASS |
| P3 log score, own law minus fixed wind process (density 0.05) | 13.3 [9.1, 18.1] | lower > 0 | PASS |

| bound from | inside own 95 % | median sigma, m | median real error, m |
|---|---|---|---|
| E2's law, learned in the flight | 86 % | 17.1 | 20.4 |
| one fixed law tuned on the dev days | 100 % | 32.5 | 18.7 |
| fixed density 0.05 (PX4's default value; not PX4's filter) | 29 % | 5.4 | 21.5 |

- The test days were calmer than the dev days (median 60 s wind std 0.73 against 1.12 m/s). The law tuned on the dev days is then about twice too wide; E2's law followed the wind with nothing re-tuned.
  P4 (not gating): own better than the dev law, 0.42 [0.19, 0.60] at 30 s; not distinguishable at 60 s (0.13 [-0.14, 0.33]).

## Limits, to be stated wherever this is used
1. **Simple rival as good:** the plain std of the last 60 s of observed wind ranks the flights as well (0.43) and scores the same or better (own minus std -0.04 [-0.09, 0.01] at 30 s; -0.17 [-0.26, -0.10] at 60 s).
   It needs a scale per horizon fitted on other flights; the law does not. On 3-minute flights the law's extra content (time constants, drift) cannot show.
2. The law makes the bound honest; it does not make the position better (20.4 m against 18.7 m with the dev law).
3. Slightly overconfident: 86 %, not 95 %.
4. Only the law and the held wind were tested, in a Python replay. Not the full E2 v5 filter, IAE, VB or PX4's filter: the log is 10 Hz and strapdown on it drifts about 66 m in 30 s (dev).
5. Drag and mounting bias come from the same airframe's dev flights. Learned only in the short part before the cut, the bound is far too small (dev).
6. The reference is the GNSS/INS output (2 m), the vertical velocity is taken from the log, one airframe, one field, 8 days. Cuts of one flight overlap: with only the first cut of each flight, n = 99,
   rho 0.29 and 82 % inside (computed after the result).

The test days are spent: no further tuning may be judged on them.
