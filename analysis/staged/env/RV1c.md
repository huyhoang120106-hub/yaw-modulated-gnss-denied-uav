# RV1c result: 40 more Pixhawk 4 vehicles

- Criteria: `RV1c_criteria.md` (a0d7f48), committed before any download.
- 60 new logs downloaded, 40 eligible. Output: `RV1c_summary_output.txt`.

## Decision: **INSUFFICIENT** (14 healthy < 15; by the rule fixed before the download)

| | RV1b (40) | RV1c new (40) | together (80) |
|---|---|---|---|
| H1 TOUCH, PX4 raw-acceleration rule | 25 | 28 | 53 |
| H1 not evaluable (too little slow flight) | 3 | 8 | 11 |
| H2 clipping | 8 | 10 | 18 |
| **healthy** | 11 | **3** | **14** |

## What the numbers say (descriptive)

- **Healthy per-sample σ** (n 14): 0.01, 0.18, 0.54, 0.75, 0.83, 1.04, 1.11, 1.24, 1.32, 1.40, 1.55, 1.65, 1.67, 2.16 m/s². The median is **1.17** and the p90 **1.67**. The new healthy vehicles are 0.54, 1.24 (Holybro X500 V2) and 1.65.
- **No healthy vehicle is above 2.2 m/s²** in 80 vehicles. Of the 66 not healthy (or not evaluable), 11 are at or below 2.2.
- **The 2.2 m/s² core level stands.** It is above every healthy vehicle seen. The rule would only have raised it if the healthy p90 were above 2.2, and here it is 1.67.
- **Most uploaded Flight Review logs come from vehicles that PX4's own rule calls badly vibrating:** 53 of 69 evaluable. Healthy vehicles are only about 18 % of this sample.

## What the rule says next

INSUFFICIENT: one more healthy vehicle was needed. More logs, or using the 14 as they are, go to the user. At the new batch's rate (3 of 40), about 15–40 more eligible logs would give 1–3 more healthy vehicles.

## Per log (new vehicles)

| sigma | H1 | xy P99.9 / z P0.1 | H2 | healthy | airframe | log id |
|---|---|---|---|---|---|---|
| 0.026 | separated | 0.9 / 9.4 | CLIPPING | no | Generic Quadcopter | d928e68d-cc53-4d6d-9c90-9af11781f930 |
| 0.540 | separated | 2.7 / 6.9 | no clipping | yes | Generic Quadcopter | 9c9d277d-0d83-4434-b9ed-d19568da69b6 |
| 1.238 | separated | 4.0 / 6.4 | no clipping | yes | Holybro X500 V2 | 9a399490-3da7-4176-be61-2a4c3422cc8f |
| 1.561 | TOUCH | 6.3 / 4.3 | no clipping | no | Generic Quadcopter | 385f6d71-a5b0-4e61-b833-9e217cb3d0f1 |
| 1.649 | separated | 4.2 / 6.7 | no clipping | yes | Generic Quadcopter | 6693eb08-b435-4e55-9209-15621b4f8f4f |
| 2.027 | TOUCH | 7.1 / 0.0 | no clipping | no | Generic Quadcopter | 81ba4b2a-82e2-45f1-9c7a-65f0a1fe604b |
| 2.190 | not evaluable | - | no clipping | no | Holybro S500 | f2008d91-754a-4d92-a081-e32a8480dda9 |
| 2.235 | TOUCH | 8.1 / 1.8 | CLIPPING | no | Generic Quadcopter | 6bc1d99f-5422-45c5-b4f2-77c7e1475443 |
| 2.387 | not evaluable | - | no clipping | no | Generic Quadcopter | 11842fb0-b961-4513-9dac-a0f3f0846e3b |
| 2.715 | TOUCH | 20.5 / 0.1 | no clipping | no | Generic Quadcopter | 01ee3a76-bdbf-485e-b91e-e9d3a03ca215 |
| 2.854 | TOUCH | 7.4 / 0.0 | no clipping | no | Generic Quadcopter | 34967428-90d5-4b24-88a8-d91c2ef59838 |
| 2.869 | TOUCH | 7.7 / 3.9 | not evaluable | no | Generic Quadcopter | 028a211b-5e16-49ee-96b3-48d8255188f7 |
| 2.899 | TOUCH | 10.1 / 0.1 | CLIPPING | no | S500 Generic | 65e5de5f-e966-418d-91c8-d5f9d6b87fec |
| 2.952 | TOUCH | 6.8 / 0.0 | no clipping | no | Generic Quadcopter | b4c63440-0b98-4b9b-b95c-379f14e750ad |
| 2.988 | not evaluable | - | no clipping | no | Generic Quadcopter | 1e10bf3f-a9bc-4f8c-a6ea-4d7501c97626 |
| 3.015 | TOUCH | 10.6 / 3.3 | no clipping | no | Generic Quadcopter | c12a0d8d-d25d-4b41-a608-371956f4e44e |
| 3.105 | TOUCH | 11.3 / 0.1 | CLIPPING | no | Generic Quadcopter | 07c48ee7-dee9-437a-919f-ec393e25844e |
| 3.114 | TOUCH | 9.3 / 1.0 | no clipping | no | Generic Quadcopter | 4aec344b-f158-45b3-83f1-3a489a74d950 |
| 3.493 | TOUCH | 9.4 / 0.1 | no clipping | no | Generic Quadcopter | 57a4617f-0f07-4cd5-aa5e-226c16cd457f |
| 3.630 | TOUCH | 9.7 / 4.2 | CLIPPING | no | Holybro X500 V2 | a5c94d07-da6f-4d4d-b607-a632553e23f1 |
| 3.641 | TOUCH | 10.6 / 3.1 | no clipping | no | Generic Quadcopter | cbe00d26-6272-4d24-9c70-8753d71e5785 |
| 3.750 | TOUCH | 10.6 / 5.3 | no clipping | no | Generic Quadcopter | 225ad164-2b16-4a2a-9af2-e985e4ac1a6c |
| 3.886 | not evaluable | - | no clipping | no | Generic Quadcopter | 227cfa29-e668-4d86-b039-a192cce79a03 |
| 4.009 | TOUCH | 10.4 / 2.8 | no clipping | no | Generic Quadcopter | 468d52fd-298c-4176-8ca5-5d1e5a6f3769 |
| 4.105 | TOUCH | 6.5 / 3.7 | CLIPPING | no | Generic Quadcopter | 5210a2b1-1f22-48f9-9e8f-0662554e45fb |
| 4.211 | TOUCH | 12.9 / 0.0 | no clipping | no | Generic Quadcopter | a1ab6cda-e07f-473f-9bc6-32a1c6d7f829 |
| 4.372 | not evaluable | - | CLIPPING | no | Generic Quadcopter | 613c793d-d76f-47b3-9581-dee9f68c1183 |
| 4.524 | TOUCH | 8.6 / 0.0 | no clipping | no | Holybro X500 V2 | 28c3319b-b65a-4d29-a8d1-242254d14d4e |
| 4.562 | TOUCH | 16.5 / 1.6 | no clipping | no | Generic Quadcopter | 8849ec01-39ec-40fa-a559-243ebb7004f7 |
| 5.148 | TOUCH | 23.9 / 0.0 | CLIPPING | no | Generic Quadcopter | b2509f93-72e7-4198-844e-bb486cceef6c |
| 5.315 | TOUCH | 20.4 / 4.6 | no clipping | no | Generic Quadcopter | 0138b4e2-2f1f-4690-ba8f-a6728e447ddb |
| 5.566 | TOUCH | 16.3 / 0.1 | no clipping | no | Generic Quadcopter | 8613e1c7-9ddd-4c78-875e-cbd01e892711 |
| 5.784 | not evaluable | - | no clipping | no | Generic Quadcopter | 2bcb5415-13ee-4989-98d3-fac8bdf86089 |
| 6.109 | not evaluable | - | no clipping | no | Generic Quadcopter | 21cae9ab-c4c4-40e4-b9eb-18f730213ce0 |
| 6.153 | TOUCH | 10.9 / 5.7 | no clipping | no | Holybro X500 V2 | 11ac7e1c-a472-425e-ae10-1ccd291114c0 |
| 6.736 | TOUCH | 32.4 / 0.0 | CLIPPING | no | Generic Quadcopter | 5fc2a03f-19d1-481e-944c-991fa81d7a34 |
| 8.237 | TOUCH | 19.9 / 0.1 | no clipping | no | Generic Quadcopter | 941ae5a7-df67-4e27-851d-ec92ae842a43 |
| 11.798 | TOUCH | 30.9 / 0.9 | no clipping | no | Generic Quadcopter | 6ef1fa82-8632-4b17-963f-176ef04f9343 |
| 15.773 | not evaluable | - | no clipping | no | Generic Quadcopter | 997d23d6-c7fd-4127-9428-723126492802 |
| 22.761 | TOUCH | 73.1 / 0.0 | CLIPPING | no | Generic Quadcopter | 532a649c-ebea-4078-b155-42eef5896a7c |
