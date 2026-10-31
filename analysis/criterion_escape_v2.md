# Escape-time v2: criterion

Committed before any v2 result. Changing anything below needs a new, separately committed
criterion.

## User request (2026-10-29, verbatim)

> Escape-time v2. New hypothesis (stated after v1 results; disclose in criterion).
> Commit analysis/criterion_escape_v2.md first. Test data must be NEW: seeds 93101-93300,
> MoTUS days not used in v1 (or anemometers 1-6), never seen before.
> Pass = method M has coverage >= 90% (CP lower bound >= 85%) AND median T_M/T_true
>        >= 0.80 (chi2 is 0.55-0.70), current IMU, W in {20,50} m, all 3 drag cases.
> Methods: M0 chi2 (baseline); M1 multiplicative split-conformal on T_true/T_chi2,
> calibrated leave-one-day-out on measured wind only; M2 M1 + online update after each
> exit (GPS regained). N = 200 per cell.
> Also: IMU grades rebuilt from datasheets (cite values); (C) check: escape time with vs
> without take-off sweeps. 2D first. Write analysis/escape_v2.md.

## Disclosure

**The hypothesis was formed after the v1 results** (`analysis/escape_feasibility.md`): a
multiplicative conformal margin, calibrated on measured wind only and left out by day,
restores 90 % coverage while keeping T_M ≥ 0.8 T_true. The v1 data are not used as test
data:
- the v1 MoTUS days (2018-11-15, 11-25, 12-20) enter only as calibration days;
- the v1 seeds are not reused.

## Data

**Test** (never used before):
- seeds **93101–93300** (N = 200 per cell);
- MoTUS anemometer anem7, the **11 days not used in v1**: 2018-11-01, 11-05, 11-08,
  11-10, 11-20, 11-28, 12-03, 12-06, 12-10, 12-14, 12-27;
- MoTUS, EPFL, Zenodo doi:10.5281/zenodo.1033386, CC BY 4.0, converted by
  `experiments/wpn/wpn_motus_convert.py`;
- each seed picks a 722 s segment, uniform over all valid starts of the 11 files, from
  its stream (as WP-N diagnostic). Its day is recorded.

**Calibration** (measured wind only):
- seeds **94001–94200** (N = 200);
- all 14 measured days (the 11 test days and the 3 v1 days), main drag case;
- **leave one day out:** a test flight on day d uses only calibration flights on days
  other than d;
- the same calibration serves all three test drag cases, since the drag error is unknown
  in operation.

**Unchanged from v1:**
- vehicle, path and the step 0 E0 fix (two take-off sweep cycles; k_d as a consider
  state);
- method N2, t_loss ~ U[120, 600] s, the 1 Hz logs and P_k;
- drag cases main / D− / D+;
- W ∈ {20, 50} m;
- T_true and T_chi2 as in `analysis/criterion_escape.md`: censored T_true = 121 s,
  T_chi2 capped at 120 s.

## Methods

- **M0: χ²**, T_M0 = T_chi2.
- **M1: multiplicative split conformal.**
  - Score r = T_true / max(T_chi2, 1). A censored T_true gives a lower bound, so the
    margin is conservative.
  - For a test flight on day d, take the n_d calibration scores from days ≠ d.
    q = the k-th smallest, with k = ⌊α(n_d + 1)⌋ and α = 0.10; q = 0 if k < 1.
  - T_M1 = min(120, q · T_chi2).
- **M2: M1 with online update.** The test flights are processed in seed order. Flight i
  uses the M1 calibration scores plus the scores of every earlier test flight j < i (any
  day): its exit is observed once GNSS returns.

## Metrics, per cell (IMU grade × drag case × W)

- **Coverage:** P(T_true ≥ T_M) over the 200 test seeds (censored T_true counts as ≥),
  with the Clopper–Pearson 95 % interval.
- **Efficiency:** the median over seeds of T_M / T_true, using T_true = 121 when censored.
- Also reported: medians of T_true and T_M, the margins q, and coverage per test day.

## Pass rule (fixed now)

A method M ∈ {M1, M2} **passes** if, for the current IMU (G1), in **all 6 cells**
(W ∈ {20, 50} m × main / D− / D+):
- coverage ≥ 90 %;
- the CP lower bound ≥ 85 %;
- median T_M / T_true ≥ 0.80.

**v2 passes if M1 or M2 passes.** M0 is the baseline and is reported with the same
quantities.

## IMU grades (rebuilt from datasheets; cited per value)

| grade | value | source |
|---|---|---|
| **current: ICM-20689** (G1) | gyro noise 0.006 °/s/√Hz; ZRO tolerance ±5 °/s; ZRO tempco ±0.05 °/s/°C; scale ±2 %; cross-axis ±2 % | ICM-20689 DS-000114 rev 2.2, Table 1 |
| | accelerometer noise 150 µg/√Hz; zero-g tolerance ±80 mg; tempco ±0.75 mg/°C; sensitivity ±2 %; cross-axis ±2 % | ICM Table 2 |
| | gyro in-run bias: **not in the datasheet**. Gauss–Markov 0.002449 °/s, τ 100 s | **proxy:** Rudyk et al. 2020, MPU-6050 Allan deviation (as v1) |
| **industrial: ADIS16448** | gyro in-run bias stability 14.5 °/h; ARW 0.66 °/√h; noise density 0.0135 °/s/√Hz; bias repeatability 0.5 °/s (used as the turn-on 1σ); accelerometer in-run bias stability 250 µg | ADIS16448 Rev. H parametric table, as reproduced by radiolocman.com (the analog.com PDF returned 503 to this session) |
| | accelerometer white noise, accelerometer turn-on bias (20 mg 1σ), bias correlation times (gyro 1000 s, accelerometer 300 s): **not available from the datasheet here** | **borrowed:** RotorS ADIS16448 defaults [RS] |
| **tactical: STIM300** | gyro ARW 0.15 °/√h; bias instability 0.3 °/h; accelerometer VRW 0.07 m/s/√h; bias instability 0.04 mg | NovAtel "OEM-IMU-STIM300 sensor specifications" (values from Safran); the Safran PDF served a bot-check page and was not used |
| | correlation times and turn-on biases: not given | **borrowed:** correlation times [RS]; turn-on biases with the ICM tolerance std (filter states with a broad prior), as v1 |

**Conventions:**
- An in-run bias stability is used as the stationary Gauss–Markov std (as G1).
- An ARW or VRW is used as the white noise density: X °/√h → X/60 °/s/√Hz.
- ADIS16448 and STIM300 have no scale / cross-axis or thermal model (none sourced).
- The industrial grade replaces v1's G0, which took every value from the RotorS defaults.

## (C) check: take-off sweeps

- Current IMU, main drag case, test seeds 93101–93300 and the same test days.
- N2 **without** the two take-off sweep cycles; k_d is still a consider state.
- Reported against the run with sweeps:
  - median T_true and T_chi2;
  - coverage of M0;
  - |ŵ − w_true| at t_loss;
  - the share of seeds more than 50 m behind the path at t_loss.
- It decides nothing.

## Order and scale

1. Current IMU first: calibration (200), test (3 × 200), and (C) (200).
2. Then industrial and tactical (2 × (200 + 600)).

N = 200 per cell, as requested. Runs in GNU Octave. No tag; the MATLAB run is the user's.
Octave and MATLAB draw different random numbers (`rand_stream`), so MATLAB reruns give
other realizations of the same seeds.

## Not changed

v1 and WP-N, with their criteria and results.

## Amendment 1 (2026-10-29, before any v2 result)

User decision (verbatim excerpt):

> Platform consolidation (decision: keep SK8/CB, no switch to Iris). […]
> 3) IMU sensitivity grades = same SK8 + only IMU swapped; tactical marked hypothetical.
> 4) […] v2 test seeds 93201-93400. […] Do not start v2 runs.

**State when amended:**
- 46 calibration flights (seeds 94001–94046, current IMU, main case) had been run with the
  setup above.
- They were never evaluated. No escape time, coverage or margin was computed, and no test
  seed was flown.
- They are set aside in `results/superseded/esc2_pre_consolidation/` and not used.
- Seeds 93101–93102 were flown once on a Dryden check flight (`analysis/platform_params.md`,
  Section 6). The new test seeds have never been flown.

**Changes (everything else above stands):**
1. **Test seeds: 93201–93400** (N = 200), replacing 93101–93300. Calibration seeds stay
   94001–94200; they are rerun with the new setup.
2. **Platform.** SK8 (CB) with the Pixhawk 4 sensor values of `config/sk8_px4_params.m`,
   applied by `experiments/wpn/wpn_sk8px4.m` (truth and E0 together):
   - GNSS: NEO-M8 2.5 m CEP → 2.12 m per axis. Split into Gauss–Markov 2.03 m with
     τ = 60 s, and white 0.64 m. The split is a DESIGN choice.
   - Magnetometer: IST8310 quantization, 0.3 µT/√12, over a 43.3 µT horizontal field
     → 0.115° heading noise.
   - Current IMU G1, gyro bias: the MPU-6050 Allan proxy is removed. The truth bias is
     the ICM-20689 turn-on tolerance plus its ZRO temperature drift (±0.05 °/s/°C × dT,
     dT = 2 °C over the outage). E0's gyro-bias random walk covers that drift.
3. **IMU grades** swap the IMU only; GNSS, magnetometer, airframe and wind stay as in 2:
   - G1: ICM-20689;
   - I: ADIS16448, with the gaps borrowed from RotorS as above;
   - T: STIM300, **hypothetical** (no SK8 flies one; its correlation times and turn-on
     biases are not sourced).
4. **Wind model.** The MIL-F-8785C scale length is evaluated in feet (erratum,
   `analysis/platform_consolidation.md`). For v2 this changes E0's nominal gust τ only:
   16.6 s at 7 m/s instead of 20.5 s.

The pass rule, methods, metrics, days and N are unchanged. The amended setup is the one
`experiments/wpn/esc2_run.m` runs.

## Amendment 2 (2026-10-30, before any v2 run)

User request (verbatim excerpt):

> 1) Gyro thermal drift: two committed levels in criterion amendment 2 BEFORE any v2 run:
>    NOMINAL = ICM-20689 in-run bias from a published Allan-variance measurement, or
>    residual after PX4 thermal calibration, with source; WORST = datasheet ±0.05 deg/s/degC
>    with a sourced dT rate. If no source for NOMINAL: say so, use WORST as main.
>    Pass rule applies to NOMINAL; WORST reported as sensitivity.
> 2) MS5611 confirmed SENSOR (Pixhawk 4 baro).
> 3) Heading noise: find sourced multirotor in-flight heading error; else DESIGN with
>    sensitivity {0.115, 1, 3} deg; justify main value.

**State:** no v2 flight has been run under amendment 1. Nothing is evaluated.

### 1. Gyro temperature drift (current IMU G1)

**NOMINAL: no source.** The search of 2026-10-30 found none of these:
- a published Allan-variance measurement of the ICM-20689;
- a published residual after PX4 thermal calibration (the PX4 docs describe the method
  only).

There is therefore **no NOMINAL level**. As instructed, **WORST is the main level, and
the pass rule applies to WORST.**

| level | truth gyro drift | role |
|---|---|---|
| **WORST** (main) | ICM-20689 ZRO variation, uniform within ±0.05 °/s/°C [ICM Table 1], × dT, dT from 0 at t_loss to 2 °C at t_loss + 120 s | pass rule |
| **LOWER** (sensitivity) | no gyro temperature drift: turn-on tolerance only, estimated with GNSS before the loss | reported; an optimistic bound, not a nominal level |

**dT rate: no source.**
- No published in-flight IMU temperature rate was found.
- The rate stays the user's value: 2 °C over the 120 s outage, 1 °C/min (2026-10-13),
  marked DESIGN.
- The only published magnitude is a quadricopter IMU "between +30° C. and +60° C during a
  same use" (Parrot Drones, US 10,191,080 B2). It gives no time scale, so it bounds the
  swing but not the rate.

**E0** is the same for both levels. Its gyro-bias random walk covers the WORST drift ramp;
the filter does not know the level.

### 2. Barometer

MS5611 is SENSOR ([MS]). The 2D stack does not read it.

### 3. Heading noise

**No sourced multirotor in-flight heading error was found.**
- The closest measurement is Silic & Mohseni, IEEE Sensors J. 2019,
  doi:10.1109/JSEN.2019.2945201. It is a fixed-wing delta UAV with an MPU-9250, tested on
  the bench, not in flight.
- Its maximum current-induced yaw error is 17.2–18.6° uncorrected and 1.3–3.7° corrected
  (Table III).
- After static calibration the heading is within 2.6° (Table I).

The heading noise is therefore **DESIGN**, with the set **{0.115, 1, 3}°**.

**Main value: 1°.**
- 0.115° is only the IST8310 quantization, a floor.
- The calibrated and current-corrected errors measured above are maxima of 1.3–3.7°. The
  typical (1σ) level they imply is about 1°.
- 3° is the stress case.

E0 uses the same value as the truth.

### 4. Runs added

Sensitivity runs: G1, main drag case, test seeds 93201–93400, one variant each:
- drift LOWER;
- heading 0.115°;
- heading 3°.

Rules for these runs:
- They use the main calibration (WORST, 1°): in operation the calibration does not know
  the level.
- They are reported with M0, M1 and M2. They do not enter the pass rule.

The pass rule is unchanged otherwise. It applies to the main setup: WORST drift, heading
1°.

## Amendment 3 (2026-10-30, before any v2 run): gyro drift from take-off

User request (verbatim excerpt):

> Stage 0. Implement amendment 3 truth model: gyro thermal bias drifts from take-off,
> DESIGN rate 2 degC/120 s x ±0.05 deg/s/degC, saturating Gauss-Markov (justify params).

**Reason:**
- The amendment-2 WORST ramp started at t_loss, but E0's gyro-bias random walk ran
  through the whole flight.
- This mismatch halved T_true on development seeds (`analysis/pre_v2_check.md`, option c).
- With the drift starting at take-off, truth and E0 agree.

### Truth: current IMU G1, level WORST (main)

Per axis, on top of the turn-on bias, a first-order Gauss–Markov bias b(t):
- b(0) = 0 at take-off (t = 0);
- db = −b/τ dt + q dW;
- driven by the flight's existing noise sequence, so it is independent of t_loss.

The amendment-2 ramp after t_loss (tempco × dT) is removed.

Std: σ(t) = σ∞ √(1 − e^(−2t/τ)).

| parameter | value | class | justification |
|---|---|---|---|
| tempco std | 0.05/√3 = 0.0289 °/s/°C | SENSOR | [ICM] Table 1 ZRO variation ±0.05 °/s/°C, uniform (the std of the amendment-2 draw) |
| σ∞ (saturation) | 0.0289 × 30 °C = **0.866 °/s** | DESIGN | the bias cannot exceed what the full in-use temperature swing produces. [PAR] gives that swing as 30 °C ("between +30° C. and +60° C during a same use") |
| σ(120 s) | 0.0289 × 2 °C = **0.0577 °/s** | DESIGN | the rate 2 °C per 120 s (user 2026-10-13), × the tempco std |
| τ | −240 s / ln(1 − (0.0577/0.866)²) = **53 880 s (15.0 h)** | DESIGN (computed) | the τ for which a Gauss–Markov process with σ∞ reaches σ(120 s) |

**Consequences:**
- σ(t) = 0.029, 0.041, 0.058, 0.129 and 0.141 °/s at t = 30, 60, 120, 600 and 720 s.
- Within a flight the process is close to a random walk (σ ∝ √t). It saturates only on
  the scale of hours, bounded by the 30 °C swing.
- The amendment-2 ramp grew linearly and faster: 0.35 °/s if continued to 720 s.

**E0:** its gyro-bias random walk, q = √(2σ∞²/τ) = 9.21e-5 rad/s/√s, is the Gauss–Markov
driving intensity. It equals the amendment-2 E0 value (9.2e-5) to three digits, so E0 is
unchanged.

**Level LOWER** (sensitivity): no drift, unchanged. **The I and T grades** keep their own
Gauss–Markov biases.

**Code:** `w.g1.bg_gm_zero_start`. With it absent, the truth is bit-identical to the
previous code.

## Final criterion (stage 5, 2026-10-31; frozen before any test run)

**This section supersedes the pass rule, methods, data and cells above.** The amendments
above remain as the record. User request (stage 5, verbatim excerpt):

> T5.5 write and freeze analysis/criterion_escape_v2.md (final):
>      PASS(B) = M1 or M2 coverage >= 90% (CP lower >= 85%) on test, AND median T/T_true
>      >= 1.10 x that of BOTH M0b and M0c at their coverage >= 90% setting.
>      Also report (C): T_true with vs without take-off sweeps.

### Estimators (frozen)

| estimator | definition |
|---|---|
| **E0-std** | git commit 87b4e69 (`experiments/wpn/wpn_e0_std.m`; tag `e0-std` created locally, push refused). The stage 1 E0 plus Schmidt consider states for the accelerometer and gyro x / y scale and cross-axis; method N2 with the step 0 fix (two take-off sweep cycles, k_d held). E0-std is in the loop |
| **FEJ** | the first-estimate-Jacobian copy of E0-std, `estimator/wps_ekf_step_fej.m` (commit 133a3e9). It runs as a shadow filter on the same sensor data |

### Truth and platform (unchanged from stages 0–5)

- SK8 (CB) with the Pixhawk 4 sensor values (`config/sk8_px4_params.m`).
- G1 = ICM-20689. The main gyro drift is WORST: the Gauss–Markov drift from take-off
  (amendment 3), dT = 2 °C / 120 s.
- Heading noise 1°.
- t_loss ~ U[120, 600] s; 120 s outage; method N2.

### Data

| set | seeds | MoTUS days | cells |
|---|---|---|---|
| **calibration** | 94001–94200 (N = 200) | the three v1 days 2018-11-15, 11-25, 12-20 | main configuration and main drag case only |
| **test** | **93201–93400** (N = 200 per cell) | the six days of `analysis/staged/stage5_test_days.md` (commit 069bf6c): 2018-11-01, 11-08, 11-28, 12-03, 12-06, 12-27 | below |

Each test seed picks a 722 s segment, uniform over the valid starts of the six files.
The development seeds 92101–92150 are not used for calibration or test.

### Escape times (as `analysis/criterion_escape.md`)

- T_true = the first τ with |p − p̂| > W/2 (censored: 121).
- T_chi2(k) = the first τ with √(5.991 k λ_max(P_k)) > W/2 (none: 120).
- For FEJ, T_true and P are the FEJ filter's own.

### Methods

| method | definition |
|---|---|
| **M0a** | χ² from E0-std (k = 1) |
| **M0b** | E0-std's P inflated by one scalar k. **Coverage setting:** the smallest k on the grid exp(linspace(ln 0.25, ln 1000, 600)) with calibration coverage ≥ 90 %, per W. Also reported: k = the calibration mean position NEES / 2 |
| **M0c** | FEJ's P inflated by one scalar k: the coverage setting as for M0b, on the FEJ calibration flights. Also reported: k = 1 |
| **M1** | multiplicative split conformal. The scores are T_true/max(T_chi2, 1) of the 200 calibration flights, per W. q = the ⌊α(n + 1)⌋-th smallest, α = 0.10; T_M1 = min(120, q T_chi2). The test days are not calibration days, so there is no leave-one-day-out at test time; it was used in development (stage 5) |
| **M2** | M1 plus the score of every earlier test flight of the same cell, in seed order (its exit is observed once GNSS returns) |

### Cells

| cells | composition | role |
|---|---|---|
| **pass cells (6)** | W ∈ {20, 50} m × drag case {main (D2 drawn per seed), D− (u = −1), D+ (u = +1)}; drift WORST, heading 1°, dT 2 | carry the rule |
| **reported, not in the rule** | main drag case, one change each: drift LOWER; heading 0.115° / 3°; dT 1 / 4 °C per 120 s (truth only, E0 frozen) | sensitivity; same calibration |

### Pass rule

**PASS(B)** if, for M = M1 or M = M2, in **every** pass cell:
1. coverage P(T_true ≥ T_M) ≥ 90 % on the test flights, **and**
2. its Clopper–Pearson 95 % lower bound ≥ 85 %, **and**
3. median(T_M/T_true) ≥ 1.10 × median(T_M0b/T_true) **and** ≥ 1.10 × median(T_M0c/T_true),
   with M0b and M0c at their coverage setting and each against its own T_true.

### Also reported (decides nothing)

- M0a, M0b (NEES k), M0c (k = 1).
- Coverage per test day.
- The sensitivity cells.
- **(C)** median T_true with and without the take-off sweeps: the main cell flown again on
  the test seeds without the sweeps.

### Runs and order

Calibration (200), test pass cells (3 × 200), sensitivity (5 × 200), (C) (200).

The development estimate of the runtime is in `analysis/staged/stage5.md`. Octave, as
before; MATLAB draws other random numbers.
