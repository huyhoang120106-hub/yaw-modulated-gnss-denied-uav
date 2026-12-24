# CRC on the S8 segments: MECHANICS FAIL at check R, no verdict (2026-12-24)
Run 51620735742 (commit 0f698b4, released by the user, 79 parts, 111 min, no failed job): 600 S8 segments x `crc5n`, `crc5x_pool` = 1200 flights, all on one commit. Rule, evaluator and guard committed before (e9f1e10, `CRC_criteria.md` Section 7);
nothing that flies or judges changed since. Output: `CRC_S8_output.txt`.

| check | result |
|---|---|
| C0-C2 complete, readable, exported | PASS: 1200 of 1200, 1194 entered and exported |
| L constant law held, E drag estimated and noise measured | PASS |
| **R the reference is the published S8** | **FAIL:** the official export and the published `S8_flights.csv` disagree for `e0cm5_pool` at W 50 |

By Section 7 no ratio is printed and nothing is claimed. **The new flights are not in question; the check compares two old files.**

## Cause (read from the files)
- The two old files count a lost flight by two rules. The export, used by the S8 judge, takes the error **at the stop**. The compact table `S8_flights.csv` was written with stop distance >= the first distance at which the error leaves the corridor (`L50`).
- They differ only at W 50: segment 93431 for `e0cm5` and `e0cm5_pool` (export lost, table not), 93479 and 93673 for `vb5_q05` (one each way). At W 20 and for `e2cm5` they agree on every flight of the ten flyers at the frozen scales. Every stop distance agrees.
- Every number of `S8.md` comes from the judge, i.e. from the export's rule: **no published S8 ratio or loss rate changes.** One sentence of `S8.md` was too strong (the independent recomputation gave "the same lost counts": true at W 20, off by one flight at W 50 for two flyers) and is corrected.
- Check R was therefore written wrongly: it demanded that a table made with one rule equal an export made with the other.
- **Missed warning:** the rehearsal of the evaluator on the official S8 rows, before the flights, already printed R = False. It was read as the expected effect of relabelled flyers and not followed up (`SO_LOI.md` L42).

## Seen already
The independent recomputation (own code) ran in parallel with the evaluator and printed ratios before the FAIL was read: E2 / `crc5x_pool` 1.085 [1.068, 1.102] at W 20 and 1.255 [1.215, 1.297] at W 50. **Not the result of this run**; recorded because any repair of R is decided with these numbers known.

## Proposed repair (needs the user; not done)
R only: the official export is identified by its sha256 (4f076b2f..., the file the S8 judge read), its stop distances must equal the published table (they do), and its lost counts must equal those printed in `S8_judge_output.txt`.
No scale, threshold, reading, flyer or flight changes, and no flight is repeated. The paper's supplement says that this check was corrected after the flights.
