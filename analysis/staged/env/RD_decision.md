# RD decision result (new seeds, block G 92501–92550)

- Criteria: `RD_criteria.md`, fixed before any block-G flight.
- Output: `RD_decision_output.txt`.

## DECISION RD: **FAIL** (by the fixed rule: a win in all six cells at both W)

**Checks.**
- (i) All 90 uncorrected flights equal E1hr exactly.
- (ii) All 291 flights have the expected rehearsal counts.
- No file is missing. 9 infeasible flights per flyer: moderate wind, no usable record.

**E1hd against the best competitor (paired HL, 95 % CI):**

| cell | W 20 | W 50 | wins at both W |
|---|---|---|---|
| light wind, low vibration | 1.13 [0.97, 1.35] | **1.32** [1.07, 1.64] | no (W 20) |
| moderate wind, low vibration | **1.14** [1.01, 1.29] | **1.23** [1.09, 1.41] | **yes** |
| light wind, mid vibration | 1.20 [1.00, 1.42] | **1.35** [1.12, 1.63] | no (W 20, lower bound 1.00) |
| moderate wind, mid vibration | 1.04 [0.94, 1.16] | 1.06 [0.94, 1.19] | no |
| light wind, high vibration | **1.35** [1.14, 1.63] | **1.54** [1.28, 1.87] | **yes** |
| moderate wind, high vibration | 1.04 [0.94, 1.20] | **1.12** [1.01, 1.30] | no (W 20) |

- **Above the best:** 2 of 6 cells at W 20, 5 of 6 at W 50.
- **Not below anywhere:** every point estimate is 1.04 or more, and every CI upper bound is above 1.

**Reported, not the decision.**
- **E1hd against E1h** (the algorithm before RH / RD): +31 to +75 % at low vibration, +5 to +13 % at mid and high vibration in light wind, and level in moderate wind at high vibration (0.98).
- **Check (v):** the learned drift was right after the loss in most corrected flights. The exception is moderate wind, high vibration at W 20: 14 shorter, 8 longer.

## Hypotheses (not tested; nothing changed)

- **H1, W 20 against W 50.**
  - At W 20 the safe distance is short (60–140 m, 12–28 s), so most of it lies in the first segment of the learned drift curve and in the time before the gust model matters.
  - E1hd's gain over the competitors grows with the distance (W 50: 5 of 6 cells).
- **H2, sample size at W 20 in light wind.** The lower bounds are 0.97 and 1.00, with effects of 1.13–1.20 at n = 50. CLAUDE.md asks for N = 200 for reported results. The official comparison is P6 (3D, N = 200).
- **H3, moderate wind at mid and high vibration.** CE3 put E1hd at its practical ceiling there: perfect models would add 0–10 %. The competitors are close, so the margin is small by physics, not by a fixable flaw. At high vibration, W 20, the drift correction shortened more flights than it lengthened (14 / 8), so its predictive factor did not protect it there.

## What it means

**The goal "win in all six cells at both W" is not met on new seeds.**

**What does hold on new seeds:**
- E1hd is never below the best of the four strongest competitors;
- it wins at W 50 in 5 of 6 cells, and at both W in 2.
