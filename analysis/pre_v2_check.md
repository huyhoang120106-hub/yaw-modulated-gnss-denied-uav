# Pre-v2 check: gyro drift levels, barometer, heading noise, smoke test

User request, 2026-10-30 (verbatim):

> Pre-v2 fixes (no v2 test seeds used).
> 1) Gyro thermal drift: two committed levels in criterion amendment 2 BEFORE any v2 run:
>    NOMINAL = ICM-20689 in-run bias from a published Allan-variance measurement, or
>    residual after PX4 thermal calibration, with source; WORST = datasheet ±0.05 deg/s/degC
>    with a sourced dT rate. If no source for NOMINAL: say so, use WORST as main.
>    Pass rule applies to NOMINAL; WORST reported as sensitivity.
> 2) MS5611 confirmed SENSOR (Pixhawk 4 baro).
> 3) Heading noise: find sourced multirotor in-flight heading error; else DESIGN with
>    sensitivity {0.115, 1, 3} deg; justify main value.
> 4) Smoke test: dev seeds 92101-92110, MoTUS wind, G1, both drift levels, W {20,50}:
>    report T_true median, censored count, T_chi2/T_true. Write analysis/pre_v2_check.md.
> Do not launch esc2_jobs.sh.

**Data and code:**
- Criterion amendment 2 (`analysis/criterion_escape_v2.md`) was committed before the
  smoke test and before any v2 run.
- **No v2 test seed (93201–93400) and no v2 test day was used.** `esc2_jobs.sh` was not
  launched.
- Octave 8.4. Results: `results/pre_v2_smoke*.mat` (not in git).

## 1. Gyro temperature drift

**NOMINAL: no source found.** The searches covered:
- an Allan-variance measurement of the ICM-20689: none found, in datasheets, papers,
  dataset calibrations or the PX4 forum;
- a residual after PX4 thermal calibration: the PX4 thermal-calibration docs describe the
  polynomial method, not a residual.

So, as instructed, **WORST is the main level and carries the pass rule**:
- WORST is the ICM-20689 ZRO variation, uniform within ±0.05 °/s/°C [ICM Table 1], times
  dT.
- **LOWER** (no gyro temperature drift) is a sensitivity. It is an optimistic bound, not a
  nominal level.

**dT rate: no source found.**
- Nothing published gives an in-flight IMU temperature rate.
- The ArduPilot IMU temperature-calibration page gives only procedure thresholds (at least
  10 °C range, a 0.5 °C per 10 min stop rule, heater target 45 °C).
- Parrot Drones US 10,191,080 B2 says a quadricopter IMU varies "between +30° C. and +60°
  C during a same use", with no time scale.
- dT therefore stays 2 °C over the 120 s outage (1 °C/min, user 2026-10-13), as DESIGN.
  The Parrot range bounds the swing of a whole flight at 30 °C.

**E0** is the same for both levels. Its gyro-bias random walk, 9.2e-5 rad/s/√s, covers the
WORST drift ramp.

## 2. Barometer

MS5611 is SENSOR ([MS] 1.2 Pa at OSR 4096), confirmed. Its 20 Hz rate is DESIGN (PLAN.md).
The 2D stack does not read the barometer. The checker now accepts [MS]: 0 of 61 entries
fail.

## 3. Heading noise

**No sourced multirotor in-flight heading error was found.**
- The closest measurement is Silic & Mohseni, IEEE Sensors J. 2019,
  doi:10.1109/JSEN.2019.2945201. It is a fixed-wing delta UAV with an MPU-9250, tested on
  the bench.
- Maximum current-induced yaw error (Table III): 18.6 / 17.2 / 18.5° uncorrected and
  3.7 / 1.3 / 2.8° corrected, for pan, ramp and step.
- Static calibrated heading (Table I): within 2.6°.

The heading noise is therefore **DESIGN, with the set {0.115, 1, 3}°**.

**Main value: 1°.**
- 0.115° is the IST8310 quantization floor.
- The corrected errors above are *maxima* of 1.3–3.7°, which implies a 1σ of about 1°.
- 3° is the stress case.

The v2 sensitivity runs (amendment 2) are: heading 0.115° and 3°, and drift LOWER. They
use the G1 main drag case and the main calibration.

**Limit:** in the 2D stack the heading noise is white at 200 Hz. A real heading error is
mostly slow (iron, current), so the white model understates its effect. The smoke test
below shows no sensitivity between 0.5° and 1°.

## 4. Smoke test

**Setup:**
- Development seeds 92101–92110 (the WP-N / v1 test seeds).
- MoTUS wind of the three v1 days (2018-12-20, 11-15, 11-25). In v2 these are
  calibration-only days, not test days.
- G1 on the consolidated platform (heading 1°), main drag case (drawn per seed), N2 with
  the step 0 fix.
- 10 flights per level.

| drift | W | N | T_true median | censored | T_chi2 median | median T_chi2/T_true | χ² coverage |
|---|---|---|---|---|---|---|---|
| **WORST** (main) | 20 m | 10 | 13 s | 0 | 10 s | 0.77 | 80 % |
| **WORST** (main) | 50 m | 10 | 26 s | 0 | 20 s | 0.80 | 70 % |
| LOWER | 20 m | 10 | 13 s | 0 | 10 s | 0.77 | 80 % |
| LOWER | 50 m | 10 | 26 s | 0 | 20 s | 0.80 | 70 % |

**The two drift levels give identical escape times.**
- The drift is a ramp from 0 at t_loss: at 26 s it has reached about 22 % of its
  end-of-outage value. That is too little to move the first W/2 crossing by a second.
- The levels do separate later, in either direction, by up to a factor of 2 per seed. For
  example, the error at 60 / 120 s is:
  - seed 92103: 136 / 340 m (WORST) against 97 / 343 m (LOWER);
  - seed 92105: 14 / 127 m against 27 / 151 m.
- The drift level therefore matters for long outages and wide corridors, not for these
  escape times.

### Why T_true is half of v1: one-factor ablation (same 10 seeds, WORST)

| setup | T_true median 20 / 50 m | T_chi2 median 20 / 50 m | median T_chi2/T_true 20 / 50 m | χ² coverage 20 / 50 m |
|---|---|---|---|---|
| consolidated (main) | 13 / 26 s | 10 / 20 s | 0.77 / 0.80 | 80 / 70 % |
| … heading 0.5° (PLAN.md) | 13 / 26 | 10 / 20 | 0.77 / 0.80 | 80 / 70 % |
| … GNSS of PLAN.md | 15 / 26 | 11 / 21 | 0.74 / 0.81 | 90 / 90 % |
| … **E0 gyro-bias random walk of v1** (6.0e-6 rad/s/√s) | **23 / 38** | 15 / 31 | 0.65 / 0.82 | 90 / 90 % |
| v1 setup (L_u fixed) | 26 / 45 | 18 / 34 | 0.68 / 0.76 | 100 / 70 % |

**Finding:**
- **The shorter escape time comes from E0's gyro-bias random walk, not from the truth
  drift.**
- In the consolidated setup E0 uses 9.2e-5 rad/s/√s, a random walk sized for the WORST
  drift ramp. It applies throughout the flight, including the GNSS phase. In the truth,
  dT = 0 before t_loss, so the drift exists only after the loss.
- The filter's bias estimate at t_loss is therefore less averaged. The navigation error
  grows faster right after the loss, at either drift level.
- Heading noise (0.5 against 1°) has no effect. The NEO-M8 GNSS changes T_true by at most
  2 s, but the χ² coverage moves from 90 to 70–80 % on these 10 seeds.

**This is a modelling choice inherited from Phase 2** (`params_default`, q.est.q_bg: "covers
the temperature drift, a ramp over the outage"). Options, your decision:
- **(a) keep it.** It is conservative, but E0 is deliberately mistuned before the loss.
- **(b) raise E0's gyro-bias random walk only after GNSS loss is detected.** The filter
  knows t_det (the first missing fix); this matches the truth, where drift starts at
  t_loss. It changes E0 and needs a criterion amendment.
- **(c) let the truth temperature change during the whole flight**, which matches the
  filter. It changes the truth and needs a sourced dT rate, which does not exist (Section
  1).

**Coverage note:** at N = 10, a χ² coverage of 70–90 % says only that the χ² time is not
reliably conservative here. The v2 rule needs N = 200.

## Limits

- 10 development seeds and 3 measured-wind days; no CP intervals at this N.
- WORST uses the datasheet bound, drawn uniformly, with an unsourced dT rate; there is no
  NOMINAL level.
- The heading noise is white (see Section 3).
- Octave; MATLAB draws other random numbers.

## Sources

- [ICM] ICM-20689 DS-000114 rev 2.2.
- [MS] MS5611-01BA03.
- [IST] IST8310.
- Parrot Drones, US 10,191,080 B2, read on Google Patents.
- Silic & Mohseni, IEEE Sensors J. 2019, doi:10.1109/JSEN.2019.2945201.
- ArduPilot docs, "IMU Temperature Calibration".
- PX4 docs, "Thermal Calibration and Compensation".
