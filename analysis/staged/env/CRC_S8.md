# CRC on the S8 segments: E2 against the closest published quadrotor method (Crocoll) on unseen wind: **AHEAD** (2026-12-24)
Run 51620735742 (commit 0f698b4, released by the user, 79 parts, 111 min, no failed job): 600 S8 segments x `crc5n`, `crc5x_pool` = 1200 flights, flown once. Rule, evaluator, scales and guard committed before the flights (e9f1e10, `CRC_criteria.md` Section 7).
Judged with check R repaired after the flights (Section 7.1, commit 2a087cf, user: "Sửa đi"); history below. Output `CRC_S8_output.txt`.

**Mechanics PASS. E2 / `crc5x_pool` at +-10 m: 1.085, 90 % interval [1.068, 1.102] -> AHEAD.** The paper may say that E2 flies farther than this method at equal safety, **with two notes: the rival was added after the test set had been opened, and one reference check was corrected after the flights.**

| E2 farther than | +-10 m (judged) | +-25 m | lost of 600 (W 20 / W 50; E2 15 / 15) |
|---|---|---|---|
| **Crocoll, strongest build `crc5x_pool`** (opponent fixed on S7) | **1.085 [1.068, 1.102]** | 1.256 [1.214, 1.297] | 16 / 15 |
| Crocoll with noise awareness `crc5n` | 1.123 [1.103, 1.142] | 1.415 [1.365, 1.463] | 12 / 8 |
| E2 without wind learning `e0cm5_pool` (S8) | 1.084 [1.067, 1.100] | 1.257 [1.216, 1.297] | 16 / 16 |

- By wind class, strongest build, light / moderate / strong: 1.153 / 1.088 / **1.005 [0.987, 1.027]** at +-10 m, 1.461 / 1.242 / 1.049 at +-25 m. **Strong wind at +-10 m: level.** By source (asit / motus / wfip2) 1.091 / 1.130 / 1.071: ahead in each.
- Lost at the same commanded distance: +-10 m, 87.3 m: E2 2.5 %, strongest build 4.4 % (ratio 1.8 [1.3, 2.9]), `crc5n` 6.8 %; +-25 m, 158 m: 2.5 % against 6.7 % (2.7 [1.8, 4.6]) and 20.1 %.
- Tolerance curve against the strongest build, +-5 / 10 / 15 / 20 / 25 m: 1.02 / 1.11 / 1.16 / 1.19 / 1.26. The lead grows with the tolerated error, as in table T6.
- `crc5x_pool` / `e0cm5_pool` = 0.999 [0.993, 1.005] at +-10 m and 1.001 [0.995, 1.007] at +-25 m: estimating the drag throughout or calibrating it on four loops makes no difference; **what separates E2 from this method at its best is the wind law learned in flight.**
- S7 predicted 1.088 and 1.259: no shrinkage. Dev 1.126 was too high, as noted there.
- 3 segments (93603, 93721, 93777) never enter the final pass, the same for both builds; no flip. Drag scale outside 0.3-3 on 2 of 600 flights of `crc5n` (1 negative), none of `crc5x_pool`.
- Independent recomputation (`analysis/diag_next/crc_s8_indep.py`, own code): the same ratios to 0.001, interval ends to 0.003, except the lost counts at +-25 m by one flight (the two loss rules described below).

## What it does not show
- `crc5x_pool` is not Crocoll's published filter: it has our noise awareness, our pooled wind level and our base. The published filter `crc5` flew on dev only (1.24, not a paper result).
- The gain is moderate and simulated. The two results of `S8.md` that go against E2 stay: the simple wind-std stop on E2's own filter is 5 % better at +-10 m, and strong wind is level.

## History: the first judging stopped at check R
Checks C0-C2, L, E passed; R failed for `e0cm5_pool` at W 50, so no ratio was printed. **The new flights are not in question; the check compares two old files.**

**Cause (read from the files)**
- The two old files count a lost flight by two rules. The export, used by the S8 judge, takes the error **at the stop**. The compact table `S8_flights.csv` was written with stop distance >= the first distance at which the error leaves the corridor (`L50`).
- They differ only at W 50: segment 93431 for `e0cm5` and `e0cm5_pool` (export lost, table not), 93479 and 93673 for `vb5_q05` (one each way). At W 20 and for `e2cm5` they agree on every flight of the ten flyers at the frozen scales. Every stop distance agrees.
- Every number of `S8.md` comes from the judge, i.e. from the export's rule: **no published S8 ratio or loss rate changes.** One sentence of `S8.md` was too strong (the independent recomputation gave "the same lost counts": true at W 20, off by one flight at W 50 for two flyers) and is corrected.
- Check R was therefore written wrongly: it demanded that a table made with one rule equal an export made with the other.
- **Missed warning:** the rehearsal of the evaluator on the official S8 rows, before the flights, already printed R = False. It was read as the expected effect of relabelled flyers and not followed up (`SO_LOI.md` L42).
- Before the repair was decided, the independent recomputation had already printed the ratios (1.085 and 1.255). The repair touches no scale, threshold, reading, flyer or flight; the judged ratio is the one that the same code would have printed.
