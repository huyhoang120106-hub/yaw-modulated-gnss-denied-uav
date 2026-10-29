# Platform parameter provenance (WP-N 2D stack)

This is an audit only: no study runs. It changes one piece of code, the motor-vibration
option (Section 6). That option is off by default, and with it off every run is
bit-identical to before. Sources were read on 2026-10-29; the list is at the end.

Scope:
- every physical or sensor value that the 2D stack reads, from `config/params_default.m`,
  `experiments/wpr/wpr_params.m` (G1), `experiments/wpn/wpn_params.m` and
  `experiments/wpn/wpn_level.m`;
- the 3D values in `config/p3_params.m`, where they decide the platform.

The files in `model/`, `sensors/` and `wind/` hard-code no physical value; they read these
structs (grep, 2026-10-29). **`experiments/wpn/wpn_simulate.m` is the exception (Section 7).**

## Answer

1. **The 2D stack is not one vehicle.** It combines:
   - the SK8 airframe and drag (CB);
   - the Pixhawk 4 IMU part (ICM-20689);
   - a gyro bias taken from an MPU-6050 Allan study;
   - simulator IMU defaults (RotorS ADIS16448) for the v1 "industrial" grade;
   - a tactical IMU (STIM300);
   - GNSS and magnetometer values from PLAN.md;
   - wind from two sites: the CB flight site and the EPFL MoTUS site.

   The reference airframe today is SK8 (CLAUDE.md: CB is the baseline). **Of the 49 rows
   in Section 1, 32 are flagged:** 17 come from another platform and 15 have no source
   (Section 2).
2. **Proposed reference platform: RotorS Iris.** Its model files give a source for 25 of
   the values this stack needs, against 15 for PX4 x500 (Section 3). Its IMU is a named
   part (ADIS16448) with bias, random-walk and turn-on terms; the x500 IMU has white
   noise only. RotorS also has a real counterpart with published specifications, the
   3DR Iris+.
   - Moving to it **changes the airframe the whole study rests on** (m, drag) and
     conflicts with the CLAUDE.md rule "baseline = CB SK8". **This is your decision**
     (CLAUDE.md rule 10). Nothing has been switched.
3. **Defect found:** the MIL-F-8785C scale length is evaluated with the altitude in
   metres in a formula written in feet. This happens in three files (Section 7).
   - At 20 m, L_u comes out as 143.6 m instead of 116.1 m (+24 %).
   - Not fixed, because a fix changes earlier results (WP-N, P3D Step 1, WP1). Your
     call.

## 1. Every physical / sensor parameter

Platform key:
- **SK8** = CB's airframe (the reference today).
- **PX4** = Pixhawk 4 board.
- **RS** = RotorS simulator.
- **PXi** = PX4 gazebo-classic iris.
- **—** = no platform: a design choice, a PLAN.md default or a site value.

Flag key:
- ⚠ = the source platform is not SK8.
- ✗ = no source.

### Airframe, aerodynamics (2D truth)

| parameter | value | unit | source | platform | flag |
|---|---|---|---|---|---|
| p.g | 9.80665 | m/s² | 3rd CGPM (1901) | — | |
| p.uav.m | 7.910 | kg | CB Table II | SK8 | |
| p.drag.D2 (x, y; z) | 0.36, 0.28; 0.35 | N s²/m² | CB Sec. IV-B, quadratic fit | SK8 | |
| p.drag.d0, p.drag.D1 | 0 | N, N s/m | CB Sec. IV-B (quadratic-only fit) | SK8 | |
| p.drag.linear_fit.D1 (sensitivity) | 2.74, 1.44, 2.67 | N s/m | CB Sec. IV-B, linear fit | SK8 | |
| p.drag.est_rel_error → k_d prior | ±15 % (σ 8.7 %) | – | user decision 2026-10-13; k_d is a consider state | — | |

### Airframe, 3D only (not read by the 2D stack)

| parameter | value | unit | source | platform | flag |
|---|---|---|---|---|---|
| p.uav.motor_to_motor | 1.0414 | m | CB Table II | SK8 | |
| p.uav.J_geom: motor, arm, box side, box height | 0.35 kg, 0.10 kg, 0.35 m, 0.15 m | kg, m | none (frame-geometry ASSUMPTION; P3D uses a ±30 % RANGE) | — | ✗ |
| p.thrust.poly | 78.2270 … | N | CB eq. (30) | SK8 | |
| T-Motor table (p3) | MN505-S KV320, P20*6, 24 V | N, N m, A, rpm | [TM] | T-Motor bench, not SK8's MF2009 propeller | ⚠ |
| tau_down/tau_up (SK8, p3) | 2 | – | [PXi] | PXi | ⚠ |
| tau_up range (SK8, p3) | 0.0125–0.1 | s | lower end [PXi], rest user | PXi / — | ⚠ |

### Control and manoeuvre limits

| parameter | value | unit | source | platform | flag |
|---|---|---|---|---|---|
| q.ctrl.wn, zeta | 0.8, 0.9 | rad/s, – | ASSUMPTION | — | ✗ |
| q.ctrl.tau_tilt | 0.1 | s | ASSUMPTION | — | ✗ |
| q.ctrl.k_yaw | 2 | 1/s | ASSUMPTION | — | ✗ |
| q.ctrl.tilt_max | 0.6 (31°) | – | ASSUMPTION | — | ✗ |
| p.yaw.amp, p.yaw.rate | ±180°, 30°/s | rad, rad/s | PLAN.md | — (no source for the yaw authority of SK8) | ✗ |
| w.V | 5 | m/s | user (WP1 path) | — | |

### Wind

| parameter | value | unit | source | platform / site | flag |
|---|---|---|---|---|---|
| p.wind.mean_speed | 7.00 | m/s | CB Table III (calibration flight) | CB site | |
| p.wind.mean_dir | 30° | rad | ASSUMPTION | — | ✗ |
| p.wind.sigma_u | 1.5 | m/s | PLAN.md | — | ✗ |
| p.wind.altitude, V_min | 20, 2 | m, m/s | PLAN.md | — | ✗ |
| L_u = L_v | 116.1 (params_default) / **143.6 (wpn_simulate)** | m | MIL-F-8785C | — | Section 7 |
| measured wind (WP-N diagnostic, v1, v2) | anem7, 20 Hz | m/s | MoTUS, Zenodo 10.5281/zenodo.1033386 | EPFL urban site, not the CB site | ⚠ |

### IMU, current grade G1 (truth and E0)

| parameter | value | unit | source | platform | flag |
|---|---|---|---|---|---|
| p.imu.rate | 200 | Hz | CB Table II | SK8 | |
| gyro noise density | 0.006 (max 0.01) | °/s/√Hz | ICM Table 1 | PX4 (ICM-20689) | ⚠ |
| gyro ZRO tolerance; tempco | ±5; ±0.05 | °/s; °/s/°C | ICM Table 1 | PX4 | ⚠ |
| gyro scale; cross-axis | ±2 % (±3 max); ±2 % (±5 max) | – | ICM Table 1 | PX4 | ⚠ |
| accelerometer noise density | 150 (max 210) | µg/√Hz | ICM Table 2 | PX4 | ⚠ |
| zero-g tolerance; tempco | ±80; ±0.75 | mg; mg/°C | ICM Table 2 | PX4 | ⚠ |
| accelerometer sensitivity; cross-axis | ±2 %; ±2 % | – | ICM Table 2 | PX4 | ⚠ |
| gyro in-run bias (Gauss–Markov σ, τ) | 0.002449 °/s (8.8 °/h), 100 s | °/s, s | [RU], Allan deviation of an **MPU-6050** | another part | ⚠ |
| accelerometer in-run bias | 0 (none) | – | none (datasheet gives none) | — | ✗ |
| gyro thermal drift | off (G1 = compensated) | – | user | — | |
| dT over the outage | 2 | °C | user | — | |

The ICM-20689 is the Pixhawk 4 main IMU (PX4 docs). CB flew a Cube Orange, a different
board (`config/p3_params.m`).

### IMU, other grades

| grade | value | source | platform | flag |
|---|---|---|---|---|
| G0 (v1) | all values: RotorS `kDefaultAdis…` | [RS] gazebo_imu_plugin | RS (simulator defaults, about 2× the datasheet noise) | ⚠ |
| I (v2) | gyro BI 14.5 °/h, ARW 0.66 °/√h, bias repeatability 0.5 °/s, accelerometer BI 250 µg | [ADIS] parametric table | ADIS16448 | ⚠ |
| I (v2), gaps | accelerometer noise 0.004 m/s²/√Hz, turn-on 20 mg, τ 1000 / 300 s | [RS] | RS | ⚠ |
| T | gyro BI 0.3 °/h, ARW 0.15 °/√h; accelerometer BI 0.04 mg, VRW 0.07 m/s/√h | [STIM] | STIM300 | ⚠ |
| T, gaps | τ 1000 / 300 s; turn-on = G1 tolerance std | [RS]; STATE | RS / PX4 | ⚠ |

### Magnetometer, barometer, GNSS

| parameter | value | unit | source | platform | flag |
|---|---|---|---|---|---|
| p.mag.rate | 200 | Hz | CB Sec. IV-A | SK8 | |
| p.mag.heading_noise | 0.5° | rad | PLAN.md | — | ✗ |
| p.mag.inclination | 30° | rad | ASSUMPTION (only the direction matters) | — | ✗ |
| p.mag.disturbance | 0 (WP-S: 0.5°, 2°) | rad | PLAN.md / user | — | |
| p.baro.* | 20 Hz, 0.3 m | Hz, m | PLAN.md (not read in 2D: constant altitude) | — | ✗ |
| p.gnss.rate | 5 | Hz | CB Table II | SK8 | |
| p.gnss.sigma_h, gm_tau | 1.5, 60 | m, s | PLAN.md | — | ✗ |
| p.gnss.sigma_white | 0.5 | m | ASSUMPTION (PLAN.md names the term, no value) | — | ✗ |
| P3D GNSS (comparison) | 2.5 m CEP → 2.12 m per axis | m | [UBX] NEO-M8 Table 1 | PX4 kit receiver | ⚠ |

Estimator tuning values (`q.est.*`, `w.est.jac_floor`) are not physical and are not
listed.

## 2. Flags against the reference airframe (SK8)

Different platform (⚠):
1. **IMU part.** ICM-20689 is the Pixhawk 4 part (11 rows above), not CB's Cube Orange.
2. **G1 gyro in-run bias.** It comes from an MPU-6050 (another part, another board).
3. **G0 / I / T.** These are simulator defaults or other parts, which is by design: they
   are sensitivity grades.
4. **P3D only.** The rotor table is a T-Motor propeller that is not CB's, and the motor
   time constants come from PXi.
5. **Measured wind.** The EPFL urban site is not CB's flight site.

No source (✗): the controller and tilt limit, yaw manoeuvre authority, wind direction,
σ_u, altitude, the GNSS error model, magnetometer noise, the accelerometer in-run bias of
G1, and the J geometry masses.

Internal inconsistency:
- **"Iris" in `config/p3_params.m` is the PX4 gazebo-classic iris [PXi], not the RotorS
  iris.** The constants differ:

  | constant | PXi | RotorS |
  |---|---|---|
  | kT | 5.84e-6 | 8.54858e-6 |
  | kQ/kT | 0.06 | 0.016 |
  | w_max | 1100 | 838 rad/s |
  | rotor drag | 1.75e-4 | 8.06e-5 |
  | J | diag(0.029, 0.029, 0.055) | diag(0.035, 0.046, 0.098) kg m² |
  | m | 1.55 | 1.5 kg |

## 3. Reference platform: RotorS Iris vs PX4 x500

Model inputs of this stack that each platform's files give a value for:

| quantity | RotorS Iris [RSi] [RSc] | PX4 x500 [X5] |
|---|---|---|
| mass | 1.5 kg | 2.0 kg |
| inertia | diag(0.0347563, 0.0458929, 0.0977) | diag(0.021667, 0.021667, 0.04) |
| rotor positions | x ±0.13, y 0.22 / 0.20, z 0.023 m | ±0.174, ±0.174, 0.06 m |
| kT, kQ/kT | 8.54858e-6 N/(rad/s)², 0.016 m | same |
| motor τ up / down | 0.0125 / 0.025 s | same |
| w_max | 838 rad/s | 1000 rad/s |
| rotor drag coefficient | 8.06428e-5 | same |
| body (quadratic) drag | **none** | **none** |
| IMU white noise (gyro, accelerometer) | 3.394e-4 rad/s/√Hz, 4.0e-3 m/s²/√Hz (ADIS16448) | 8.73e-4 rad/s, 6.37e-3 m/s² per sample at 250 Hz |
| IMU bias random walk, τ (gyro, accelerometer) | 3.8785e-5, 6.0e-3; 1000 s, 300 s | none |
| IMU turn-on bias σ (gyro, accelerometer) | 0.0087 rad/s, 0.196 m/s² | none |
| GNSS | 5 Hz; horizontal 3.0 m, vertical 6.0 m; velocity 0.1 m/s std | 30 Hz; no noise |
| magnetometer | noise 0.08 µT, initial bias 0.4 µT, field (21.493, 0.815, 42.795) µT | noise 0.3 µT |
| barometer | variance 0 (none) | 3 Pa std |
| real counterpart with a spec sheet | 3DR Iris+ [IRIS]: 1282 g with battery, **400 g payload**, 3S 5.1 Ah (56.6 Wh), 16–22 min, 920 kV motors, 9.5×4.5 in props, Pixhawk 1 (MPU-6000 main IMU [APp]) | Holybro X500 V2 (frame 610 g, 2216 KV920, 1045 props; payload "1500 g without battery" is a retailer listing, not verified) |
| **values given** | **25** | **15** |

- Airframe: both files carry the same RotorS-derived rotor constants.
- Sensors: only RotorS models a named IMU with bias and turn-on terms, a GNSS with noise,
  and a magnetometer bias.
- **Neither gives body drag.** On either platform the quadratic drag that carries CB's
  wind estimate has no source.

Derived (computed from the values above):
- RotorS Iris hover rotor speed w_h = sqrt(m g / 4 kT) = 656 rad/s (78 % of w_max,
  104 Hz).
- Rotor drag at hover: D1 = 4 w_h c_d = 0.212 N s/m, D1/m = 0.14 1/s.
- SK8 drag in a 7 m/s airspeed: D2 |v|/m = 0.32 (x) and 0.25 (y) 1/s. The drag signal per
  unit airspeed is about half of SK8's.

## 4. What must change for a consistent RotorS Iris reference

| # | item | today | change to | effect |
|---|---|---|---|---|
| 1 | mass | 7.910 kg (SK8) | 1.5 kg [RSi] | 2D truth and E0 |
| 2 | drag | CB quadratic D2 | rotor drag D1 = 4 w_h c_d = 0.212 N s/m [RSi] (computed); body drag: **RANGE** (no source on either platform) | wind observability (Section 3); the drag-model mismatch ±15 % becomes the k_d STATE prior |
| 3 | thrust, J, rotor layout, motor τ, w_max | CB poly, T-Motor table, geometry J (ASSUMPTION), PXi ratios | [RSi] values | P3D only; drops the J ASSUMPTION masses |
| 4 | P3D "Iris" | [PXi] | [RSi] (or keep PXi and name it so) | one Iris in the repo |
| 5 | IMU | ICM-20689 (Pixhawk 4) | simulator reference: RotorS ADIS16448 (= v1 G0). Real Iris+: **MPU-6000** [MPU] (gyro 0.005 °/s/√Hz, ZRO ±20 °/s, accelerometer 400 µg/√Hz, zero-g ±50 mg x/y) | the [RU] MPU-6050 bias proxy becomes the same part family (one joint datasheet) |
| 6 | GNSS | PLAN.md 1.5 m GM + 0.5 m white | [RSc] 3.0 m horizontal std, 5 Hz (or the NEO-M8 CEP of P3D) | pre-loss convergence |
| 7 | magnetometer | PLAN.md 0.5° | [RSc] 0.08 µT noise (0.21° in its 21.5 µT horizontal field) and 0.4 µT initial bias (1.1°) | heading |
| 8 | controller, tilt limit, yaw rate | ASSUMPTION | PX4 / ArduPilot parameter defaults (not read here) | — |
| 9 | wind | CB site 7 m/s; MoTUS | unchanged (site values) | the Iris tilt in 7 m/s is D1 v/(m g) = 0.10 (5.8°) |
| 10 | results | WP-N, escape v1, v2 are SK8 results | rerun | conflicts with "CB SK8 baseline" (CLAUDE.md): **your decision** |

## 5. IMU grades rebuilt from datasheets

Conversions:
- ARW = gyro noise density × 60 (°/s/√Hz → °/√h);
- VRW = accelerometer density × g × 60 (→ m/s/√h);
- a ± tolerance is uniform, so its σ = bound/√3.

| | **G1 current: ICM-20689** [ICM] | alt. G1 for Iris+: MPU-6000 [MPU] | **G0 industrial: ADIS16448** [ADIS] | **T tactical: STIM300** [STIM] |
|---|---|---|---|---|
| gyro bias instability | not given; proxy 8.8 °/h [RU] (MPU-6050) | not given; [RU] same family | 14.5 °/h | 0.3 °/h |
| ARW | 0.36 °/√h (0.006 °/s/√Hz) | 0.30 °/√h (0.005) | 0.66 °/√h (density 0.0135 → 0.81) | 0.15 °/√h |
| accelerometer bias instability | not given | not given | 250 µg | 0.04 mg |
| VRW | 0.088 m/s/√h (150 µg/√Hz) | 0.235 m/s/√h (400 µg/√Hz) | not obtained ([RS] 0.24 borrowed) | 0.07 m/s/√h |
| gyro turn-on | ±5 °/s (σ 2.9) | ±20 °/s | 0.5 °/s repeatability | not obtained (STATE) |
| accelerometer turn-on | ±80 mg (σ 46) | ±50 mg x, y; ±80 mg z | not obtained ([RS] 20 mg) | not obtained (STATE) |
| mass | on the autopilot board: 4×4×0.9 mm LGA; Pixhawk 4 board 15.8 g [PX4] | on the board: 4×4×0.9 mm QFN; Pixhawk 1 board 38 g [APp] | not obtained (RotorS model: 15 g) | 55 g, 45×39×22 mm [STIMo] |
| power | 3 mA at 1.8 V = 5.4 mW [ICM] Table 3 | 3.8 mA at 2.375–3.46 V = 9–13 mW | not obtained | not obtained (Safran datasheet: bot-check page) |
| vs Iris+ (400 g payload, 56.6 Wh) | already on board | already on board | ≈ 4 % of payload if 15 g | **14 % of payload** (55 g) plus its interface electronics |

Source notes:
- **[STIM] version.** It gives 0.3 °/h today. A search result attributes 0.5 °/h to an
  older NovAtel sheet and the 2012 Sensonor release. The 0.5 °/h figure was not read
  here.
- **ADIS16448 not obtained.** Its supply current, mass, VRW and accelerometer turn-on bias
  could not be read: analog.com returned 503 or reset the connection, and the mirror
  showed only preview pages. These stay borrowed from [RS] and flagged.
- **Code names.** The datasheet G0 above is code grade `'I'` (`n.esc2.imu_I`). Code grade
  `'G0'` stays as the v1 RotorS defaults, so that v1 reproduces.
- **Average power.** The Iris+ average electrical power, 154–212 W, is the battery energy
  over the rated flight time (computed, full discharge). The tactical IMU's power is
  small against it; its mass is not.

## 6. Motor-vibration noise option (off by default)

**Code:**
- `wpn_simulate` option `opt.vib = k`. The default is 0, which is off.
- Parameters in `n.vib` (`experiments/wpn/wpn_params.m`).

**Model.** White noise, unknown to E0, added to the IMU samples:
- accelerometer: per-sample std a_k · s;
- gyroscope: per-sample std g_k · a_k · s;
- the scale is s = (Ω/Ω_h)^n.vib.exp_omega = (T/T_h)^(exp_omega/2), with T/T_h = |f_z|/g
  the thrust over the hover thrust. The ratio needs no platform constant, because T = kT Ω².

**Parameters:**

| parameter | values (k = 1, 2, 3) | class | source |
|---|---|---|---|
| a_k, accelerometer per-sample std at hover | 0, 15, 30 m/s² | RANGE | [APv]: VIBE (RMS of the raw accelerometer above 5 Hz) on a 3DR IRIS "normally below 15 m/s/s but occasionally peak to 30"; below 30 is "normally acceptable" |
| g_k, gyro linear-acceleration sensitivity | 0, 0.015, 0.1 °/s/g | RANGE | 0.015 [ADIS], 0.1 [MPU]; the ICM-20689 gives none |
| exp_omega | 2 | SOURCE | rotating-imbalance force m e Ω² |

**Use and limits:**
- **The 15 / 30 m/s² levels are raw, before the autopilot's low-pass and notch filters.**
  At the 200 Hz samples they are an upper bound, a stress case, not an expected level.
  The post-filter level is not published for any of these platforms.
- The term is white. Real vibration is tonal, at the rotor frequency (104 Hz for the
  RotorS Iris at hover) and the blade-pass frequency, and it aliases at 200 Hz.
- **Implementation.** The term reuses the existing white-noise samples with the combined
  std, so it draws no random numbers.
  - With `opt.vib` absent or 0, the output is bit-identical. This was checked against the
    previous code for G1 and I flights, and is a test in `tests/test_wpn.m`.
  - The v2 runs in progress are therefore unaffected.
- **Seed disclosure.** The implementation check flew seeds 93101–93102: Dryden wind,
  80 s flights, a 20 s outage, the bit-identity comparison and one k = 2 flight. These are
  v2 test seed numbers. No escape time or measured-wind flight was computed, and nothing
  was tuned on them.

## 7. Defect: MIL-F-8785C scale length with the altitude in metres

The formula L_u = h/(0.177 + 0.000823 h)^1.2 and σ_w/σ_u = (0.177 + 0.000823 h)^0.4 takes
h in **feet** and gives L in feet. `params_default` converts correctly (116.1 m at 20 m).
Three places pass h in metres:

| file | what | at 20 m | used by |
|---|---|---|---|
| `experiments/wpn/wpn_simulate.m:125` | L_u | 143.6 m instead of 116.1 (+24 %); estimator gust τ 20.5 s instead of 16.6 | WP-N training and Dryden test (truth and E0), v1 Dryden calibration, v1/v2 E0 gust model (the measured-wind truth is unaffected) |
| `config/p3_wind_case.m:15–16` | L_u, σ_w | L_u as above; σ_w/σ_u 0.518 instead of 0.556 | P3D Step 1 (its PSD check compares against the same formula, so it passed) |
| `analysis/bnd_params.m:33` | σ_w | 0.518 instead of 0.556 | WP1 bounds |

All three also hard-code the constants (CLAUDE.md rule 3).

**Proposed fix:** one function, `wind/mil_low_altitude.m` (h in m → L_u, σ_w/σ_u through
feet), used by all three, plus a test against params_default. It changes earlier results,
so it waits for your decision.

## Sources (read 2026-10-29)

- [CB] Chen & Bai, IEEE TAES 62 (2026) 528–537.
- [ICM] TDK ICM-20689 DS-000114 rev 2.2: Tables 1–3 (sparkfun copy).
- [MPU] InvenSense PS-MPU-6000A-00 rev 3.1 (MPU-6000/MPU-6050), Sec. 6.1–6.3 (sparkfun
  copy).
- [RU] Rudyk et al., Sensors 20(17):4841, 2020.
- [ADIS] ADIS16448 rev H parametric table, radiolocman.com di=449187.
- [STIM] NovAtel "OEM-IMU-STIM300 sensor specifications" (values from Safran).
- [STIMo] NovAtel "OEM STIM300 overview" (size, weight).
- [RS] ethz-asl/rotors_simulator gazebo_imu_plugin defaults (as `analysis/wp1bs_params.m`).
- [RSi] rotors_simulator master, `rotors_description/urdf/iris.xacro`.
- [RSc] the same, `component_snippets.xacro` (default_imu, default_gps,
  default_magnetometer, default_pressure_sensor).
- [X5] PX4/PX4-gazebo-models main, `models/x500_base/model.sdf` and `models/x500/model.sdf`.
- [PXi] PX4-SITL_gazebo-classic iris (as `config/p3_params.m`).
- [IRIS] Adafruit product 2199, "3DR Iris+" specifications.
- [APp] ArduPilot docs, "Pixhawk overview" (sensors, 38 g).
- [PX4] PX4 docs, "Pixhawk 4" (ICM-20689, BMI055 / ICM-20602, IST8310, MS5611; 15.8 g).
- [APv] ArduPilot Copter docs, "Measuring Vibration".
- [UBX] u-blox NEO-M8 UBX-15031086 R14.
- MoTUS: Zenodo 10.5281/zenodo.1033386.
