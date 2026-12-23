# S7d: the six stronger rivals on the 600 S7 segments (2026-12-23)

Criteria: `S78_criteria.md` Section 18 (commit e9d4f5f, before the flights). Run 51211921641, commit bca2b75, 121/121 jobs, 3600 flights; merged with the 9600 flights of version v5b (13200 rows).
All ratios here are IN-SAMPLE (the scales are chosen on these flights) and are not results of the paper. S8 has not been touched.

**Mechanics: PASS** (M0-M8, M8s, M8c, M10, M4k, M8k). **Freeze: `S7_calib_v5c.json`** (sha256 f5649564df55...). The 16 old flyers, the regime and the margin are identical to `S7_calib_v5b.json` (checked).

Chosen for S8. IAE `iaer1005`, VB `vb5` (the `_q10` / `_q05` members score 0.02 / 0.01 m more, a tie by the 0.1 m rule, first in the list wins); PX4 `e0p_def_cm` (was `e0p_def`); law twin `e0cm5_pool` (was `e0cm5`).
At W 50: `iaer1005_q10`, `vb5_q05`, `e0p_def_cm`, `e0cm5_pool`. S8 flyers (9): `e2cm5 e0cm5 e0cm5_pool iaer1005 iaer1005_q10 vb5 vb5_q05 e0p_def_cm e0p_def` = 5400 flights.

## E2 / rival, mean distance at equal safety, 90 % day bootstrap (103 days)

| rival | W 20 | light | moderate | strong | W 50 | W 50 strong |
|---|---|---|---|---|---|---|
| E2 with the best constant law (`e0cm5_pool`) | 1.088 [1.069, 1.106] | 1.17 | 1.09 | **0.995 [0.975, 1.015]** | 1.261 [1.216, 1.306] | 1.034 [0.982, 1.093] |
| IAE (`iaer1005`; W 50 `_q10`) | 1.208 [1.188, 1.231] | 1.31 | 1.19 | 1.112 [1.087, 1.138] | 1.423 [1.374, 1.472] | 1.176 [1.118, 1.240] |
| VB (`vb5`; W 50 `_q05`) | 1.210 [1.189, 1.233] | 1.31 | 1.19 | 1.115 [1.091, 1.141] | 1.372 [1.323, 1.423] | 1.126 [1.064, 1.195] |
| PX4, clean compass (`e0p_def_cm`) | 1.118 [1.087, 1.148] | 1.29 | 1.11 | **0.954 [0.920, 0.986]** | 1.347 [1.290, 1.404] | 1.049 [0.987, 1.117] |

Section 18 item 8: every in-sample ratio at W 20 is above 1, so the stop rule is not triggered. The class columns are descriptive.

## Lost flights at the same mean commanded distance (S9; E2 at its frozen scale)

| | W 20 (87.6 m) | times E2 | W 50 (159.7 m) | times E2 |
|---|---|---|---|---|
| E2 | 2.3 % | 1 | 2.8 % | 1 |
| best constant law | 4.9 % | 2.1 [1.4, 3.5] | 9.5 % | 3.4 [2.5, 5.0] |
| PX4, clean compass | 7.6 % | 3.3 [2.0, 6.3] | 38.4 % | 13.5 [8.5, 22.9] |
| IAE / VB, q tuned | 8.5 % / 8.5 % | 3.7 / 3.6 | 31.4 % / 30.7 % | 11.1 / 10.8 |
| IAE / VB, as published | 13.2 % / 12.3 % | 5.7 / 5.3 | 44.1 % / 42.5 % | 15.6 / 15.0 |

## Reading
1. Tuned rivals shrink the lead: PX4 from 1.28 to 1.12, the learning itself from 1.13 to 1.09. IAE and VB do not change (1.21). At equal distance the factor against the rivals falls from about 5 to 3.3-3.7.
2. **In strong wind learning the law brings nothing at W 20 (0.995), and E2 is behind the clean-compass PX4 (0.954, interval below 1).** The paper has to say so if S8 repeats it.
3. Exploratory (after the results, `analysis/diag_s7d/strong.py`): the true distance to 10 m error (median) of PX4 without drag does not depend on the wind (126-140 m in every fifth of the gust strength); E2's falls from 254 m
   (calmest fifth) to 121 m (gustiest fifth), below PX4 above about 1.15 m/s of gust. HYPOTHESIS, not tested: in strong gusts E2 still trusts the drag information too much (its wind or drag model is then wrong), while a filter
   that only integrates the accelerometer is not hurt. With the right weight E2 should not fall below pure integration. 9 of E2's 14 lost flights are strong-wind flights, and they set the one common scale c for every wind, so a better strong-wind E2 would
   also lengthen the light-wind distances.

**Correction (2026-12-23, `STRONG_diag.md`): `e0p_def_cm` receives a perfect three-axis magnetic field, which also shows the tilt; E2 receives a heading only. Its rows here compare unequal sensors, in PX4's favour. The hypothesis of item 3 (too much trust in the drag) is replaced by the causes found there.**

Independent recomputation (own code, `analysis/diag_s7d/indep.py`): same scales, ratios equal to three decimals, intervals within 0.002.
