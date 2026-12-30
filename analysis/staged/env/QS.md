# Stage QS — result: FAIL at QS-0 (2026-12-05)

Criteria: `QS_criteria.md` (commit 9f35be2, before the run). Output: `QS_output.txt`. Script: `experiments/p2/qs_diag.m`.

## Verdict

QS-0 FAIL. The check of how the truth wind is matched to E2's samples did not pass, so the rest of the stage
(QS-INFL / QS-TRUE on the 15 interim segments) was not run. No verdict on H-qstrong. Nothing changed.

| pilot 92754 (strong) | corr N | corr E | mean(obs − true) N | E | QS-0 rule |
|---|---|---|---|---|---|
| e2cm | 0.837 | 0.924 | −0.316 | −0.562 m/s | corr ≥ 0.9 and \|mean\| ≤ 0.5: FAIL (corr N, mean E) |
| e0cm | 0.838 | 0.920 | −0.344 | −0.563 m/s | FAIL (same) |

Numbers computed in the same run (reported as raw output, not read as a verdict):

| law fitted to (e2cm, pilot samples 65–406 s) | sig m/s | T s | q m/s/√s | sn m/s |
|---|---|---|---|---|
| logged in the flight | 0.562 | 0.81 | 0.0674 | 0 |
| observed wind, refitted here | 0.561 | 0.81 | 0.0677 | 0 |
| truth wind at the same times | 0.863 | 0.89 | 0.0779 | 0.351 |
| error (observed − truth) | 0.422 | 0.98 | 0 | 0.400 |

The refit reproduces the logged law (0.0677 vs 0.0674), so the fitter and the logged samples are read correctly.

## Hypotheses for the FAIL (not tested, no fix)

- H-QS0a (rule, not the data): QS-0 mixes two things, the time mapping and E2's real observation error. The
  observed wind is built from the block-mean specific force with the filter's ±15 % drag model, so in 13 m/s
  wind an offset of 0.3–0.6 m/s and a loss of the fast gust (obs sig 0.56 vs true 0.86; truth's fast part
  sn 0.35) are expected even with a correct mapping. The threshold 0.9 / 0.5 m/s was set without knowing that size.
- H-QS0b (a real mapping error): the sample is stamped at the fix time while the specific force is the
  mean of the preceding block, so the observation lags the truth by about half a block; or the segment's
  start is off.
- A lag scan of corr(obs, truth) (peak at 0 vs at a half block), and a comparison with the truth
  block-averaged the same way, would separate the two. That is a new stage with its own criteria.

## Lesson

A mapping check must test the mapping alone (against a quantity with no estimation error), not the
observation's error. Recorded in `analysis/LESSONS.jsonl`.
