# Platform consolidation: SK8 (CB) with the Pixhawk 4 sensor suite

User request, 2026-10-29 (verbatim):

> Platform consolidation (decision: keep SK8/CB, no switch to Iris).
> 1) Fix MIL-F-8785C ft/m bug in wpn_simulate.m:125, p3_wind_case.m, bnd_params.m; add unit test
>    (L_u at 20 m = 116.1 m). Erratum note in analysis/wpn_diagnostic.md (no WP-N rerun).
> 2) Reclassify all 49 params in analysis/platform_params.md: PLATFORM (SK8/CB only),
>    SENSOR (Pixhawk 4 suite only: ICM-20689, IST8310, u-blox M8N datasheets), DESIGN (rationale).
>    Replace MPU-6050 Allan gyro bias and PLAN.md GNSS/mag values with Pixhawk 4 datasheet values.
>    Zero unsourced rows allowed in PLATFORM/SENSOR.
> 3) IMU sensitivity grades = same SK8 + only IMU swapped; tactical marked hypothetical.
> 4) Rerun v1 Dryden calibration only; report change. v2 test seeds 93201-93400.
> Write analysis/platform_consolidation.md. Do not start v2 runs.

**Update (2026-10-30, `analysis/pre_v2_check.md`, criterion v2 amendment 2):**
- heading noise main 1° (DESIGN, set {0.115, 1, 3}°);
- gyro drift levels WORST (main) and LOWER (sensitivity); there is no sourced NOMINAL
  level;
- MS5611 is SENSOR.

**Runs:**
- the 150 v1 Dryden calibration flights (step 4);
- one sanity flight pair on a development seed (Section 6);
- tests and checks.

**No v2 run.** The v2 runs that were in progress under the old setup were stopped:
- 46 calibration flights had been run and none evaluated;
- they are kept aside in `results/superseded/esc2_pre_consolidation/`.

## 1. MIL-F-8785C scale length (fixed)

**The error:** the formulas L_u = h/(0.177 + 0.000823 h)^1.2 and
σ_w/σ_u = (0.177 + 0.000823 h)^0.4 take h in feet. Three places passed metres.

**The fix:**
- `wind/mil_low_altitude.m` does the conversion. Its constants are in `p.wind.mil`
  (`config/params_default.m`, SOURCE-tagged).
- It is now used by:
  - `experiments/wpn/wpn_simulate.m`;
  - `config/p3_wind_case.m`, which takes the constants as `p3.wind.mil`;
  - `analysis/bnd_params.m`.
- `params_default` was already correct: L_u = 116.1 m at 20 m.

| at 20 m | before | after |
|---|---|---|
| L_u = L_v (WP-N, P3D) | 143.6 m | **116.1 m** |
| σ_w/σ_u (P3D, WP1 bounds) | 0.518 | **0.556** |
| E0 gust τ at 7 m/s (WP-N, escape) | 20.5 s | **16.6 s** |

**Tests:**
- `tests/test_wind_mil.m` checks L_u = 116.1 m and σ_w/σ_u = 0.556 at 20 m, and that
  `params_default`, P3D, WP1 and the WP-N simulator all use them.
- `tests/test_p3d_step1.m` now checks against the shared function.
- Passing: test_params_default, test_p3d_step1, test_bnd, test_wpn and test_wind_mil
  (Octave); `check_phase0` PASS; `check_p3d_step1` PASS (C1, C2 PSD, C3).

**Erratum:** in `analysis/wpn_diagnostic.md`. WP-N is not rerun, nor are P3D Step 1
results or WP1 bounds, apart from the check above.

## 2. Reclassified parameters

Details: `analysis/platform_params.md`, Section 1, 49 rows.

| class | rule | rows |
|---|---|---|
| PLATFORM | SK8 value from CB | 10 |
| SENSOR | ICM-20689 [ICM], IST8310 [IST] or NEO-M8 [UBX] datasheet, or computed from them | 11 |
| DESIGN | choice of the study, with rationale | 28 |

- **No PLATFORM or SENSOR row is unsourced.** For the 2D stack this is enforced in code:
  - `config/sk8_px4_params.m` holds every 2D value with its class;
  - `checks/platform_param_classes.m` requires PLATFORM to cite [CB], SENSOR to cite
    [ICM] / [IST] / [UBX], and DESIGN to give a rationale of at least four words;
  - result: 0 of 56 entries fail;
  - a test is in `tests/test_wpn.m`.
- **One SENSOR row needs your confirmation.** The barometer (row 45, MS5611) is the fourth
  Pixhawk 4 sensor, outside the three datasheets you named. The 2D stack does not read it;
  only P3D does.

**Replaced values.** `experiments/wpn/wpn_sk8px4.m` applies them, truth and E0 together:

| quantity | before | after | source |
|---|---|---|---|
| G1 gyro in-run bias | Gauss–Markov 0.002449 °/s, τ 100 s ([RU], MPU-6050 Allan proxy) | none: the bias is the turn-on tolerance ±5 °/s plus the ZRO temperature drift ±0.05 °/s/°C × dT (dT 0 → 2 °C over the outage) | [ICM] Table 1 |
| E0 gyro-bias random walk | 6.0e-6 rad/s/√s (from the proxy) | 9.2e-5 rad/s/√s (from the [ICM] drift ramp, as Phase 2) | [ICM] |
| GNSS per-axis error | 1.5 m Gauss–Markov + 0.5 m white (total 1.58 m), τ 60 s (PLAN.md) | 2.12 m total, from the 2.5 m CEP; split DESIGN: 2.03 m Gauss–Markov + 0.64 m white, τ 60 s | [UBX] Table 1 |
| heading noise | 0.5° (PLAN.md) | 0.115°: 0.3 µT/LSB quantization (0.3/√12 µT) over the 43.3 µT horizontal field | [IST] Sec. 4.4 |

**Unchanged:**
- airframe and drag (SK8, CB);
- accelerometer (already ICM-20689);
- rates (CB);
- wind.

**Scope:** `config/params_default.m` and the Phase 0–2 / WP-R … WP-N code keep their old
values, so that earlier results reproduce. The consolidated values apply where
`wpn_sk8px4` is called; today that is only the v2 runner, `experiments/wpn/esc2_run.m`.

**Flags on the new sensor values:**
- **Heading noise.** The [IST] datasheet gives no noise density, so 0.115° is quantization
  only. Real heading errors are dominated by installation and motor-current interference,
  which the 2D stack sets to zero (DESIGN, row 44). P3D models them.
- **Gyro drift.** ±0.05 °/s/°C is the datasheet min/max bound ("derived from
  characterization", note 1). The truth draws it uniformly within the bound. That
  uniform draw is a DESIGN choice, and it is conservative (Section 6).

## 3. IMU sensitivity grades: SK8 + Pixhawk 4 GNSS / magnetometer; only the IMU swapped

| grade | IMU | values | status |
|---|---|---|---|
| **G1** current | ICM-20689 | [ICM] Tables 1–2, with the temperature drift above | Pixhawk 4 |
| **I** industrial | ADIS16448 | gyro BI 14.5 °/h, ARW 0.66 °/√h, bias repeatability 0.5 °/s; accelerometer BI 250 µg [ADIS]. Gaps (accelerometer noise, turn-on, τ) borrowed from RotorS, flagged | sensitivity grade |
| **T** tactical | STIM300 | gyro BI 0.3 °/h, ARW 0.15 °/√h; accelerometer BI 0.04 mg, VRW 0.07 m/s/√h [STIM]. τ from RotorS; turn-on biases as filter states with the ICM prior | **hypothetical**: no SK8 flies one, and its gaps are not sourced |

- `wpn_level` changes only `p.imu.*`, the E0 IMU noise and bias terms, and the truth IMU
  model. A test checks that the airframe, drag, wind, GNSS and magnetometer are the same
  after the swap.
- **v1 grade G0** (RotorS ADIS16448 defaults) is kept only to reproduce escape v1.
- The mass and power of each IMU are in `analysis/platform_params.md`, Section 5. The
  STIM300 is 55 g, small against the 7.9 kg SK8.

## 4. Rerun of the v1 Dryden calibration (L_u fixed)

**What changed:**
- 150 flights: 3 grades × seeds 93001–93050, main drag case.
- Same v1 setup and seeds; only L_u changes (116.1 m instead of 143.6 m, truth Dryden
  and E0).
- The new files are `results/esc_cal_*`; the old ones are in
  `results/superseded/esc_v1_Lbug/`.

**What did not change:**
- The v1 MoTUS test flights were **not** rerun, as requested. Their measured-wind truth
  is unaffected; their E0 still has the 20.5 s gust τ.
- So the new margins are applied to the old test flights.

| grade | W | T_true median (cal) | seeds whose T_true changed | T_chi2 median | χ² coverage on Dryden | q | conformal coverage on MoTUS test, main / D− / D+ |
|---|---|---|---|---|---|---|---|
| G1 | 20 m | 29 → 29 s | 21 of 50 (mean 1.0 s) | 18 → 18 | 98 → 98 % | −1 → −1 | 96 / 94 / 94 % (unchanged) |
| G1 | 50 m | 48 → **46** s | 24 (1.8 s) | 34 → 34 | 98 → **96** % | −2 → −2 | 88 / 88 / 88 % (unchanged) |
| G0 | 20 m | 20 → 20 | 10 (0.4 s) | 12 → 12 | 100 → 100 % | −2 → −2 | 76 / 76 / 84 % (unchanged) |
| G0 | 50 m | 34 → 34 | 11 (0.5 s) | 22 → 22 | 96 → 96 % | −2 → −2 | 74 / 74 / 76 % (unchanged) |
| T | 20 m | 54 → 54 | 32 (1.6 s) | 26 → 26 | 98 → 98 % | **−7 → −5** | 80 / 82 / 84 → **86 / 86 / 88 %** |
| T | 50 m | 86 → **82** | 41 (3.2 s) | 53 → 53 | 98 → 98 % | **−6 → −5** | 82 / 80 / 86 → **84 / 80 / 88 %** |

**Change:**
- The shorter scale length (faster gust decorrelation) changes T_true on 20–82 % of the
  calibration seeds by 0.4–3.2 s on average. T_chi2 changes on at most 4 seeds.
- G1 and G0 keep their margins.
- The tactical margin shrinks by 1–2 s, so its conformal coverage on measured wind rises
  by 0–6 points. It stays below 90 %.
- **The v1 verdict is unchanged: FAIL.**
  - G1 χ² coverage is 88 % at W = 50 m.
  - G1 conformal coverage is 88 % in every 50 m cell.
  - The Dryden margin is still negative for every grade.
- `results/esc_summary.md` is regenerated. `analysis/escape_feasibility.md` keeps the
  original numbers; this table is its update.

## 5. Escape v2: state

- `analysis/criterion_escape_v2.md`, **amendment 1**, was committed before any v2 result:
  - test seeds **93201–93400**;
  - the consolidated platform of Section 2;
  - grades as in Section 3;
  - the L_u fix.

  These seeds have never been flown. Calibration seeds 94001–94200 will be rerun with
  the new setup.
- `experiments/wpn/esc2_run.m` applies `wpn_sk8px4`, then the grade.
- **Not started.** At about 90 s per flight, 2600 flights on 4 workers take about 16 h
  (`sh experiments/wpn/esc2_jobs.sh 1..4`).

## 6. Sanity flight: what the datasheet gyro drift does

This is one development seed, 92101: Dryden wind, t_loss = 455 s, N2 with the step 0 fix.
It is not a v2 seed, and nothing was tuned on it.

| G1 | wind error at t_loss | error at 30 / 60 / 120 s | r95 at 120 s |
|---|---|---|---|
| v1 (MPU-6050 Allan proxy, PLAN.md GNSS / magnetometer) | 0.81 m/s | 9.8 / 15.0 / 41.8 m | 155 m |
| consolidated (Pixhawk 4 datasheets) | 0.78 m/s | **30.3 / 56.2 / 146.5 m** | 208 m |

- **This one flight shows about 3.5 times the navigation error.** The ICM-20689 ZRO
  temperature drift (here 0.12 °/s at the end of the outage) is about 50 times the
  Allan-proxy bias. The pre-loss wind convergence is unchanged.
- Expect much shorter escape times for G1 in v2. The efficiency rule (median
  T_M/T_true ≥ 0.80) is set relative to T_true, so it still applies.
- **The remaining modelling choice is yours.** The drift is the datasheet bound, drawn
  uniformly, with dT = 2 °C over 120 s. Both are DESIGN choices (rows 34–35):
  - The datasheet gives no typical value, only ±0.05 °/s/°C.
  - A Pixhawk 4 also applies its own temperature calibration, which this model does not
    include.

## 7. Remaining holes

1. **DESIGN rows without an external source** (28): the controller, tilt limit, yaw
   manoeuvre, wind direction / σ_u / altitude, the GNSS error split, the site magnetic
   field and the J geometry. They are now labelled with a rationale, not sourced.
2. **Heading noise** is quantization-only (a lower bound).
3. **Gyro drift** is a worst-case bound drawn uniformly (Section 6).
4. **I and T grades** still borrow RotorS values for their gaps; T is hypothetical.
5. **Not rerun:** WP-N, P3D Step 1 results and WP1 bounds still carry the L_u /
   σ_w error (erratum notes). The v1 MoTUS test flights carry the old E0 gust τ.
6. **Octave vs MATLAB:** different random draws (`rand_stream`); the MATLAB run is yours.
