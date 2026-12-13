# E0P spec: the PX4 EKF2-class baseline for the 3D port (ticket T-e0p0)

Written by Phòng Nghiên cứu (nv-tai-lieu) for `S5_tickets.md` T-e0p0 and `S5_design.md` item e0p; decision 2026-12-04 #6 and
Q3 of Section 11 (director, 2026-12-13: e0p fuses what PX4 EKF2 fuses in the named release, including the GNSS velocity and
the 3-axis magnetometer). **Spec only: no code.** Status: written, **not yet re-read by Kiểm định** (ticket "Xong khi").

## 0. Release, method, how to verify

- **Release read: PX4-Autopilot tag `v1.15.4`**, commit `99c40407ffd7ac184e2d7b4b293f36f10fe561ef` (author date 2025-02-06,
  `git describe --tags` = `v1.15.4`). The repo names no release (`git grep -n "PX4 v1\|v1\.1[0-9]"` finds only the log-version
  range "v1.9 … v1.15" in `analysis/staged/P1.md:77`; `EK_audit.md` read `main` at 70c74cb, 2026-11-30). v1.15.4 is the last patch of
  the 1.15 line. **Newer tags exist** (`git ls-remote --tags`: v1.16.0, v1.16.1, v1.16.2); they were **not read** (open question Q-1).
- **How read:** `git clone --branch v1.15.4 --filter=blob:none --sparse https://github.com/PX4/PX4-Autopilot.git`, then
  `git sparse-checkout set src/modules/ekf2`. Every line number below is a 1-based line of that checkout (`cat -n`). Paths are
  relative to `src/modules/ekf2/`.
- **Permalinks** have the form `https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/<path>#L<a>-L<b>` and are
  written out in full in each link below. Limit: `github.com/.../blob/...` could not be opened from this sandbox (proxy answers
  HTTP 403 to a HEAD request), so the web page itself was **not** checked; `raw.githubusercontent.com/.../v1.15.4/...` was
  fetched for `EKF/drag_fusion.cpp` and `module.yaml` and is byte-identical to the checkout (`diff` silent), which ties the line
  numbers to the tag.
- **Which default is the effective one.** `EKF/common.h` holds a `struct parameters` with its own initial values, but
  `EKF2.cpp` binds the `EKF2_*` PX4 parameters used in this spec (checked one by one, column "bound at" of Section 8.1) to fields of that struct in the constructor (`EKF2.cpp:66-215`), and the
  PX4 parameter's default in `module.yaml` is what the running filter gets. **Where the two differ, `module.yaml` is used here**
  (list in Section 8.2). Constants that are not PX4 parameters (`const` fields of `struct parameters`) come from `common.h`.
- Assumed build: the Kconfig features that e0p needs (`EKF2_GNSS`, `EKF2_BAROMETER`, `EKF2_MAGNETOMETER`, `EKF2_WIND`,
  `EKF2_DRAG_FUSION`, `EKF2_GRAVITY_FUSION`) have `default y` in [`Kconfig:79-82`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/Kconfig#L79-L82) (GNSS), [`Kconfig:48-51`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/Kconfig#L48-L51) (barometer),
  [`Kconfig:101-104`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/Kconfig#L101-L104) (magnetometer), [`Kconfig:140-143`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/Kconfig#L140-L143) (wind), [`Kconfig:64-67`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/Kconfig#L64-L67) (drag), [`Kconfig:94-97`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/Kconfig#L94-L97) (gravity).
  The Pixhawk 4 board file (`boards/px4/fmu-v5/`) and the ROMFS airframe files, which can override any `EKF2_*` default, are
  **NOT READ** (outside `src/modules/ekf2/`).
- Markers: **DERIVED** = my arithmetic or reading of two lines together (the inputs have their own links);
  **GIẢ THUYẾT** = an estimate of mine, with the calculation shown; **NOT READ** = not read, nothing claimed.

## 1. What PX4 EKF2 v1.15.4 is, in five lines

1. A **strapdown error-state EKF**: the IMU (delta angle, delta velocity) is the **input** of the prediction; position, velocity
   and attitude are integrated from it ([`EKF/ekf.cpp:279-330`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L279-L330)). The accelerometer is **not** a measurement, except in the
   multirotor drag fusion (Section 6) and the gravity fusion (Section 5, row G).
2. **23 error states** (24-element nominal vector, quaternion + 20), no gust state, no scale-factor / cross-axis states (Section 3).
3. Every aiding source is fused **one scalar at a time**, each with its own innovation gate (Section 5).
4. Wind is a **2-state horizontal random walk** observed only through the drag fusion, which is **off by default** (Section 6).
5. When horizontal aiding disappears the filter **keeps dead-reckoning**; it only flags the solution invalid after
   `EKF2_NOAID_TOUT` and substitutes a fake position only at rest (Section 7).

## 2. Frames and conventions (match ours)

NED world frame, body frame, quaternion `quat_nominal` rotates body to NED, scalar first
(`derivation.py:110-111` builds `Quaternion(xyz=(q[1],q[2],q[3]), w=q[0])`; `vel += R * accel` at `derivation.py:180`).
The attitude **error** is applied on the left, `q_true = dq(theta) * q_hat` ([`EKF/python/ekf_derivation/derivation.py:145-153`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/python/ekf_derivation/derivation.py#L145-L153)),
i.e. a NED-frame small rotation: the same as e3's `R = (I + [th]x) R_hat` (`e3_index.m:3-4`). Gravity is `+g` along NED z.
Heading/yaw: ZYX Euler yaw of the quaternion. **Magnetometer unit is gauss** (our `p3_mag` is in uT; 1 G = 100 uT).

## 3. States

Source of the layout: [`EKF/python/ekf_derivation/generated/state.h:43-53`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/python/ekf_derivation/generated/state.h#L43-L53); nominal-state storage
[`EKF/python/ekf_derivation/generated/state.h:1-40`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/python/ekf_derivation/generated/state.h#L1-L40). Sizes: `State::size = 23` (error/tangent), nominal vector 24.

| # | state | error idx | dof | unit | initial value | initial variance | hard limit on the state | source of initial value / variance / limit |
|---|---|---|---|---|---|---|---|---|
| 1 | `quat_nominal` | 0-2 | 3 | rad (error) | from accelerometer gravity direction, yaw 0 (until mag aligns) | tilt: `initial_tilt_err`² = 0.1² = 0.01 rad²; yaw: 0 (`resetQuatCov(0.f)`) | unit norm | [`EKF/ekf.cpp:261-277`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L261-L277) (alignment needs accel norm in [0.8, 1.2] g and gyro norm < 15 deg/s); [`EKF/covariance.cpp:56`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L56) and [`EKF/covariance.cpp:266-283`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L266-L283); `common.h:287` |
| 2 | `vel` | 3-5 | 3 | m/s | 0 (then reset to the first GNSS velocity) | x, y: max(`EKF2_GPS_V_NOISE`, 0.01)² = 0.09; z: (1.5)² x that = 0.2025 | +-1000 | [`EKF/ekf.cpp:60-65`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L60-L65); [`EKF/covariance.cpp:58-64`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L58-L64); [`EKF/ekf_helper.cpp:542-551`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L542-L551) |
| 3 | `pos` | 6-8 | 3 | m | 0 (then reset to the GNSS position) | x, y: max(`EKF2_GPS_P_NOISE`, 0.01)² = 0.25; z: `EKF2_BARO_NOISE`² = 3.5² = 12.25 | +-1e6 | [`EKF/covariance.cpp:66-89`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L66-L89); [`EKF/ekf_helper.cpp:553-554`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L553-L554) |
| 4 | `gyro_bias` | 9-11 | 3 | rad/s | 0 | `switch_on_gyro_bias`² = 0.1² = 0.01 | +-`EKF2_GYR_B_LIM` = 0.15 | `common.h:285`; [`EKF/ekf_helper.cpp:347-352`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L347-L352); [`EKF/ekf_helper.cpp:556-558`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L556-L558) |
| 5 | `accel_bias` | 12-14 | 3 | m/s^2 | 0 | `switch_on_accel_bias`² = 0.2² = 0.04 | +-`EKF2_ABL_LIM` = 0.4 | `common.h:286`; [`EKF/ekf_helper.cpp:362-367`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L362-L367); [`EKF/ekf_helper.cpp:560-562`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L560-L562) |
| 6 | `mag_I` | 15-17 | 3 | gauss | 0, set on mag start to the WMM field if the GNSS gave one, else `R_to_earth * mag` | `EKF2_MAG_NOISE`² = 0.0025 | +-1 | [`EKF/ekf.cpp:66-69`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L66-L69); [`EKF/mag_control.cpp:132-220`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_control.cpp#L132-L220); [`EKF/covariance.cpp:286-295`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L286-L295); [`EKF/ekf_helper.cpp:564-570`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L564-L570) |
| 7 | `mag_B` | 18-20 | 3 | gauss | 0, or `mag - R' * mag_I(WMM)` when the yaw is already aligned | `EKF2_MAG_NOISE`² = 0.0025 | +-0.5 (`getMagBiasLimit`) | same rows; `ekf.h:337` |
| 8 | `wind_vel` | 21-22 | 2 | m/s (N, E) | 0 when drag fusion starts | `initial_wind_uncertainty`² = 1 | +-100 | `common.h:279`; [`EKF/ekf_helper.cpp:757-771`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L757-L771); [`EKF/ekf_helper.cpp:572-576`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L572-L576) |

Not in the 23 states (scalar side filters, each its own 1-state KF, `BiasEstimator`):
- **barometer height bias** and **GNSS height bias**, 1 state each, active only while that sensor is **not** the height reference
  (`HeightBiasEstimator`: [`EKF/height_bias_estimator.hpp:44-70`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/height_bias_estimator.hpp#L44-L70)); the KF itself: [`EKF/bias_estimator.cpp:42-131`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/bias_estimator.cpp#L42-L131).
  Constants: gate 3 sigma (`bias_estimator.hpp:103`), maximum state variance `max(0.01², sigma_meas²)` (`bias_estimator.hpp:93`,
  set to the measurement noise at each fuse), process-noise boost x1000 when an offset is detected (`bias_estimator.hpp:135`),
  offset-detection window 10 s (`bias_estimator.hpp:134`). Process noise densities: barometer 0.13 m/s/sqrt(Hz)
  (`common.h:293`, **no `EKF2_*` parameter exists for it**: `grep -n "bias_nsd" module.yaml EKF2.cpp` is empty), GNSS height 0.13
  (`common.h:321`).
- The EKF-GSF yaw estimator ([`EKF/gps_control.cpp:49-56`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L49-L56)) is a separate bank of 3-state filters used to align / reset yaw from
  the GNSS velocity. **Omitted from e0p by this spec** unless the director decides otherwise (Q-9); the 3-axis magnetometer gives yaw.

Variance limits applied after every predict and update ([`EKF/covariance.cpp:212-264`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L212-L264)): quaternion [1e-9, 1]; vel, pos [1e-6, 1e6];
gyro bias and accel bias [1e-9, 1] with max/min ratio 1e6; `mag_I`, `mag_B` [1e-6, 1] (only while the mag flag is set); wind
[1e-6, 1e6] (only while the wind flag is set).

## 4. Prediction and process noise

**Rate.** The IMU samples are down-sampled into delta angle / delta velocity at the filter period `EKF2_PREDICT_US` = 10000 us
(100 Hz) ([`module.yaml:17`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L17); `ImuDownSampler`, [`EKF/imu_down_sampler.cpp:42-69`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/imu_down_sampler.cpp#L42-L69); the period is bound at `EKF2.cpp:66`).
Prediction and covariance prediction run once per down-sampled sample ([`EKF/ekf.cpp:203-208`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L203-L208)); `dt = 0.5 * (delta_vel_dt + delta_ang_dt)`
([`EKF/covariance.cpp:107`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L107)). **Our controller IMU is 200 Hz** (`p.imu.rate`, `params_default.m:93`): two samples per PX4 step
(DERIVED: 200 / 100).

**State prediction** ([`EKF/ekf.cpp:279-330`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L279-L330)): bias-corrected delta angle minus earth rate, `q <- q * dq`; `vel += R (dv - ba dt) + g dt`
(gravity on z); `pos += (v_old + v_new) dt / 2`. States 4-8 (biases, mag, wind) are constant.

**Covariance prediction** ([`EKF/covariance.cpp:104-210`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L104-L210)) = `P <- A P A' + G diag(sigma_a^2 x3, sigma_g^2 x3) G'`, with the generated
`sym::PredictCovariance` ([`EKF/python/ekf_derivation/derivation.py:114-216`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/python/ekf_derivation/derivation.py#L114-L216)), then diagonal additions:

| noise | form (code) | parameter -> default (effective) | in units / at dt = 0.01 s (DERIVED) | where |
|---|---|---|---|---|
| gyro white noise (enters attitude via `G`) | `gyro_var = constrain(EKF2_GYR_NOISE, 0, 1)^2`, per step | `EKF2_GYR_NOISE` 0.015 rad/s | per-step std in rad/s, **not** a density; `derivation.py:160-168` subtracts it from the rate before `* dt` | [`EKF/covariance.cpp:109-111`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L109-L111); [`module.yaml:219`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L219) |
| accel white noise (enters velocity via `G`) | `accel_var_i = constrain(EKF2_ACC_NOISE, 0, 1)^2` on each axis; **(4.9 m/s^2)^2** instead on an axis whose `delta_vel_clipping` is set or when `bad_acc_vertical` | `EKF2_ACC_NOISE` 0.35 m/s^2; `BADACC_BIAS_PNOISE` = 4.9 | per-step std in m/s^2; velocity variance added per step is of order (0.35 * 0.01)^2 = 1.2e-5 (m/s)^2 | [`EKF/covariance.cpp:113-125`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L113-L125); `common.h:78`; [`module.yaml:228`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L228) |
| gyro bias random walk | `P_ii += (dt * constrain(EKF2_GYR_B_NOISE, 0, 1))^2` unless that axis is inhibited | `EKF2_GYR_B_NOISE` 0.001 rad/s^2 | 1e-10 (rad/s)^2 per step = 1e-8 per second; note **dt^2**, not dt: the equivalent continuous density depends on the 100 Hz step | [`EKF/covariance.cpp:136-148`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L136-L148); [`module.yaml:237`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L237) |
| accel bias random walk | `P_ii += (dt * constrain(EKF2_ACC_B_NOISE, 0, 1))^2` unless inhibited | `EKF2_ACC_B_NOISE` 0.003 m/s^3 (`common.h:276` says 0.01; `module.yaml` wins) | 9e-10 (m/s^2)^2 per step | [`EKF/covariance.cpp:150-162`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L150-L162); [`module.yaml:246`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L246) |
| earth field `mag_I` | `P_ii += (dt * constrain(EKF2_MAG_E_NOISE, 0, 1))^2`, only while `flags.mag` | `EKF2_MAG_E_NOISE` 0.001 gauss/s | 1e-10 G^2 per step | [`EKF/covariance.cpp:165-174`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L165-L174); [`module.yaml:264`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L264) |
| body field `mag_B` | `P_ii += (dt * constrain(EKF2_MAG_B_NOISE, 0, 1))^2`, only while `flags.mag` | `EKF2_MAG_B_NOISE` 0.0001 gauss/s | 1e-12 G^2 per step | [`EKF/covariance.cpp:176-184`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L176-L184); [`module.yaml:255`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L255) |
| wind random walk | `nsd = constrain(EKF2_WIND_NSD, 0, 1) * (1 + 0.5 * abs(height_rate_lpf))`; `P_ii += nsd^2 * dt`, only while `flags.wind` | `EKF2_WIND_NSD` 0.05 m/s^2/sqrt(Hz) (`common.h:280` says 0.01); scaler 0.5 (`common.h:281`, const) | 2.5e-5 (m/s)^2 per step = 0.0025 (m/s)^2 per second at zero climb rate; `height_rate_lpf` is `vel_z` low-passed with a 10 s time constant | [`EKF/covariance.cpp:188-199`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L188-L199); [`EKF/ekf.cpp:328-330`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L328-L330); [`module.yaml:275`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L275) |

Accelerometer bias learning is switched off (the axis is inhibited) when the filtered angular rate exceeds `EKF2_ABL_GYRLIM` = 3 rad/s
or the filtered acceleration magnitude exceeds `EKF2_ABL_ACCLIM` = 25 m/s^2 (peak-hold filters with `EKF2_ABL_TAU` = 0.5 s), on a
clipped axis, when `EKF2_IMU_CTRL` bit 1 is off, or when `bad_acc_vertical`; with fake position active, only axes within 15 deg of
vertical are observable ([`EKF/ekf_helper.cpp:774-825`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L774-L825)). Gyro bias is never inhibited unless `EKF2_IMU_CTRL` bit 0 is off.
Vertical accelerometer-health logic (clipping counter, "falling inertial nav" test with 1 and 3 sigma limits, 10 s probation):
[`EKF/height_control.cpp:123-353`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/height_control.cpp#L123-L353); `common.h:77,486-488`. Our sim has no clipping flag (Section 9).

## 5. Fused measurements

**Common rules.**
- *Gate.* For a scalar measurement `test_ratio = innov^2 / (gate^2 * S)`, `S = H P H' + R`; rejected when `> 1`
  ([`EKF/ekf.h:1182-1195`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.h#L1182-L1195)). For a vector source (`setEstimatorAidStatusTestRatio`, [`EKF/ekf.h:1198-1221`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.h#L1198-L1221)) **any one axis failing
  rejects the whole vector**. A rejected sample is simply skipped (no inflation of R, no partial use) except where noted.
- *Update.* Sequential scalar Kalman update, Joseph / Bierman form `P = (I-KH)P(I-KH)' + K R K'`, gains of inhibited states zeroed
  ([`EKF/ekf.h:458-500`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.h#L458-L500); direct-state version [`EKF/ekf_helper.cpp:827-885`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L827-L885)), then variance limits (Section 3), then state limits
  ([`EKF/ekf_helper.cpp:542-578`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L542-L578)).
- *Order inside one filter step* ([`EKF/control.cpp:103-161`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/control.cpp#L103-L161)): magnetometer; GNSS velocity then GNSS position; (airspeed, sideslip: not used);
  drag; height (barometer, GNSS height); gravity; (aux velocity, EV: not used); zero-innovation heading; zero-velocity and zero-gyro
  updates at rest; fake position and fake height; dead-reckoning status.
- *Time.* PX4 fuses at a **delayed horizon** (buffers of `EKF2_DELAY_MAX` = 200 ms, `EKF2_GPS_DELAY` = 110 ms, baro and mag delay 0 ms) so a
  late sample is applied at its own time ([`EKF/estimator_interface.cpp:517-547`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/estimator_interface.cpp#L517-L547); [`module.yaml:68`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L68); effective buffer lengths:
  IMU `max(2, ceil(200/10))` = 20, observations `min(round(1.5*200/10), 20)` = 20, DERIVED). Our sensors have no latency
  (Section 9): see Q-5.

| id | measurement | model `h(x)` and measurement | noise R | gate | rate / condition | where |
|---|---|---|---|---|---|---|
| V | **GNSS velocity** (3 NED components) | `h = vel` (direct state); the observation is the receiver velocity minus the lever-arm term `omega x (r_gps - r_imu)` rotated to NED; innovation `= vel_state - obs` | per axis `max(sacc, EKF2_GPS_V_NOISE)^2` for x, y, and **(1.5 x that)^2 for z**; floor 0.01² on every R. `sacc` = receiver speed accuracy (`s_variance_m_s` of `sensor_gps`, used as a std) | `EKF2_GPS_V_GATE` = 5 sigma; any axis failing rejects all three | each new GNSS sample; our 5 Hz. On if `EKF2_GPS_CTRL` bit 2 (default 7 = bits 0, 1, 2 set) and tilt+yaw aligned and NED origin set | [`EKF/gps_control.cpp:177-193`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L177-L193); [`EKF/velocity_fusion.cpp:55-80`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/velocity_fusion.cpp#L55-L80); [`EKF/velocity_fusion.cpp:99-116`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/velocity_fusion.cpp#L99-L116); [`EKF/gps_control.cpp:107-124`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L107-L124); `EKF2.cpp:2409-2417`; [`module.yaml:284`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L284) |
| P | **GNSS horizontal position** (N, E) | `h = pos_xy`; observation = receiver lat/lon projected on the local origin minus lever arm | `max(hacc, EKF2_GPS_P_NOISE)^2`, capped at `EKF2_NOAID_NOISE`² = 10² m² **if GNSS is the only horizontal aiding source** | `EKF2_GPS_P_GATE` = 5 sigma, both axes | same samples; `EKF2_GPS_CTRL` bit 0 | [`EKF/gps_control.cpp:195-220`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L195-L220); [`EKF/position_fusion.cpp:79-94`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/position_fusion.cpp#L79-L94); [`module.yaml:293`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L293) |
| Hg | **GNSS height** | `h = pos_z` (bias estimator on the side, Section 3) | `max(vacc, 1.5 * EKF2_GPS_P_NOISE)^2`, capped at `EKF2_NOAID_NOISE` when `!isOnlyActiveSourceOfVerticalPositionAiding(gps_hgt)`, **as the code is written** (the comment beside it says the opposite; read at `gnss_height_control.cpp:55-61`) | `EKF2_GPS_P_GATE` = 5 sigma | `EKF2_GPS_CTRL` bit 1; **`EKF2_HGT_REF` default 1 = GNSS is the height reference** (`module.yaml:508`; the barometer then runs through its bias estimator) | [`EKF/gnss_height_control.cpp:41-163`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gnss_height_control.cpp#L41-L163); [`module.yaml:508`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L508) |
| B | **Barometer height** | `h = -pos_z`; observation `-(baro - bias_est)`; baro compensation for dynamic pressure is applied only if the `EKF2_PCOEF_*` coefficients are nonzero (they default to 0, so it is inert) | `EKF2_BARO_NOISE`² + bias-estimator variance = 3.5² + var | `EKF2_BARO_GATE` = 5 sigma | `EKF2_BARO_CTRL` = 1; requires more than `obs_buffer_length` samples first; ground-effect dead-zone `EKF2_GND_EFF_DZ` = 4 m only with the ground-effect flag | [`EKF/baro_height_control.cpp:41-198`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/baro_height_control.cpp#L41-L198); [`module.yaml:311`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L311); `EKF2.cpp:2164-2166` |
| M | **Magnetometer, 3-axis** (the "3D" mode) | `h = R' * mag_I + mag_B` (body frame); innovation `= h - mag`; sequential x, y, z with the Jacobian re-evaluated per axis; yaw, tilt, `mag_I`, `mag_B` all updated. In `AUTO` type this mode is active **in flight** once the field was aligned in flight and heading is consistent (or GNSS is not used); on the ground, and as the fallback, the same `fuseMag` runs with the tilt gain zeroed ("heading" mode) | `max(EKF2_MAG_NOISE, 0.01)^2` = 0.05² = 0.0025 G² per axis (identical for all three) | `EKF2_MAG_GATE` = 3 sigma; any axis failing aborts the whole fusion (`innovation_rejected`); a badly conditioned `S < R` resets the quaternion covariance (`resetQuatCov(EKF2_HEAD_NOISE)`) and `mag_I`/`mag_B` covariances and aborts | each new mag sample (rate set by the sensor topic, **NOT READ**); starts after more than 5 samples, field-strength check (`EKF2_MAG_CHECK` = 1: strength within `EKF2_MAG_CHK_STR` = 0.2 G of the WMM value, or of 0.45 G +- 0.40 G if no WMM yet) | [`EKF/mag_fusion.cpp:54-227`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_fusion.cpp#L54-L227); [`EKF/mag_3d_control.cpp:41-198`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_3d_control.cpp#L41-L198); [`EKF/mag_control.cpp:42-113`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_control.cpp#L42-L113); [`EKF/mag_control.cpp:278-330`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_control.cpp#L278-L330); [`module.yaml:329`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L329) |
| D | **Magnetic declination** (pseudo-measurement) | `h = atan2(mag_I_E, mag_I_N)`, measurement = WMM declination (needs `EKF2_DECL_TYPE` bit 0 and a GNSS-derived WMM, or bit 1 with a nonzero `EKF2_MAG_DECL`; that parameter is defined in `params_volatile.yaml`, default 0 deg, [`params_volatile.yaml:10`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/params_volatile.yaml#L10), bound at `EKF2.cpp:133`); then `limitDeclination` clamps `mag_I` | `0.02²` once after a mag covariance reset; `0.5²` every mag sample **while not using GNSS aiding** (`flags.mag_dec`) | none (always fused) | with the mag; `EKF2_DECL_TYPE` default 3 | [`EKF/mag_fusion.cpp:229-281`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_fusion.cpp#L229-L281); [`EKF/mag_3d_control.cpp:94-95`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_3d_control.cpp#L94-L95); [`EKF/mag_3d_control.cpp:108-128`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_3d_control.cpp#L108-L128); [`module.yaml:394`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L394) |
| Dr | **Drag specific force** (body x, y) | Section 6 | `max(EKF2_DRAG_NOISE, 0.5)` (a **variance**) = 2.5 (m/s^2)^2 | **fixed 5 sigma** (not a parameter) | one averaged sample per `max(ceil(imu_buf/obs_buf), 5)` = 5 **raw IMU samples** (`setDragData` is called from `setIMUData` at the input IMU rate, `estimator_interface.cpp:106-108`): 40 Hz for a 200 Hz IMU feed (DERIVED; PX4's own `vehicle_imu` rate is NOT READ); **only if `EKF2_DRAG_CTRL` > 0** (default 0) | [`EKF/drag_fusion.cpp:46-173`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/drag_fusion.cpp#L46-L173); [`EKF/estimator_interface.cpp:453-515`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/estimator_interface.cpp#L453-L515); [`module.yaml:1048`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1048) |
| G | **Gravity direction** (3 components of the unit accelerometer vector) | `h = R' * [0, 0, -1]`; observation = accel minus bias, normalised; sequential | `max(EKF2_GRAV_NOISE, 0.01)^2` = 1 (unitless, the yaml unit says "g0") | **0.25 sigma** (`innovation_gate = 0.25f`) | every filter step, **only while no horizontal aiding source is active** (`!isHorizontalAidingActive()`) **and** the peak-hold accel magnitude is within 0.9 to 1.1 g (or at rest) and no clipping; `EKF2_IMU_CTRL` bit 2 (default 7 includes it) | [`EKF/gravity_fusion.cpp:49-122`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gravity_fusion.cpp#L49-L122); [`module.yaml:687`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L687) |
| H0 | **Zero-innovation heading** | fake yaw measurement with zero innovation, only when **no** yaw source is active (`mag_hdg`, `mag_3D`, ev, gps yaw all off) and the yaw variance is too large | 0.25 rad² (aligned) | none | at most every 0.2 s | [`EKF/zero_innovation_heading_update.cpp:41-68`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/zero_innovation_heading_update.cpp#L41-L68) |
| F | **Fake position** (hold last position, 2D) | `h = pos_xy`, obs = last known position; velocity also reset to 0 on start | `max(EKF2_NOAID_NOISE, 1)^2` = 100 m^2 in air; 0.01² at rest on ground; 0.5² on ground moving | 3 sigma | at most every 0.2 s, **starts only if** no horizontal aiding, and (tilt variance > (3 deg)^2 **or** at rest) **and** (gravity fusion off **or** at rest), and the dead-reckoning time is exceeded. **In flight with the defaults this does not start** (DERIVED from the conditions) | [`EKF/fake_pos_control.cpp:41-116`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/fake_pos_control.cpp#L41-L116) |
| Z | **Zero velocity / zero gyro** | on the ground at rest only | 0.2² (aligned) | none | every 0.2 s at rest | [`EKF/aid_sources/ZeroVelocityUpdate.cpp:48-79`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/aid_sources/ZeroVelocityUpdate.cpp#L48-L79); zero-gyro `aid_sources/ZeroGyroUpdate.cpp` **NOT READ** (on-ground feature) |

Not used by e0p (no sensor in our sim): airspeed, synthetic sideslip, range finder, optical flow, external vision, aux velocity,
GNSS dual-antenna yaw, terrain estimator (`EKF/airspeed_fusion.cpp`, `sideslip_fusion.cpp`, `range_height_control.cpp`,
`optical_flow_control.cpp`, `ev_*_control.cpp`, `auxvel_fusion.cpp`, `gps_yaw_fusion.cpp`, `terrain_estimator.cpp`: listed, **NOT READ**).

**GNSS quality gate before the first fusion** (`runGnssChecks`, [`EKF/gps_checks.cpp:140-255`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_checks.cpp#L140-L255)): `EKF2_GPS_CHECK` default 245 = bits
0, 2, 4, 5, 6, 7 (satellite count >= `EKF2_REQ_NSATS` 6; horizontal accuracy `hacc` <= `EKF2_REQ_EPH` 3 m; speed accuracy `sacc` <=
`EKF2_REQ_SACC` 0.5 m/s; horizontal drift, vertical drift and horizontal speed on the ground at rest only, thresholds 0.1, 0.2, 0.1 m/s);
the fix type must be >= 3 regardless of the mask; fusion starts only after the checks have passed continuously for `EKF2_REQ_GPS_H` = 10 s (latched), and a sample is used only when the
last failure is older than half of that, 5 s ([`EKF/gps_control.cpp:60-83`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L60-L83)). In flight the drift checks are declared passed
([`EKF/gps_checks.cpp:206-213`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_checks.cpp#L206-L213)). The quality checks run on **every** GNSS sample while fusing too: a sample that fails is
skipped, and if no sample passes for `reset_timeout_max` = 7 s the GNSS fusion is stopped
([`EKF/gps_control.cpp:74-83`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L74-L83)).

## 6. Wind and drag handling

- **Wind states exist only when drag fusion starts** (or airspeed, not used): `controlDragFusion` sets `flags.wind` and calls
  `resetWindToZero()` the first time `EKF2_DRAG_CTRL > 0`, in air, and not in fake-position mode ([`EKF/drag_fusion.cpp:46-62`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/drag_fusion.cpp#L46-L62)).
  Before that the two wind states are inert and have no process noise (`flags.wind` gates all three: covariance, limits,
  state update, [`EKF/covariance.cpp:188-199`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/covariance.cpp#L188-L199), [`EKF/ekf_helper.cpp:572-576`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L572-L576)).
- **Wind model: N and E mean wind, random walk, no gust, no vertical wind** (`wind_vel` is a 2-vector; the relative wind uses
  `[vel_x - w_N, vel_y - w_E, vel_z]` with **zero vertical wind**, [`EKF/drag_fusion.cpp:82-86`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/drag_fusion.cpp#L82-L86)). Process noise Section 4 (`EKF2_WIND_NSD`).
  Prior at drag start: 0 +- 1 m/s.
- **Drag model** (symbolic form [`EKF/python/ekf_derivation/derivation.py:533-550`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/python/ekf_derivation/derivation.py#L533-L550); numeric [`EKF/drag_fusion.cpp:64-173`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/drag_fusion.cpp#L64-L173)):
  `v_rel_b = R' [vN - wN, vE - wE, vD]`, `|v| = norm(v_rel_b)` (3D norm, **including** body z),
  `a_pred_axis = -0.5 * rho * (1/BCOEF) * v_rel_b[axis] * |v| - MCOEF' * v_rel_b[axis]`, axis = body x, y; `rho = max(air density, 0.1)`
  (default standard sea-level 1.225 kg/m^3 until the baro air-data sets it, `estimator_interface.h:377`; `EKF2.cpp:2164`);
  `MCOEF' = max(MCOEF * sqrt(rho / rho_0), 0)` (momentum drag corrected for altitude, `drag_fusion.cpp:71`). If both
  BCOEF_X and BCOEF_Y exceed 1 kg/m^2, the two are blended **elliptically**:
  `1/BCOEF_eff = norm((1/BCOEF_x, 1/BCOEF_y) .* v_xy) / norm(v_xy)`, **the same for both axes** (`drag_fusion.cpp:100-106`); an axis with
  BCOEF <= 1 has no bluff-body term; the whole fusion returns if BCOEF_X, BCOEF_Y and MCOEF are all off (`drag_fusion.cpp:73-80`).
- **Measurement** = body-frame x, y specific force from the IMU, **averaged over 5 raw IMU samples**, minus the accel-bias state
  (`drag_fusion.cpp:118`); samples with any clipping axis are discarded ([`EKF/estimator_interface.cpp:472-481`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/estimator_interface.cpp#L472-L481)). **The drag Jacobian has
  no accel-bias column** (`predict_drag` contains no bias; `derivation.py:533-550`), so this fusion does not teach the filter the
  accelerometer bias (DERIVED; contrast `e3x_meas.m:24` `H(1:2, ix.ba(1:2)) = eye(2)`).
- **Innovation = pred - meas; variance** from the generated Jacobian (`ComputeDragXInnovVarAndH`, `ComputeDragYInnovVarAndH`,
  [`EKF/python/ekf_derivation/derivation.py:553-585`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/python/ekf_derivation/derivation.py#L553-L585); the Jacobian covers `quat_nominal`, `vel`, `wind_vel`); if `S < R` the
  step returns; gate 5 sigma fixed; fused only `in_air && wind && !fake_pos`. x and y are fused sequentially; both Jacobians are
  evaluated at the state **before** the x update (`state_vector_prev`, `drag_fusion.cpp:88`).
- **Defaults (as shipped): drag fusion is OFF** (`EKF2_DRAG_CTRL` = 0, [`module.yaml:1041`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1041)); `EKF2_BCOEF_X` = `EKF2_BCOEF_Y` = 100 kg/m^2
  ([`module.yaml:1063`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1063), [`module.yaml:1078`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1078)), `EKF2_MCOEF` = 0.15 1/s ([`module.yaml:1100`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1100); `common.h:482` says 0.1, module.yaml wins),
  `EKF2_DRAG_NOISE` = 2.5 (m/s^2)^2 ([`module.yaml:1048`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1048)). The yaml text: "Only use on vehicles that have their thrust aligned with the Z
  axis and no thrust in the XY plane" ([`module.yaml:1034-1041`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1034-L1041)).
- **PX4's own tuning of BCOEF / MCOEF / DRAG_NOISE** is a log-fitting script that assumes no wind
  (`EKF/python/tuning_tools/mc_wind_estimator/readme.md`: "the current state of this script assumes no wind"; example output
  `EKF2_BCOEF_X 0.0`, `EKF2_BCOEF_Y 62.1`, `EKF2_MCOEF 0.16`, `EKF2_DRAG_NOISE 0.31` marked EXPERIMENTAL). Script body
  `mc_wind_estimator_tuning.py`: **NOT READ**.
- **Equivalent drag law for our platform (GIẢ THUYẾT, for T-e0p1 / T-C, not a PX4 value).** PX4's quadratic term is an acceleration
  `0.5 rho / BCOEF * |v| v`; ours is a force `D2 |v| v / m` (`e3x_drag.m:12`, `D2` in N s^2/m^2, `m` = 7.910 kg, `params_default.m:26`;
  D2 = diag(0.36, 0.28) `sk8_px4_params.m:26`, 0.36 and 0.28 from the comment there). Matching them gives
  `BCOEF = 0.5 rho m / D2` = 0.5 x 1.225 x 7.910 / 0.36 = **13.46 kg/m^2** (x) and / 0.28 = **17.30 kg/m^2** (y); the linear term
  gives `MCOEF = D1 / m`. The shipped default 100 kg/m^2 corresponds to `D2 = 0.5 rho m / 100` = 0.0484 N s^2/m^2, that is 7.4x (x)
  and 5.8x (y) **less** drag than SK8's quadratic fit, and `MCOEF` = 0.15 to `D1` = 1.19 N s/m. A e0p run on the shipped values would
  therefore be a weak competitor; `EK_audit.md` (`ekf2_def` / `ekf2_tun`) already separates the two cases. The elliptic blend
  and the single `MCOEF` for both axes mean the PX4 law cannot reproduce a general diag(D2x, D2y) or diag(D1x, D1y) exactly.

## 7. Behaviour when the GNSS stops (our t_loss)

Times are measured from `t_L` = the last GNSS sample fused. Constants: `no_aid_timeout_max` 1 s, `reset_timeout_max` 7 s,
`hgt_fusion_timeout_max` 5 s (all `const`, `common.h:470-472`); `valid_timeout_max` = `EKF2_NOAID_TOUT` = 5 s (`common.h:474`;
[`module.yaml:589`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L589)). The timeline is DERIVED from the lines cited.

| t - t_L | what happens | where |
|---|---|---|
| 0 | No new sample: `_gps_data_ready` false, GNSS velocity / position / height fusion simply stop. State and covariance keep predicting with the IMU. | [`EKF/gps_control.cpp:91-97`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L91-L97) |
| about 1 s (2 x `GNSS_MAX_INTERVAL` = 2 x 0.5 s after the last sample) | **GNSS height fusion stops** ("no data"): the height reference falls back from GNSS to the barometer (`EKF2_HGT_REF` = 1 -> fallback list GNSS, BARO), whose bias estimator then becomes inactive and **keeps its last bias**. | [`EKF/gnss_height_control.cpp:157-162`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gnss_height_control.cpp#L157-L162); [`EKF/gnss_height_control.cpp:165-178`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gnss_height_control.cpp#L165-L178); [`EKF/height_control.cpp:62-121`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/height_control.cpp#L62-L121); `common.h:71` |
| about 1 s (`no_aid_timeout_max`) | `velPosAiding` false (last fuse older than 1 s): `inertial_dead_reckoning = true` (no airspeed aiding in our case). | [`EKF/ekf_helper.cpp:586-615`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L586-L615) |
| about 5 s | `_horizontal_deadreckon_time_exceeded = true`: **the horizontal solution is declared invalid** (`local_position_is_valid()` false, `global_position_is_valid()` false). **The filter does not stop**: prediction, drag, mag, baro keep running. | [`EKF/ekf_helper.cpp:616-626`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf_helper.cpp#L616-L626); [`EKF/ekf.h:283-292`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.h#L283-L292) |
| 7 s | `stopGpsFusion()`: GPS flag false, EKF-GSF yaw estimator reset. Log: "GPS data stopped". | [`EKF/gps_control.cpp:91-97`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L91-L97); [`EKF/gps_control.cpp:440-458`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gps_control.cpp#L440-L458) |
| after the GNSS flag clears | `isHorizontalAidingActive()` false (GPS flag cleared at 7 s), so **gravity fusion turns on** whenever the accel magnitude (peak-hold) is within 0.9-1.1 g (gate 0.25 sigma, noise 1): it tightens roll / pitch against the integration drift. `mag_dec` turns on (declination fused every mag sample, sigma 0.5 rad); `mag_3D` no longer needs yaw-observability consistency (`!flags.gps`). | [`EKF/gravity_fusion.cpp:59-62`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/gravity_fusion.cpp#L59-L62); [`EKF/mag_3d_control.cpp:62-70`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_3d_control.cpp#L62-L70); [`EKF/mag_3d_control.cpp:94-95`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_3d_control.cpp#L94-L95) |
| fake position | **Not started in flight** with default `EKF2_IMU_CTRL` = 7: it requires "gravity fusion off or at rest" and "tilt variance > (3 deg)^2 or at rest". It would start (hold last position, velocity reset to 0, noise 10 m) only if the tilt variance grew above (3 deg)^2 with the gravity bit cleared, or on the ground. | [`EKF/fake_pos_control.cpp:47-76`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/fake_pos_control.cpp#L47-L76) |
| yaw | `EKF2_MAG_TYPE` AUTO falls to "heading" mode (mag fusion with the tilt gain zeroed) only if `mag_3D` conditions fail; both use the same `fuseMag`. | [`EKF/mag_3d_control.cpp:62-80`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/mag_3d_control.cpp#L62-L80) |

**Consequence for the baseline:** after the loss PX4 EKF2 has no horizontal velocity or position measurement at all, **except** the
drag specific force (if enabled), so its velocity is observable only through wind-aided dead reckoning. The estimate keeps being
published; `EKF2_NOAID_TOUT` only changes a validity flag (what the mission code does with that flag is outside EKF2: **NOT READ**,
Q-6). The other timeouts (GNSS height 1 s, GNSS quality / data 7 s) are as in the timeline; the 5 s `hgt_fusion_timeout_max` applies to a height source that still has data but fails its gate.

## 8. Parameters and defaults

### 8.1 PX4 parameters (effective defaults, from `module.yaml` of v1.15.4)

Columns: default as shipped; unit and range from the yaml; link to the `default:` line; line where `EKF2.cpp` binds it to the filter.
Generated by script from the checkout (parse of `module.yaml`), not retyped.

| parameter | default | unit | range | module.yaml | bound at |
|---|---|---|---|---|---|
| `EKF2_PREDICT_US` | 10000 | us | 1000 … 20000 | [`module.yaml:17`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L17) | [`EKF2.cpp:66`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L66) |
| `EKF2_DELAY_MAX` | 200 | ms | 0 … 1000 | [`module.yaml:38`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L38) | [`EKF2.cpp:67`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L67) |
| `EKF2_IMU_CTRL` | 7 |  | 0 … 7 | [`module.yaml:29`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L29) | [`EKF2.cpp:68`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L68) |
| `EKF2_GYR_NOISE` | 0.015 | rad/s | 0.0001 … 0.1 | [`module.yaml:219`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L219) | [`EKF2.cpp:72`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L72) |
| `EKF2_ACC_NOISE` | 0.35 | m/s^2 | 0.01 … 1.0 | [`module.yaml:228`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L228) | [`EKF2.cpp:73`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L73) |
| `EKF2_GYR_B_NOISE` | 0.001 | rad/s^2 | 0.0 … 0.01 | [`module.yaml:237`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L237) | [`EKF2.cpp:74`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L74) |
| `EKF2_ACC_B_NOISE` | 0.003 | m/s^3 | 0.0 … 0.01 | [`module.yaml:246`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L246) | [`EKF2.cpp:75`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L75) |
| `EKF2_ABL_LIM` | 0.4 | m/s^2 | 0.0 … 0.8 | [`module.yaml:1179`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1179) | [`EKF2.cpp:211`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L211) |
| `EKF2_ABL_ACCLIM` | 25.0 | m/s^2 | 20.0 … 200.0 | [`module.yaml:1192`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1192) | [`EKF2.cpp:212`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L212) |
| `EKF2_ABL_GYRLIM` | 3.0 | rad/s | 2.0 … 20.0 | [`module.yaml:1205`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1205) | [`EKF2.cpp:213`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L213) |
| `EKF2_ABL_TAU` | 0.5 | s | 0.1 … 1.0 | [`module.yaml:1218`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1218) | [`EKF2.cpp:214`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L214) |
| `EKF2_GYR_B_LIM` | 0.15 | rad/s | 0.0 … 0.4 | [`module.yaml:1229`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1229) | [`EKF2.cpp:215`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L215) |
| `EKF2_GRAV_NOISE` | 1.0 | g0 | 0.1 … 10.0 | [`module.yaml:687`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L687) | [`EKF2.cpp:203`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L203) |
| `EKF2_WIND_NSD` | 0.05 | m/s^2/sqrt(Hz) | 0.0 … 1.0 | [`module.yaml:275`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L275) | [`EKF2.cpp:77`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L77) |
| `EKF2_NOAID_TOUT` | 5000000 | us | 500000 … 10000000 | [`module.yaml:589`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L589) | [`EKF2.cpp:145`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L145) |
| `EKF2_NOAID_NOISE` | 10.0 | m | 0.5 … 50.0 | [`module.yaml:302`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L302) | [`EKF2.cpp:79`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L79) |
| `EKF2_GPS_CTRL` | 7 |  | 0 … 15 | [`module.yaml:544`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L544) | [`EKF2.cpp:81`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L81) |
| `EKF2_GPS_DELAY` | 110 | ms | 0 … 300 | [`module.yaml:68`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L68) | [`EKF2.cpp:82`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L82) |
| `EKF2_GPS_V_NOISE` | 0.3 | m/s | 0.01 … 5.0 | [`module.yaml:284`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L284) | [`EKF2.cpp:86`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L86) |
| `EKF2_GPS_P_NOISE` | 0.5 | m | 0.01 … 10.0 | [`module.yaml:293`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L293) | [`EKF2.cpp:87`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L87) |
| `EKF2_GPS_V_GATE` | 5.0 | SD | 1.0 …  | [`module.yaml:480`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L480) | [`EKF2.cpp:89`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L89) |
| `EKF2_GPS_P_GATE` | 5.0 | SD | 1.0 …  | [`module.yaml:470`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L470) | [`EKF2.cpp:88`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L88) |
| `EKF2_GPS_CHECK` | 245 |  | 0 … 511 | [`module.yaml:152`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L152) | [`EKF2.cpp:90`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L90) |
| `EKF2_REQ_EPH` | 3.0 | m | 2 … 100 | [`module.yaml:159`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L159) | [`EKF2.cpp:91`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L91) |
| `EKF2_REQ_EPV` | 5.0 | m | 2 … 100 | [`module.yaml:168`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L168) | [`EKF2.cpp:92`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L92) |
| `EKF2_REQ_SACC` | 0.5 | m/s | 0.5 … 5.0 | [`module.yaml:177`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L177) | [`EKF2.cpp:93`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L93) |
| `EKF2_REQ_NSATS` | 6 |  | 4 … 12 | [`module.yaml:186`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L186) | [`EKF2.cpp:94`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L94) |
| `EKF2_REQ_PDOP` | 2.5 |  | 1.5 … 5.0 | [`module.yaml:193`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L193) | [`EKF2.cpp:95`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L95) |
| `EKF2_REQ_HDRIFT` | 0.1 | m/s | 0.1 … 1.0 | [`module.yaml:201`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L201) | [`EKF2.cpp:96`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L96) |
| `EKF2_REQ_VDRIFT` | 0.2 | m/s | 0.1 … 1.5 | [`module.yaml:210`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L210) | [`EKF2.cpp:97`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L97) |
| `EKF2_REQ_GPS_H` | 10.0 | s | 0.1 …  | [`module.yaml:1241`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1241) | [`EKF2.cpp:421`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L421) (used at that line) |
| `EKF2_HGT_REF` | 1 |  |  | [`module.yaml:508`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L508) | [`EKF2.cpp:144`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L144) |
| `EKF2_BARO_CTRL` | 1 |  |  | [`module.yaml:517`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L517) | [`EKF2.cpp:101`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L101) |
| `EKF2_BARO_DELAY` | 0 | ms | 0 … 300 | [`module.yaml:58`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L58) | [`EKF2.cpp:102`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L102) |
| `EKF2_BARO_NOISE` | 3.5 | m | 0.01 … 15.0 | [`module.yaml:311`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L311) | [`EKF2.cpp:103`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L103) |
| `EKF2_BARO_GATE` | 5.0 | SD | 1.0 …  | [`module.yaml:438`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L438) | [`EKF2.cpp:104`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L104) |
| `EKF2_GND_EFF_DZ` | 4.0 | m | 0.0 … 10.0 | [`module.yaml:448`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L448) | [`EKF2.cpp:105`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L105) |
| `EKF2_GND_MAX_HGT` | 0.5 | m | 0.0 … 5.0 | [`module.yaml:459`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L459) | [`EKF2.cpp:106`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L106) |
| `EKF2_MAG_TYPE` | 0 |  |  | [`module.yaml:418`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L418) | [`EKF2.cpp:137`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L137) |
| `EKF2_MAG_NOISE` | 0.05 | gauss | 0.001 … 1.0 | [`module.yaml:329`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L329) | [`EKF2.cpp:132`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L132) |
| `EKF2_MAG_GATE` | 3.0 | SD | 1.0 …  | [`module.yaml:378`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L378) | [`EKF2.cpp:135`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L135) |
| `EKF2_MAG_E_NOISE` | 0.001 | gauss/s | 0.0 … 0.1 | [`module.yaml:264`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L264) | [`EKF2.cpp:129`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L129) |
| `EKF2_MAG_B_NOISE` | 0.0001 | gauss/s | 0.0 … 0.1 | [`module.yaml:255`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L255) | [`EKF2.cpp:130`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L130) |
| `EKF2_HEAD_NOISE` | 0.3 | rad | 0.01 … 1.0 | [`module.yaml:320`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L320) | [`EKF2.cpp:131`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L131) |
| `EKF2_HDG_GATE` | 2.6 | SD | 1.0 …  | [`module.yaml:368`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L368) | [`EKF2.cpp:134`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L134) |
| `EKF2_DECL_TYPE` | 3 |  | 0 … 3 | [`module.yaml:394`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L394) | [`EKF2.cpp:136`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L136) |
| `EKF2_MAG_CHECK` | 1 |  | 0 … 7 | [`module.yaml:1262`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1262) | [`EKF2.cpp:139`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L139) |
| `EKF2_MAG_CHK_STR` | 0.2 | gauss | 0.0 … 1.0 | [`module.yaml:1271`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1271) | [`EKF2.cpp:140`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L140) |
| `EKF2_MAG_CHK_INC` | 20.0 | deg | 0.0 … 90.0 | [`module.yaml:1282`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1282) | [`EKF2.cpp:141`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L141) |
| `EKF2_MAG_ACCLIM` | 0.5 | m/s^2 | 0.0 … 5.0 | [`module.yaml:427`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L427) | [`EKF2.cpp:138`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L138) |
| `EKF2_MAG_DELAY` | 0 | ms | 0 … 300 | [`module.yaml:48`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L48) | [`EKF2.cpp:128`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L128) |
| `EKF2_SYNT_MAG_Z` | 0 |  |  | [`module.yaml:1298`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1298) | [`EKF2.cpp:142`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L142) |
| `EKF2_DRAG_CTRL` | 0 |  |  | [`module.yaml:1041`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1041) | [`EKF2.cpp:196`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L196) |
| `EKF2_DRAG_NOISE` | 2.5 | (m/s^2)^2 | 0.5 … 10.0 | [`module.yaml:1048`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1048) | [`EKF2.cpp:197`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L197) |
| `EKF2_BCOEF_X` | 100.0 | kg/m^2 | 0.0 … 200.0 | [`module.yaml:1063`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1063) | [`EKF2.cpp:198`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L198) |
| `EKF2_BCOEF_Y` | 100.0 | kg/m^2 | 0.0 … 200.0 | [`module.yaml:1078`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1078) | [`EKF2.cpp:199`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L199) |
| `EKF2_MCOEF` | 0.15 | 1/s | 0 … 1.0 | [`module.yaml:1100`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1100) | [`EKF2.cpp:200`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF2.cpp#L200) |

Bit meanings (from `module.yaml`): `EKF2_IMU_CTRL` bit 0 gyro bias, 1 accel bias, 2 gravity vector fusion ([`module.yaml:21-31`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L21-L31));
`EKF2_GPS_CTRL` bit 0 lon/lat, 1 altitude, 2 3D velocity, 3 dual-antenna heading ([`module.yaml:532-546`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L532-L546)); `EKF2_GPS_CHECK`
bits 0-8 ([`module.yaml:126-154`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L126-L154)); `EKF2_MAG_TYPE` 0 automatic, 1 heading, 5 none ([`module.yaml:398-419`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L398-L419)); `EKF2_DECL_TYPE` bit 0 use
the geo-lookup declination, bit 1 save it on disarm ([`module.yaml:382-397`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L382-L397)); `EKF2_MAG_CHECK` bit 0 strength, 1 inclination, 2 wait for
the WMM ([`module.yaml:1246-1263`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L1246-L1263)); `EKF2_HGT_REF` 0 baro, 1 GPS, 2 range, 3 vision ([`module.yaml:494-509`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/module.yaml#L494-L509)).

### 8.2 Where `common.h` and `module.yaml` disagree (module.yaml used)

| quantity | `common.h` struct value | `module.yaml` (used) |
|---|---|---|
| GNSS velocity noise | 0.5 (`common.h:319`) | 0.3 (`EKF2_GPS_V_NOISE`) |
| barometer noise | 2.0 (`common.h:292`) | 3.5 |
| wind NSD | 0.01 (`common.h:280`) | 0.05 |
| accel bias process noise | 0.01 (`common.h:276`) | 0.003 |
| `MCOEF` | 0.1 (`common.h:482`) | 0.15 |
| gyro bias limit | 0.4 (`common.h:468`) | 0.15 |
| GNSS check mask / EPH / EPV / SACC / PDOP / HDRIFT / VDRIFT | 21 / 5 / 8 / 1.0 / 2.0 / 0.3 / 0.5 (`common.h:327-334`) | 245 / 3 / 5 / 0.5 / 2.5 / 0.1 / 0.2 |
| ground-effect dead-zone | 5 (`common.h:296`) | 4 |
| mag check mask | 0 (`common.h:369`) | 1 |
| maximum delay | 110 ms (`common.h:268`) | 200 ms |

(`common.h` values read at the lines shown; they are not used by a running PX4 because `EKF2.cpp` overwrites them with the
parameter values, `EKF2.cpp:66-215`.)

### 8.3 Constants that are not parameters (`common.h`, `const` or `constexpr`)

| constant | value | line |
|---|---|---|
| initial wind uncertainty | 1 m/s | `common.h:279` |
| wind NSD scaling with vertical speed | 0.5 | `common.h:281` |
| `reset_timeout_max` | 7 s | `common.h:470` |
| `no_aid_timeout_max` | 1 s | `common.h:471` |
| `hgt_fusion_timeout_max` | 5 s | `common.h:472` |
| `BADACC_BIAS_PNOISE` | 4.9 m/s^2 | `common.h:78` |
| `BADACC_PROBATION` | 10 s | `common.h:77` |
| `GNSS_MAX_INTERVAL`, `MAG_MAX_INTERVAL`, `BARO_MAX_INTERVAL` | 0.5 s, 0.5 s, 0.2 s | `common.h:71,74,69` |
| `initial_tilt_err` / `switch_on_gyro_bias` / `switch_on_accel_bias` | 0.1 rad / 0.1 rad/s / 0.2 m/s^2 | `common.h:285-287` |
| `acc_bias_lim` limit used by the vertical bias check | 0.9 x lim | [`EKF/height_control.cpp:123-134`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/height_control.cpp#L123-L134) |

## 9. What our 3D sensors provide and what they do not

Source: `sensors/p3n_sensors.m` (the S5 sensor block; `sens` fields `t, k, gyro, acc, head, zb, zg, zv`, header line 16),
`config/p3_params.m`, `config/p3n_params.m`, `config/params_default.m`.

| e0p needs (PX4 input) | provided by our sim | gap |
|---|---|---|
| IMU delta angle, delta velocity at the filter step, with clipping flags | `gyro` (rate), `acc` (specific force, with Gaussian noise, bias, scale, cross-axis, thermal drift and the **replayed real 3-axis vibration**) every 200 Hz step (`p3n_sensors.m:69-74`) | e0p must sum two 200 Hz samples into one 100 Hz delta angle / delta velocity (DERIVED); **no clipping flag** (`delta_vel_clipping` is always false) |
| GNSS position (lat/lon/alt) | `zg` = true position + Gauss-Markov error (tau 60 s, per-axis std 2.12 m total, 30 % white) + white, **5 Hz**, only before `k_loss` or while the mission is inside the zone (`p3n_sensors.m:85-93`; `p3_params.m:120-129`) | PX4 treats the error as white; the sim's correlation is not modelled by e0p (as published) |
| GNSS velocity (NED) | `zv` = true velocity + white noise, per-axis std in [0.0425, 0.0741] m/s drawn per flight, vertical x `p3.gnss.vert`, same 5 Hz epochs and zone rule (`p3n_sensors.m:90-92`; `wpn_params.m:123` -> 0.05/1.1774 .. 0.05/0.6745) | the std is a per-flight truth draw (`Ss.s_gv`): e0p must **not** read it; PX4 uses `max(sacc, 0.3)`, so a receiver `sacc` value is needed (next row) |
| GNSS quality fields `hacc`, `vacc`, `sacc`, `fix_type`, `nsats`, `pdop` | **not provided** | needed by Section 5 (R of P, Hg, V; the quality gate, which needs `nsats`/`fix`/`pdop` too). Proposal GIẢ THUYẾT: a constant per field (hacc = CEP 2.5 m `p3.gnss.cep`; sacc = the middle of the velocity range; nsats / pdop / fix passing), chosen by the director (Q-3). The 10 s start-up health time and the mask are then moot in a replay that starts already aligned |
| Barometer height | `zb` = `-z` + bias (uniform +-150 Pa, `p3.baro.bias_pa`) + white 1.2 Pa (= 0.1 m), **20 Hz** (`p3n_sensors.m:77-81`; `p3_params.m:116-119`) | PX4's `EKF2_BARO_NOISE` = 3.5 m is 35x the sim noise; the bias of up to 12.5 m is exactly what the PX4 baro bias estimator is for while GNSS height is the reference |
| 3-axis magnetometer vector | **not in `p3n_sensors`**. `sens.head` is a **scalar heading** (yaw + white 1 deg noise `c.mag.heading_noise`, `sk8_px4_params.m:83`) used by e3x. A 3-axis model exists: `sensors/p3_mag.m` (IST8310: hard iron up to +-60 uT, soft iron, motor-current term 30 % of the field magnitude, 0.3 uT quantization, range clip, 200 Hz max), and its draws (`D.S_si`, `D.b_hi`, `D.k_mc`) come from `p3_draw_run.m:28-31`, which `p3n_draw_run` calls unchanged | **must be wired into `p3n_sensors`** (new output field, e.g. `mag`, truth enters only there: needs the true `R` and the motor-current fraction `c`); unit conversion uT -> gauss (/100); see Q-4 |
| Magnetic reference (declination, inclination, strength) | `p3.mag.B_ned` = B [cos(incl); 0; sin(incl)], declination 0, B = 25 / **50** / 65 uT, incl 0 / **30** / 60 deg (`p3_params.m:98-102`) | PX4 gets these from the **WMM via the GNSS fix** (`gps_checks.cpp:95-134`): the sim has no lookup. If e0p is to use `EKF2_DECL_TYPE` bit 0, the director must say what value it is given (Q-4) |
| Air density | not provided (`p3.baro.rho` = 1.225 is the sea-level constant) | PX4's initial value is the same standard density (`estimator_interface.h:377`): nothing to add |
| `in_air`, `at_rest` flags (land detector) | not provided | `in_air = true` is the filter's own initial value ([`EKF/ekf.cpp:84`](https://github.com/PX4/PX4-Autopilot/blob/v1.15.4/src/modules/ekf2/EKF/ekf.cpp#L84)); the mission is always airborne after take-off, so `true`, `at_rest = false` is a consistent choice for e0p (GIẢ THUYẾT) |
| Sensor latency | none (samples carry the sample time) | PX4 defaults assume a GNSS latency of 110 ms; Q-5 |
| Airspeed, range, flow, EV, aux velocity | not provided (and not needed) | none |

Magnitudes for the director (DERIVED from the cited files): sim IMU white noise per 200 Hz sample = noise density x sqrt(200):
accelerometer 150e-6 g x 9.80665 x sqrt(200) = 0.0208 m/s^2 (`params_default.m:103`), gyro 0.006 deg/s x sqrt(200) = 1.48e-3 rad/s
(`params_default.m:95`); the PX4 defaults `EKF2_ACC_NOISE` = 0.35 and `EKF2_GYR_NOISE` = 0.015 are 17x and 10x larger. The magnetometer
hard-iron truth up to 60 uT = 0.6 G exceeds the filter's `mag_B` state limit of 0.5 G (`ekf.h:337`): PX4 expects a **calibrated**
mag sample, so the sim must either hand e0p the calibrated vector or accept that part of the hard iron cannot be absorbed.

## 10. Mapping onto the e3x core (`estimator/e3x_*.m`)

What e3x is (read): a **model-based error-state EKF**. `e3x_dyn.m:21-23, 44` predicts the horizontal acceleration from the **drag law**
(`fb = [fd(1:2)/m; acc(3) - ba(3)]`), uses the **accelerometer x, y as a measurement** (`e3x_meas.m:12-14`, `e3x_step.m:49`), the scalar
**heading** `head` as the yaw measurement (`e3x_meas.m:26-29`), `zb` and `zg` (position only) as barometer and GNSS (`e3x_step.m:64-79`),
and does **not fuse `zv`** (`e3x_step.m:1` has no `zv` argument; the 2D code says the same, `wpn_simulate.m:66-68`). State: 39 error states (`e3_index.m:3-8` + `e3x_index.m`).

| PX4 element | e3x counterpart | e0p action |
|---|---|---|
| states q, v, p (NED, left-multiplied error, Hamilton `[w x y z]`) | `ix.p`, `ix.v`, `ix.th`, `quat2rot_hamilton`, `qmul`/`qexp` (**local functions of `e3x_step.m`, not callable from elsewhere**) | reuse the convention and `quat2rot_hamilton`; **copy** `qmul`/`qexp`/`wrap` into e3p; new index `e3p_index.m` (23 error states + the two scalar height-bias filters) |
| `gyro_bias`, `accel_bias` (3 + 3) | `ix.bg`, `ix.ba` (3 + 3; plus `s`, `c`, `Sa`, `Sg` scale / cross-axis consider states) | keep the 3 + 3, **drop** `s, c, kd, Sa, Sg` (PX4 has none) |
| `mag_I`, `mag_B` (6) | none | **add** |
| `wind_vel` (2, random walk) | `ix.wbar` (2, random walk `q_wbar`), `ix.wz` (vertical, inert), `ix.wg` (3 gust Gauss-Markov), `em.q_wbar`, `em.sig_h`, `em.tau_h` | keep only the 2-state random walk with `EKF2_WIND_NSD` x (1 + 0.5 abs(height-rate LPF)); **no gust, no `wz`** |
| GNSS error state `ix.beta` (3, Gauss-Markov), baro bias state `ix.bb` | present | **remove** (PX4: white GNSS error, separate scalar bias KFs for height) |
| prediction | `e3x_step.m:15-44`: nominal from the **drag model**, `Phi = I + F dt`, `Q` from `q_v, gyro_nd, acc_nd, q_ba, q_bg, q_wbar` and the GM states | **new `e3p_step.m` prediction**: strapdown from `gyro`, `acc` (all three axes), `P = A P A' + G diag(...) G'` with `EKF2_ACC_NOISE` / `EKF2_GYR_NOISE` per step, bias and wind additions of Section 4 at dt = 0.01 s. `e3x_dyn.m` cannot be reused |
| drag fusion | `e3x_meas.m:11-25`: acc-xy measurement with the mixed law `e3x_drag.m`, `ba` in `H`, per-axis `D2`, scale `kd`, full simultaneous update | **new** drag fusion with the PX4 form (elliptic BCOEF, MCOEF, `rho`, 3D-norm, 5-sample average, `R = max(DRAG_NOISE, 0.5)`, 5 sigma, **no `ba` in H**, sequential x then y); `e3x_drag.m` is not equivalent (Section 6) |
| heading | scalar `head` measurement `e3x_meas.m:26-29` | **replace** by the 3-axis mag fusion M + declination D (needs the mag vector in `sens`) |
| GNSS position `zg` | `e3x_step.m:72-79` (3-vector with the beta state) | **replace** by P (2D, gate 5 sigma) and Hg (height, bias estimator) |
| GNSS velocity `zv` | in `sens` (`p3n_sensors.m:90-92`), **unused** by e3x | **add** V (3 axes, gate 5 sigma, z noise x1.5) |
| barometer `zb` | `e3x_step.m:64-71`: `H` on `-z` and `bb` | **replace** by B with the scalar bias estimator and the height-reference logic |
| gravity fusion, zero-innovation heading, fake position | none | **add** G (needs the "no horizontal aiding" and accel-magnitude conditions); H0 and F per Section 5 (F inert in flight) |
| update algorithm | `e3x_step.m:84-88`: one stacked `K = P H'/(HPH'+R)`, Joseph, `K(consider,:) = 0` | **sequential scalar updates** with per-source gates and the order of Section 5 |
| initialisation | `e3x_init.m`: GNSS position, wind from the drag inverse, heading from the sensor, `kd = 1`, `P0 = em.P0` | tilt from the accelerometer (`ekf.cpp:261-277`), yaw from the mag (`mag_control.cpp:346-380`, variance `EKF2_HEAD_NOISE`² = 0.09), velocity and position from the first GNSS sample, wind 0 +- 1, covariances of Section 3 |
| timeouts and modes | none (e3x has no mode logic) | **add** the counters of Section 7 (1 s, 5 s, 7 s), the GNSS quality gate (Section 5), `mag_3D` / heading selection, the height-reference fallback |
| model/params class tags | `config/p3n_params.m` `n3.e3x.*` | new `n3.e3p.*` block; every value in Sections 4, 5, 8 with `SOURCE:` pointing at this file and the PX4 line; test "every default equals `E0P_spec.md`" (`S5_tickets.md` T-e0p1) |
| sensor block | `p3n_sensors.m` | add a 3-axis `mag` output (Section 9); optionally constant GNSS accuracy fields |

Shared with e3x and reusable as is: `config/p3n_params.m` conventions, the `sens` stream and its zone rule (it already gives PX4 the
"no GNSS" interval), `quat2rot_hamilton`, the NED / Hamilton convention, the flyer/mission interface.

## 11. NOT READ (so nothing is claimed about them)

- `boards/px4/fmu-v5/` and any ROMFS airframe file (they may change `EKF2_*` defaults for a given vehicle).
- `src/modules/sensors/` and `src/drivers/` (IMU integration rate into `vehicle_imu`, magnetometer / baro / GNSS driver rates, mag and
  baro calibration), `lib/world_magnetic_model`, `lib/atmosphere`, `lib/matrix`.
- `EKF/aid_sources/ZeroGyroUpdate.cpp` details, `EKF/yaw_estimator/EKFGSF_yaw.cpp`, `EKF/output_predictor.cpp`, `EKF/terrain_estimator.cpp`,
  `EKF/airspeed_fusion.cpp`, `EKF/sideslip_fusion.cpp`, optical flow, range, EV, aux velocity, `gps_yaw_fusion.cpp`.
- `EKF/python/tuning_tools/mc_wind_estimator/mc_wind_estimator_tuning.py` (only its readme was read).
- The generated Jacobians' contents (`generated/*.h`): the **symbolic definitions** in `derivation.py` were read instead; the generated
  C++ was not re-derived or compared to them.
- `EKF2.cpp` beyond the lines cited (publication, preflight checks, multi-instance selector `EKF2Selector`).
- Any PX4 release other than v1.15.4.

## 12. Open questions for the director

- **Q-1 Release.** v1.15.4 was chosen because the repo names none; v1.16.x exists and is unread. If the paper must cite the newest
  stable release, the table values need a re-read (the structure of Section 7 may differ).
- **Q-2 Drag fusion and its coefficients.** PX4 ships drag fusion **off** and `BCOEF` 100 / `MCOEF` 0.15; `EK_audit.md` and the ticket
  assume it on and tuned. Which e0p variants fly: shipped values only (`ekf2_def`), coefficients from the T-C calibration
  (`ekf2_tun`, Section 6 mapping, GIẢ THUYẾT), or both? The mapping loses the x / y difference of D2 (elliptic blend) and the per-axis D1.
- **Q-3 GNSS accuracy fields** (`hacc`, `vacc`, `sacc`): not in the sim; which constants? They set R of V, P, Hg and the quality gate.
- **Q-4 Magnetometer input.** Raw `p3_mag` output (hard iron up to 0.6 G, above the 0.5 G state limit, and a motor-current term that
  varies with thrust) or a calibrated vector? Which magnetic reference does e0p receive (declination 0 and the WMM strength / inclination
  of `p3.mag`, or none, `EKF2_DECL_TYPE` = 0)? Wiring `mag` into `p3n_sensors` is a change of an S5 sensor file (owner: Engineering).
- **Q-5 Latency and the delayed horizon.** PX4's `EKF2_GPS_DELAY` default is 110 ms and fuses at a delayed horizon with an output predictor;
  our sensors have no latency. Proposal (GIẢ THUYẾT): set the delays to 0 and fuse at the current time with no output predictor.
- **Q-6 What the mission does with `EKF2_NOAID_TOUT`.** PX4 only flags the solution invalid 5 s after the last aiding; the 2D `e0p` has
  no such flag. Does the competitor's mission consume it (e.g. trigger a stop)? Spec default: no, the estimate is used as it is.
- **Q-7 Gravity fusion** (on in flight after the GNSS flag clears, `EKF2_IMU_CTRL` bit 2 default 1): it adds a measurement the E0 family
  does not have. Confirm it stays on (the default), since the decision is "what PX4 fuses".
- **Q-8 In-air / at-rest flags** as in Section 9 (`in_air = true`, `at_rest = false`).
- **Q-9 EKF-GSF yaw estimator** omitted (the magnetometer gives yaw); confirm.
- **Q-10 Rates.** The 200 Hz IMU is summed into 100 Hz steps. The magnetometer sample rate to feed e0p is open: PX4's rate is a driver
  property (NOT READ); the IST8310 data-sheet maximum is 200 Hz (`p3.mag.rate`).

## 13. For Kiểm định: how to re-read ten values

```
git clone --branch v1.15.4 --filter=blob:none --sparse https://github.com/PX4/PX4-Autopilot.git px4
cd px4 && git sparse-checkout set src/modules/ekf2 && cd src/modules/ekf2
sed -n '246p;275p;589p;1041p;1048p;1063p;1100p;284p;329p;544p' module.yaml   # ACC_B_NOISE, WIND_NSD, NOAID_TOUT, DRAG_CTRL, DRAG_NOISE, BCOEF_X, MCOEF, GPS_V_NOISE, MAG_NOISE, GPS_CTRL defaults
sed -n '191p;107p' EKF/covariance.cpp        # wind process noise line; dt definition
sed -n '470p;474p' EKF/common.h              # reset_timeout_max (7 s), valid_timeout_max (5 s)
sed -n '153p' EKF/drag_fusion.cpp            # drag innovation gate 5
sed -n '83p' EKF/gravity_fusion.cpp          # gravity gate 0.25
```
The `default:` lines in `module.yaml` are linked row by row in Section 8.1; Kiểm định may also run
`python3` over `module.yaml` and compare with that table (the table was generated by such a parse, not typed).

## 14. Director's answers (2026-12-13)

- **Q-1:** keep v1.15.4, the last stable release before 1.16. v1.16.x is not read, and the paper names v1.15.4.
- **Q-2:** both variants. The judged e0p is the strongest one: drag fusion ON with T-C's calibrated coefficients, so the competitor gets its best. The shipped default (drag off, BCOEF 100) is logged only.
- **Q-3:** hacc / vacc / sacc = the simulator's own GNSS noise σ (position horizontal, vertical, velocity), so the gates see the true noise level.
- **Q-4:** the magnetometer is fed calibrated (hard iron removed, as after a PX4 ground calibration), with the simulator's field and declination. Noise comes from the datasheet (IST8310 on Pixhawk 4; source tag required). Adding a 3-axis mag output to p3n_sensors is a separate Engineering ticket (T-S2), behind tests; the B3 sample-equality test must stay green.
- **Q-5:** delay 0, no output predictor.
- **Q-6:** the NOAID flag is not used for decisions. C1 is judged offline on each flyer's own bound (RN rev. 12).
- **Q-7:** keep gravity fusion as v1.15.4 does by default.
- **Q-8:** in_air = true from take-off, at_rest = false in flight.
- **Q-9:** EKF-GSF yaw is not built; it only resets yaw after failures we do not simulate.
- **Q-10:** mag at the simulator's mag rate, as declared in T-S2.
- **refs/README PX4e:** add a v1.15.4 tag entry next to the main-branch entry (Phòng Tài liệu, nit).
