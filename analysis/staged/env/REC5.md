# rec5: does the drag measurement before the loss spoil E2 in strong wind? **NOT SUPPORTED** (2026-12-23)

Criteria: `REC5_criteria.md` (before the run). Run 51301895324, commit 590ad72, 40 flights of `e2cm5` on dev segments. Diagnosis, not a result for the paper.

- **Check A PASS:** 40 of 40 files, record from 130-140 s before the entry to 60 s after it, position errors identical to the same flights of the run `fc`.
- **Check B PASS on the 20 strong flights** (3908 samples at 1 Hz, difference 0 to the printed 1e-6 m). The light and moderate flights were not replayed: the rule below is read on strong wind only, and it was decided.
- **Reading (rule fixed before the run: at least 15 % less growth, upper end of the interval below 1):**

| strong wind, 20 flights, 17 days | as flown | drag measurement off before the entry | ratio, 90 % day interval |
|---|---|---|---|
| rms growth of the position error in the first 10 s | 1.21 m | 1.27 m | **1.046 [0.984, 1.127]** |
| median time to 10 m error | 25.8 s | 25.5 s | 0.990 [0.900, 1.262] |

  10 of 20 flights are better without it, 10 worse: no effect.

**Consequence (fixed before the run): no E2 v6. E2 v5 goes to S8 as it is, and the paper reports the strong-wind limit.** The other variants of the sweep were a design aid for a v6 and were not run.
What is left unexplained: E2's speed error on East in strong wind is about 1.4-1.7 times PX4's in the first second and a half after the loss. Not the learned law (`STRONG_diag.md`), not the drag measurement before the loss (here).
Limits: open loop, one flyer, 20 flights.
