# RV1b result: healthy vehicles by PX4's own criteria

- Criteria: `RV1b_criteria.md` (848d4ad), committed before any download.
- Output: `RV1b_summary_output.txt`.
- The 40 RV1 logs were downloaded again, with 0 errors.

## Decision: **INSUFFICIENT** (11 healthy < 15; by the rule fixed before the download)

| criterion | counts |
|---|---|
| H1, PX4 raw-acceleration rule (z trace touching x/y in hover or slow flight) | separated 12, **TOUCH 25**, not evaluable 3 |
| H2, accelerometer clipping in air | no clipping 30, **CLIPPING 8**, not evaluable 2 |
| **healthy** (H1 separated and no clipping) | **11 of 40** |

## What the numbers say (descriptive)

- **Most Flight Review vehicles in this sample have vibration that PX4's own rule calls too high:** 25 of 37 evaluable. This is what the user expected: a normal, well-maintained vehicle vibrates much less.
- **Per-sample white noise σ** (the RV1 statistic):
  - healthy (n 11): **0.013, 0.18, 0.75, 0.83, 1.04, 1.11, 1.32, 1.40, 1.55, 1.67, 2.16 m/s²**, median **1.1**;
  - the rest (n 29): median 3.6 (p10 1.65, p90 8.65).
- The PX4 rule separates the two groups cleanly: every healthy vehicle is at ≤ 2.16 m/s², and every vehicle above 2.2 m/s² fails H1 or H2.
- The simulated core levels (0.15 / 0.85 m/s² per sample) are at the **low end** of the healthy vehicles. A typical healthy vehicle is near **1.1 m/s²**, and the healthy upper end near **2.2 m/s²**.
- The 2.8 m/s² level, at which E1g's gust measurement failed (E1a), is **above every healthy vehicle** here.

## What the rule says next

INSUFFICIENT: "more logs or another rule go to the user". The natural continuation is more logs with the same rule (new vehicles, the same RV1 / RV1b method). At about 30 % healthy, about 60 more eligible logs would give 15–20 more healthy vehicles.

## Per log

| sigma | H1 | xy P99.9 / z P0.1 [m/s^2] | slow s | H2 | clip | healthy | log id |
|---|---|---|---|---|---|---|---|
| 0.013 | separated | 0.1 / 9.6 | 183 | no clipping | 0 | yes | 446a25d4-a7c8-460a-80be-a6dbb8cdfc24 |
| 0.184 | separated | 1.4 / 4.8 | 272 | no clipping | 0 | yes | 18df1b8a-1fd3-421a-bb41-26b41f605555 |
| 0.565 | TOUCH | 9.1 / 7.6 | 338 | no clipping | 0 | no | 9fdb716a-6e25-45c7-a644-54e067f5514b |
| 0.754 | separated | 4.7 / 5.4 | 70 | not evaluable | - | yes | b673ea96-3bf0-4114-9f9f-5d26ae8dcb85 |
| 0.825 | separated | 2.7 / 7.4 | 92 | no clipping | 0 | yes | f8a30191-354a-445a-bd59-0d745ea399ff |
| 0.850 | separated | 4.6 / 5.8 | 109 | CLIPPING | 1134 | no | 48451f3b-3b5a-47c0-82d8-7332fd5b0e22 |
| 1.044 | separated | 4.7 / 5.6 | 179 | no clipping | 0 | yes | 9008c33e-6e80-4cbc-ab8f-fb2123fedff9 |
| 1.105 | separated | 2.4 / 7.5 | 178 | no clipping | 0 | yes | 00a65a6f-5b34-4c64-ab48-cc90a0ffc147 |
| 1.321 | separated | 5.3 / 7.0 | 528 | no clipping | 0 | yes | 44e508fd-489a-4d6a-9192-fd28edb0294a |
| 1.402 | separated | 3.5 / 6.9 | 248 | no clipping | 0 | yes | 11a5ce93-2db2-4841-8121-981543d8824c |
| 1.548 | separated | 4.4 / 6.9 | 726 | no clipping | 0 | yes | fb2dae48-819c-477b-be56-142d2fc5a3cc |
| 1.576 | TOUCH | 6.2 / 2.6 | 263 | no clipping | 0 | no | 41f8de9c-f17b-4989-b646-b65feae27ef6 |
| 1.671 | TOUCH | 5.4 / 4.0 | 3968 | no clipping | 0 | no | 390320fe-9110-4fe1-9d4f-a7619e381040 |
| 1.673 | separated | 5.9 / 7.7 | 567 | no clipping | 0 | yes | 3622fe91-c8c1-4cbc-b2b0-6b3a945cd879 |
| 2.085 | TOUCH | 5.7 / 3.6 | 269 | no clipping | 0 | no | 053b71f5-e595-45eb-83d2-3784009ed9f6 |
| 2.114 | TOUCH | 7.4 / 0.9 | 161 | no clipping | 0 | no | 5803395f-4c96-4439-b049-9defcda61d41 |
| 2.156 | separated | 5.5 / 7.1 | 253 | no clipping | 0 | yes | e6931a7a-85d1-4483-bde7-b5bab8e751e4 |
| 2.187 | TOUCH | 6.7 / 5.0 | 292 | CLIPPING | 11 | no | 9a1f57ab-de3e-4eb4-b021-6665d4158ff3 |
| 2.343 | not evaluable | - | 12 | no clipping | 0 | no | 0228cc1e-b084-49b2-adab-84bf44a3e066 |
| 2.589 | TOUCH | 9.8 / 0.0 | 200 | no clipping | 0 | no | a9d5caa6-2240-4367-a109-5640317b1fb5 |
| 2.822 | TOUCH | 9.4 / 4.0 | 164 | CLIPPING | 59 | no | 3f80f9c7-cc5d-4c8c-80cb-57ebcacd5615 |
| 3.034 | not evaluable | - | 0 | no clipping | 0 | no | 6787d6f7-6743-40a6-92ab-4697236ea254 |
| 3.165 | TOUCH | 7.3 / 0.0 | 693 | no clipping | 0 | no | 54d6ec4d-a4b2-44d5-94d1-841799d8835c |
| 3.322 | TOUCH | 7.0 / 5.7 | 64 | no clipping | 0 | no | 0522f4e0-24a0-4e44-9be7-9fd558bf4b9a |
| 3.443 | TOUCH | 9.5 / 0.6 | 184 | CLIPPING | 1 | no | 7017c3d7-9606-427a-9c70-21b9399aca6c |
| 3.566 | TOUCH | 11.4 / 1.8 | 174 | no clipping | 0 | no | 379a5514-8fb3-41d3-a733-a69169a76521 |
| 3.779 | TOUCH | 10.3 / 4.3 | 36 | not evaluable | - | no | 8b8adf6b-0bcb-49c0-a684-0f23685c4e71 |
| 4.140 | TOUCH | 10.1 / 5.1 | 224 | no clipping | 0 | no | 5069b6cf-11b4-4ada-8034-d2c0b4a322f7 |
| 4.376 | TOUCH | 4.7 / 0.4 | 84 | no clipping | 0 | no | c8ca2837-f915-47fb-b91c-ca94803041f8 |
| 4.897 | TOUCH | 25.6 / 0.6 | 274 | CLIPPING | 3 | no | 43ed9efa-b877-4ff2-a2d1-b12206d15c02 |
| 5.584 | TOUCH | 21.4 / 0.1 | 193 | CLIPPING | 26 | no | 15717b71-598a-4a7f-84ba-24785e61f3ce |
| 5.681 | TOUCH | 11.9 / 3.9 | 941 | no clipping | 0 | no | cb1b83cc-9188-4247-817f-d8a430ec4155 |
| 6.369 | TOUCH | 15.3 / 2.3 | 42 | CLIPPING | 204 | no | 44ba09d3-c45c-47ae-8082-47fbdf60d5c0 |
| 6.630 | TOUCH | 26.5 / 0.1 | 189 | no clipping | 0 | no | c1793713-f85b-4ab4-8daf-a1eb727e1d3d |
| 7.105 | TOUCH | 28.2 / 5.7 | 334 | no clipping | 0 | no | 8f90b19f-1f90-480a-a550-bed1951ee260 |
| 7.340 | not evaluable | - | 6 | no clipping | 0 | no | 1d8cf1eb-8b15-44b7-9ccb-a86115134d9e |
| 7.797 | TOUCH | 45.7 / 0.0 | 311 | no clipping | 0 | no | 5f29d32c-98eb-491f-b1d0-2666782cc99a |
| 12.063 | TOUCH | 29.5 / 0.0 | 212 | no clipping | 0 | no | 9808cda2-49e2-4aa7-b10b-e98d5356d2e1 |
| 12.119 | TOUCH | 33.3 / 0.0 | 313 | no clipping | 0 | no | 53ec5698-30f3-45cd-afc1-ce58ff9c427d |
| 12.983 | TOUCH | 40.1 / 0.0 | 110 | CLIPPING | 12 | no | 68689b33-6b38-4d00-b2ee-d85305842e41 |
