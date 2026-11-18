# RD development result (G3f seeds; no decision)

- Output: `RD_dev_output.txt`.
- Criteria: `RD_criteria.md` (revised design: drift curve + predictive factor).

## Checks

- **(i)** All 76 uncorrected flights equal E1hr exactly.
- **(ii)** All 279 flights have the expected number of rehearsals.
- **(v) Right after the loss?**
  - **Low vibration:** the correction made L* longer in 21–28 flights and shorter in 3–6, per cell and W. The error at 30 s was smaller in 28 of 34 and 31 of 34 flights.
  - **Mid and high vibration:** longer in 12–27 flights, shorter in 5–10. The factor f is lower there (median 0.26–0.41).
  - So the learned drift is mostly right after the loss, and most of all at low vibration. A minority of corrected flights (about 10–30 %) got shorter.

## E1hd against E1hr

The drift step adds most at low vibration:
- light wind, low vibration: +32 / +40 %;
- moderate wind, low vibration: +12 / +22 %;
- elsewhere +1–6 %.

It is never below E1hr: all CIs reach 1 or more.

## E1hd against the best competitor

| cell | W 20 | W 50 | |
|---|---|---|---|
| light wind, low vibration | 1.17 [1.04, 1.35] | 1.18 [1.02, 1.50] | **wins** (E1h was behind here) |
| light wind, mid vibration | 1.33 | 1.43 | **wins** |
| light wind, high vibration | 1.37 | 1.44 | **wins** |
| moderate wind, high vibration | 1.16 [1.02, 1.35] | 1.19 [1.05, 1.54] | **wins** |
| moderate wind, low vibration | 1.03 [0.92, 1.22] | 1.07 [0.94, 1.28] | ahead, CI includes 1 |
| moderate wind, mid vibration | 1.05 [0.95, 1.16] | 1.11 [0.98, 1.31] | ahead, CI includes 1 |

- 4 of 6 cells win at both W, and no cell is below.
- By the decision rule (all six), the same numbers on new seeds would FAIL in the two moderate-wind cells, low and mid vibration.

## Caution

These seeds have now been looked at in CE, AB, RH and RD. The design was revised on them, so they say nothing about new seeds. The decision is the block-G run.
