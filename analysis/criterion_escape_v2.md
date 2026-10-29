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
