# CRC: E2 v5 against Crocoll's quadrotor vehicle-model navigation (dev, result)
Run 51583867276 (commit 163ff13, 2026-12-24, 39 machines, 74 min, no failed job); criteria `CRC_criteria.md`, evaluator `experiments/ml/crc_eval.py`, both committed before the flights (48c06ee).
139 dev segments x 5 flyers = 695 flights. **Dev numbers: never a paper result.** E2 v5 was developed on these segments, the rival was not, so the ratios lean towards E2.

**Mechanics PASS:** 695 of 695 flights complete, no non-entry, every build holds its constant wind law, `e2cm5` repeats the run `fc` exactly (L20, L50).

**Reading (rule of Section 4): AHEAD at +-10 m and at +-25 m** against the strongest build, `crc5x_pool`.

| E2 flies farther than (equal safety) | +-10 m | +-25 m |
|---|---|---|
| `crc5` as published | 1.237 [1.142, 1.321] | 1.588 [1.409, 1.891] |
| `crc5n` + noise awareness | 1.180 [1.110, 1.267] | 1.515 [1.338, 1.772] |
| `crc5n_pool` + best constant wind law | 1.139 [1.056, 1.213] | 1.380 [1.179, 1.614] |
| **`crc5x_pool`, the strongest build** | **1.126 [1.067, 1.203]** | **1.276 [1.142, 1.486]** |

- Mean safe distance at +-10 m: E2 98.6 m (2 lost), builds 79.8 / 83.6 / 86.6 / 87.6 m (4 / 3 / 6 / 4 lost). At +-25 m: 184.2 m (6 lost) against 116.0 / 121.6 / 133.5 / 144.4 m (5 / 5 / 6 / 11 lost).
- By wind class, strongest build, light / moderate / strong: 1.18 / 1.12 / 1.07 at +-10 m, 1.42 / 1.28 / 1.08 at +-25 m (no interval computed per class; strong wind is not claimed).
- **What the lead is made of:** `crc5x_pool` / `e0cm5_pool` = 0.991 [0.969, 1.041] and 0.983 [0.951, 1.038]. Crocoll's method with everything of our base equals E2 without wind learning. What is left, 1.13 / 1.28, is the learned wind law.
- Independent recomputation (own code, same tables): every mean distance, lost count and ratio above agrees to the printed digits.

## What must be said with it
1. **Unphysical drag on a few flights.** The drag scale at the entry is negative on 5 / 3 / 2 of 139 flights in `crc5` / `crc5n` / `crc5n_pool`, never in `crc5x_pool`. Without the flights outside 0.3-3 the ratios are
   1.171 / 1.171 / 1.133 at +-10 m and 1.493 / 1.441 / 1.300 at +-25 m (`analysis/diag_next/crc_drag_sign.txt`; not pre-registered). HYPOTHESIS: the broad prior (100 %, our choice) lets the filter settle on a
   mirrored solution (drag and airspeed both with the wrong sign). So the ratio against "as published" is quoted only together with this; the reading uses `crc5x_pool` and does not depend on it.
2. On S8 the lead over E2 without wind learning was 1.084 at +-10 m against 1.116 here; since `crc5x_pool` behaves like that flyer, about 1.08-1.10 is to be expected on the S8 segments (HYPOTHESIS).
3. All of it is simulation with measured wind; Crocoll's own results are real flights in calm wind and are not comparable.

## Next, only when the user names it
As fixed in Section 4: `crc5x_pool` and `crc5n` on the 600 S7 segments (1200 flights) to freeze their scales, then the same two on the 600 S8 segments (1200 flights), reported as a rival added after the test set was
opened. Nothing of E2 or of the rival is changed in between.
