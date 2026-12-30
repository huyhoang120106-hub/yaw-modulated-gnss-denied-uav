# CRC on S7: scales of the two Crocoll builds (calibration, result)
Run 51598621013 (commit d2fb563, 2026-12-24, 79 parts, 112 min, no failed job), 600 S7 segments x `crc5n`, `crc5x_pool` = 1200 flights. Rule and program committed before (2978915, `CRC_criteria.md` Section 6). Output `CRC_calib.json.txt`.

**Mechanics PASS. Scales frozen: `CRC_calib.json`, sha256 `5f62b07c06f38e9af43e9430eab9a84cb0920b93c5c73d3ed7525752cfdc8ed7`.** `S7_calib_v5d.json` and E2's scales (1.2 / 1.3) are unchanged.

| | scale W 20 / W 50 | E2 farther, +-10 m | E2 farther, +-25 m | lost of 600 (W 20 / W 50) |
|---|---|---|---|---|
| `crc5x_pool` (strongest build, **opponent**) | 1.2 / 1.4 | **1.088 [1.070, 1.106]** | **1.259 [1.215, 1.306]** | 14 / 12 |
| `crc5n` (his method + noise awareness) | 1.2 / 1.4 | 1.132 [1.112, 1.153] | 1.434 [1.382, 1.487] | 14 / 13 |
| `e0cm5_pool` (E2 without wind learning, older flights) | 1.2 / 1.4 | 1.088 [1.069, 1.106] | 1.261 [1.216, 1.306] | 14 / 13 |

E2: mean safe distance 86.1 m (14 lost) and 156.3 m (17 lost). In-sample for every flyer: **not a paper result.**
- Strongest build by wind class, light / moderate / strong: 1.16 / 1.09 / **1.00** at +-10 m, 1.47 / 1.26 / 1.03 at +-25 m. **In strong wind there is no lead at +-10 m.**
- The dev ratio (1.126) shrank to 1.088, as expected in `CRC.md`; it equals the lead over E2 without wind learning, so Crocoll's method at its best and our base without learning are the same thing in distance.
- `crc5n` flies farther than IAE and VB (76.1 m against 71.2 and 71.1 m) and about as far as the strongest PX4 (77.0 m): it is a serious rival, not a straw man.
- Two segments (94402, 94446) end before the final pass for both builds; no flip. Unphysical drag scale (outside 0.3-3) on 15 of 600 flights of `crc5n` (6 negative), on none of `crc5x_pool`; they stay in the score.
- Independent recomputation (own code, loss read from the true distance, own bootstrap): the same scales, lost counts and ratios; interval ends within 0.002.

**Reading:** E2 / opponent > 1, no weak build -> both builds on the 600 S8 segments are proposed, with these scales, judged by the rule of P1 (lower 90 % end > 1 at W 20) and reported as a rival added after the test set was opened.
It needs an amendment of the S8 release guard (it accepts only the ten S8 flyers), written before the flights. Only when the user names the run.
