# RV1 result: accelerometer white-noise level of real Pixhawk 4 quadrotors

- Criteria: `RV1_criteria.md` (2fb532b), with revision 1, a code-only fix before any download (gzip index).
- Data: PX4 Flight Review, FMU-v5 quadrotors, one log per vehicle, B2a vehicles excluded, 2026-11-14.
- 62 logs downloaded, **40 eligible**. Not eligible: 13 missing a topic, 6 with no steady segment, 3 with an IMU rate outside 180–260 Hz.
- Output: `RV1_summary_output.txt`.

## Decision: **REVISE** (by the rule fixed before the download)

| statistic: E1g's per-sample white noise, σ [m/s²] | value |
|---|---|
| p10 / p25 / median / p75 / p90 | **0.82 / 1.51 / 2.71 / 5.07 / 7.39** |
| min / max | 0.013 / 12.98 |
| hover (n 30) / moving (n 10), median | 2.17 / 3.55 |
| share inside the simulated core range [0.15, 0.85] | 0.10 |
| share above 0.85 / above 2.8 | 0.88 / 0.50 |
| lag-1 correlation of the first differences | median −0.50 (white); p10 −0.84, p90 −0.11 |

The simulated core range covers only 10 % of the real vehicles. The real per-sample noise at the filter rate is mostly **1–7 m/s²**.

## What the numbers say (descriptive)

- **The simulated levels were defined on another time scale.**
  - The 0.15–0.85 m/s² levels come from B2a's drag-fit residual. That fit ran on **10 Hz windows**, where the high-frequency noise averages out.
  - The simulation injects them as **per-sample white noise at 200 Hz**.
  - The two agree roughly in scale: real noise of 2.7 m/s² per sample averages to about 2.7/√20 ≈ 0.6 m/s² over 0.1 s, inside B2a's range.
  - So the simulation used a per-sample level about 3–8× too low. Its 2.8 m/s² "outlier" case is close to a typical real vehicle.
- **The real noise is white at the sample level** (median lag-1 correlation of the differences −0.50), as the simulation assumes.
- **Well-known airframes are not low:**
  - PX4 Vision Dev Kit 0.83;
  - Generic 250 Racer 0.57;
  - Holybro QAV250 1.67;
  - **Holybro S500: 2.16, 3.44, 5.68**.

  So most of this is the normal sensor and vibration noise of flying multirotors, not damage. Whether some logs are from unhealthy vehicles is not known: no health indicator was read here.

## Consequences (by the committed rule and the user decision of 2026-11-14)

- In G5, the 3D stages and the safety map, the simulated vibration is drawn per seed from the measured per-log distribution of the **healthy subset**. That subset is defined by PX4's own logged health indicators, with thresholds sourced from the PX4 documentation in the next stage's criteria (`decisions.md`, 2026-11-14).
- **For E1g this matters:**
  - G1b passed at 0.15 and 0.85 m/s² and **failed at 2.8 m/s²** (`E1a.md`: ratios 1.3–14.7);
  - the median real vehicle is near 2.7 m/s².
  - The gust measurement must therefore be re-checked, and probably improved, at realistic noise before it is built on. This goes to the user.
- G3 (running) uses 0.15 / 0.85 m/s². It stays a valid development comparison at those levels. Its numbers do not represent a typical real vehicle.

## Per log (40 eligible; the IDs are excluded from the P5a test list)

| sigma [m/s^2] | rho diff | IMU rate | segments | airframe | log id |
|---|---|---|---|---|---|
| 0.013 | -0.50 | 203 | hover | Generic Quadcopter | 446a25d4-a7c8-460a-80be-a6dbb8cdfc24 |
| 0.184 | -0.09 | 200 | hover | Generic Quadcopter | 18df1b8a-1fd3-421a-bb41-26b41f605555 |
| 0.565 | -0.30 | 200 | hover | Generic 250 Racer | 9fdb716a-6e25-45c7-a644-54e067f5514b |
| 0.754 | -0.03 | 250 | moving | (blank) | b673ea96-3bf0-4114-9f9f-5d26ae8dcb85 |
| 0.825 | -0.11 | 200 | hover | PX4 Vision Dev Kit v1 | f8a30191-354a-445a-bd59-0d745ea399ff |
| 0.850 | 0.09 | 203 | moving | Generic Quadcopter | 48451f3b-3b5a-47c0-82d8-7332fd5b0e22 |
| 1.044 | -0.44 | 201 | hover | Generic Quadcopter | 9008c33e-6e80-4cbc-ab8f-fb2123fedff9 |
| 1.105 | -0.72 | 200 | hover | Generic Quadcopter | 00a65a6f-5b34-4c64-ab48-cc90a0ffc147 |
| 1.321 | -0.84 | 222 | hover | Generic Quadcopter | 44e508fd-489a-4d6a-9192-fd28edb0294a |
| 1.402 | -0.42 | 200 | hover | Generic Quadcopter | 11a5ce93-2db2-4841-8121-981543d8824c |
| 1.548 | -0.88 | 200 | hover | Generic Quadcopter | fb2dae48-819c-477b-be56-142d2fc5a3cc |
| 1.576 | -0.39 | 199 | hover | Generic Quadcopter | 41f8de9c-f17b-4989-b646-b65feae27ef6 |
| 1.671 | -0.57 | 200 | hover | Generic Quadcopter | 390320fe-9110-4fe1-9d4f-a7619e381040 |
| 1.673 | -0.13 | 200 | hover | HolyBro QAV250 | 3622fe91-c8c1-4cbc-b2b0-6b3a945cd879 |
| 2.085 | -0.69 | 200 | hover | Generic Quadcopter | 053b71f5-e595-45eb-83d2-3784009ed9f6 |
| 2.114 | -0.39 | 200 | hover | Generic Quadcopter | 5803395f-4c96-4439-b049-9defcda61d41 |
| 2.156 | -0.50 | 200 | hover | Holybro S500 | e6931a7a-85d1-4483-bde7-b5bab8e751e4 |
| 2.187 | -0.16 | 200 | hover | Generic Quadcopter | 9a1f57ab-de3e-4eb4-b021-6665d4158ff3 |
| 2.343 | -0.74 | 222 | moving | Generic Quadcopter | 0228cc1e-b084-49b2-adab-84bf44a3e066 |
| 2.589 | -0.63 | 222 | hover | Generic Quadcopter | a9d5caa6-2240-4367-a109-5640317b1fb5 |
| 2.822 | -0.24 | 200 | hover | Generic Quadcopter | 3f80f9c7-cc5d-4c8c-80cb-57ebcacd5615 |
| 3.034 | -0.37 | 199 | moving | Generic Quadcopter | 6787d6f7-6743-40a6-92ab-4697236ea254 |
| 3.165 | -0.71 | 200 | hover | Generic Quadcopter | 54d6ec4d-a4b2-44d5-94d1-841799d8835c |
| 3.322 | -0.44 | 200 | moving | Generic Quadcopter | 0522f4e0-24a0-4e44-9be7-9fd558bf4b9a |
| 3.443 | -0.86 | 200 | hover | Holybro S500 | 7017c3d7-9606-427a-9c70-21b9399aca6c |
| 3.566 | -0.59 | 199 | hover | Generic Quadcopter | 379a5514-8fb3-41d3-a733-a69169a76521 |
| 3.779 | -0.76 | 250 | moving | (blank) | 8b8adf6b-0bcb-49c0-a684-0f23685c4e71 |
| 4.140 | -0.53 | 200 | hover | Generic Quadcopter | 5069b6cf-11b4-4ada-8034-d2c0b4a322f7 |
| 4.376 | -0.93 | 200 | moving | Generic Quadcopter | c8ca2837-f915-47fb-b91c-ca94803041f8 |
| 4.897 | -0.44 | 223 | hover | Generic Quadcopter | 43ed9efa-b877-4ff2-a2d1-b12206d15c02 |
| 5.584 | -0.63 | 200 | moving | Generic Quadcopter | 15717b71-598a-4a7f-84ba-24785e61f3ce |
| 5.681 | -0.65 | 200 | hover | Holybro S500 | cb1b83cc-9188-4247-817f-d8a430ec4155 |
| 6.369 | -0.84 | 200 | moving | Generic Quadcopter | 44ba09d3-c45c-47ae-8082-47fbdf60d5c0 |
| 6.630 | -0.09 | 200 | hover | Generic Quadcopter | c1793713-f85b-4ab4-8daf-a1eb727e1d3d |
| 7.105 | -0.48 | 200 | hover | Generic Quadcopter | 8f90b19f-1f90-480a-a550-bed1951ee260 |
| 7.340 | -0.65 | 200 | moving | Generic Quadcopter | 1d8cf1eb-8b15-44b7-9ccb-a86115134d9e |
| 7.797 | -0.45 | 200 | hover | Generic Quadcopter | 5f29d32c-98eb-491f-b1d0-2666782cc99a |
| 12.063 | -0.77 | 222 | hover | Generic Quadcopter | 9808cda2-49e2-4aa7-b10b-e98d5356d2e1 |
| 12.119 | -0.25 | 200 | hover | Generic Quadcopter | 53ec5698-30f3-45cd-afc1-ce58ff9c427d |
| 12.983 | -0.55 | 200 | hover | Generic Quadcopter | 68689b33-6b38-4d00-b2ee-d85305842e41 |
