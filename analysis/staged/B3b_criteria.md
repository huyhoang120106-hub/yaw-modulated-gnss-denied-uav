# Stage B3b criteria: E0-3D, PCRB-3D and their consistency (3D, dev)

Committed before any B3b evaluation run (the code was exercised only on a single debugging
flight, seed 92104, not used below).

## What is built

- **Platform** (fix found while building, logged in B3a.md): the 3D parameters now take the
  consolidated SK8 + Pixhawk 4 values of every 2D stage (`p3_sk8px4`: G1 gyro drift 'WORST'
  from take-off, accelerometer thermal ramp from t_loss, heading sensor = yaw + 1° white).
- **E0-3D** (`e3_ekf_step`, 38 error states): the E0-std design in 3D — strapdown attitude
  (quaternion) with gyro bias, z scale and x / y response to the z rate; horizontal body
  specific force from E0's drag model (D2 × (1 + 0.15 u), drag scale consider), vertical from
  the accelerometer z; mean wind + gust (first-order Gauss–Markov, E0's ±20 % mismatched
  statistics from the flight's nominal wind); accelerometer and gyro scale / cross-axis
  consider; GNSS Gauss–Markov error; barometer bias; heading at 200 Hz. Same noise values and
  priors as E0-std; take-off calibration heading sweeps (2 cycles) as E0-std.
- **PCRB-3D** (`a3_model`, `a3_bound`, 35 states): A1b in 3D, mixed law, 3-axis Dryden,
  accelerometer z as the thrust input, heading and barometer measurements.

## Flights

Seeds 92101–92150 (dev; the 3D model is new, so the 2D dev seeds are reused), truth drag T_med
(B2a medians, as B1g), E0-3D in the loop, S0 (straight North 5 m/s after t_loss, 20 m), W ∈
{20, 50} m, horizon 300 s. Wind per seed (draws from the run's second stream):
- **moderate**: one WFIP2 calibration record (`wfip2_cal_moderate.csv`), mean + 3-axis Dryden
  (σ_u from the record, σ_w by the MIL ratio), as the 2D moderate class;
- **light**: one MoTUS calibration/dev day, the measured 20 Hz horizontal series from a random
  start (as the 2D light class) + vertical Dryden with σ_w from the day's σ by the MIL ratio.
Infeasible seeds (mean airspeed > 14.7 m/s) are counted and not flown. 25 seeds per class
(92101–92125).

## Checks

| id | what | pass |
|---|---|---|
| **J** (unit) | E0-3D Jacobians: analytic F (velocity / attitude rows) and H vs central differences at 20 random states | max relative error ≤ 1e-4 |
| **R** (reduction) | PCRB-3D vs the 2D bound (A1b, mixed law) at the same wind parameters (the 25 moderate seeds) | median ratio B3D / B2D within [0.80, 1.25] at both W |
| **V** (validity, main) | PIT u of E0-3D's L* in the PCRB-3D distribution (as B1h H2), per class × W | no violation: not (median u > 0.5 and sign-test p < 0.05) |
| **S** (sanity) | E0-3D finite in all flights; pre-loss horizontal error median ≤ 3 m | must hold |

Reported: E0-3D / B ratios vs the 2D E0 / B (B1h: 0.59–0.66 at W 20, 0.34–0.44 at W 50); the
3D vs 2D E0 L*; infeasible counts; wall time per flight. Report `B3b.md`; on a failed check:
diagnose, fix, re-run on seeds 92126–92150 (thresholds unchanged), log.
