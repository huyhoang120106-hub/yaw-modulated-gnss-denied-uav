# Changed conditions (`S78_criteria.md` Section 17), 139 dev segments, scales frozen on S7

## `cimu`: IMU at the datasheet maxima (run 51064659004, commit da41b47)
695 / 695 flights, all jobs green, mechanics K0-K4 PASS. **Reading by the fixed rule: KEPT.** Dev numbers, a sensitivity table only.

`e2cm5` / other flyer, 90 % day bootstrap; nominal value on the same segments in brackets:

| | W 20 | W 50 |
|---|---|---|
| `iaer1005` | 1.204 [1.166, 1.245] (1.195) | 1.494 [1.401, 1.588] (1.481) |
| `vb5` | 1.195 [1.161, 1.230] (1.195) | 1.481 [1.397, 1.569] (1.481) |
| `e0p_def` | 1.284 [1.244, 1.326] (1.283) | 1.560 [1.461, 1.658] (1.561) |
| `e0cm5` (law off) | 1.118 [1.087, 1.149] (1.117) | 1.334 [1.260, 1.409] (1.335) |

`e2cm5`: mean S 87.9 m / 163.5 m, lost 1 / 0 of 139.

**This is a weak test.** The result is almost the nominal one, so the wiring was checked: the override is on 695 of 695 flights and the flights differ (entry position error, tilt, detection), but the distance until
the error leaves the corridor changes by a median 0.5 m (W 20) and 1.8 m (W 50). The changed values are accelerometer noise 150 -> 210 ug/sqrt(Hz), gyro noise 0.006 -> 0.010 deg/s/sqrt(Hz), gyro scale 2 -> 3 %.
Likely reason (hypothesis): the replayed vibration (horizontal sigma per sample of the order 0.6-1.3 m/s^2, `n3.vib.lim`) is far above the sensor noise in both cases.
The paper may say: "the ordering does not depend on the IMU noise level within the datasheet range". It may NOT say that E2 is robust to a worse sensor in general (another IMU, larger bias drift, more vibration: not tested).

## `cmas`: +20 % true mass (run 51076962910, commit 81295e3)
695 / 695 flights, all jobs green, mechanics K0-K4 PASS. **Reading by the fixed rule: KEPT.** Dev numbers, a sensitivity table only.

| | W 20 | W 50 |
|---|---|---|
| `iaer1005` | 1.189 [1.154, 1.226] (1.195) | 1.489 [1.394, 1.584] (1.481) |
| `vb5` | 1.198 [1.162, 1.236] (1.195) | 1.478 [1.392, 1.566] (1.481) |
| `e0p_def` | 1.291 [1.256, 1.326] (1.283) | 1.567 [1.473, 1.662] (1.561) |
| `e0cm5` (law off) | 1.108 [1.081, 1.134] (1.117) | 1.330 [1.258, 1.402] (1.335) |

`e2cm5`: mean S 88.4 m / 164.3 m, lost 1 / 0 of 139. VB lost 2 / 2, IAE 1 / 3.

Likely reason for the small effect (hypothesis): the drag is calibrated in flight, after the payload is on board, so every flyer that uses drag learns drag per true mass; PX4 without drag does not use the mass.
The paper may say: "a payload of 20 % that nobody was told about, present before the in-flight calibration, does not change the order". It may NOT say anything about a payload taken up after the calibration.

Both conditions share the limit of every 3D number so far: the rivals have an untuned constant wind law (`PRE_S8_REVIEW.md` item 1, run `fc`).
