# WP-S Part E decision criterion: landing recalibration (fixed before any result)

Fixed on 2026-10-24, before any Part E number was computed.

- **Adds Part E to WP-S** (`analysis/decision_criterion_wps.md`).
- **Not changed:** that criterion, Parts A–D, earlier results, `params_default.m`.
- **Results:** `analysis/wps.md` (Part E section).

## Request (user, verbatim)

> at t_loss + {20, 40} s land 10 s (zero-velocity update + leveling, position NOT reset),
> then continue; report errors before/after, position error at 60/120 s vs no landing,
> new T_safe (50 m). Hovering is NOT a zero-velocity reference.

## Setup

- **Shared with Part A.**
  - 2D model; G1 and G2; σ_u = 1.5 m/s.
  - Seeds 70001–70200, so each run has the same t_loss and noise as in Part A.
  - The heading policy is the one chosen in Part A for Part C (`R.best`).
  - Estimators: E0 (in the loop, flies the vehicle) and A1.
- **No landing.** The run without a landing is the Part A run of that policy. It is
  recomputed as the trunk of the branched simulation, and tested to equal Part A
  bit for bit.
- **Landing start.** t_l = t_loss + 20 s, or t_loss + 40 s: two variants of every
  run.

## Landing sequence (reference; the vehicle commands it, so the estimators know it)

1. **Stop**, t_l to t_l + 5 s.
   - A minimum-jerk deceleration along the course, from the path speed V = 5 m/s
     to 0 (the mirror of the 5 s take-off ramp of the path).
   - The vehicle is flying: no zero-velocity information. Hovering is not a
     zero-velocity reference.
2. **On the ground**, 10 s.
3. **Take-off**: a minimum-jerk speed-up to V over 5 s (`w.T_ramp`), then straight
   flight at V. The path is continuous, delayed by the stop.
4. **Heading.**
   - The reference heading is held at its value at t_l from t_l to the end of the
     take-off.
   - The policy's post-loss sweeps then resume phase-continuously from that heading
     and direction, as at t_det.

**Truth on the ground (contact):**
- The position is fixed at touchdown and the ground velocity is zero. The small
  residual velocity at touchdown is absorbed by the contact.
- The tilt relaxes to the ground slope with time constant τ_c = 0.1 s (ASSUMPTION).
  - The body rates are those of this tilt change; the yaw rate is zero. The gyros
    measure them with all their errors.
- The ground is level: slope 0 (ASSUMPTION).
- **Specific force:** f_body = [−g R(ψ)ᵀθ; −g]. The horizontal accelerometers
  measure gravity through the tilt, plus their biases, scale factors and noise as
  in flight.
- Wind and gust evolve as before, but do not act on the vehicle.
- No GNSS. The magnetometer is as in Part A.

**Estimators on the ground (ground mode, E0 and A1):**
- **Process.**
  - p and v are held: v' = 0, contact.
  - Tilt and heading follow the gyros as in flight. The other states are unchanged.
- **Measurements at every filter step:**
  - **Zero-velocity update:** v = 0, σ_zupt = 0.02 m/s per axis (ASSUMPTION).
  - **Leveling:** the accelerometer model h = b_a − g R(ψ)ᵀθ replaces the drag model
    (the level-ground assumption), with the same noise.
  - The magnetometer heading, as in flight.
- **No position measurement or reset.** No other change.

## Reported, per level, landing time and estimator (E0, A1)

- **Errors before / after.** The median |error| at t_l (before the stop) and at
  lift-off (end of the ground phase), for:
  - horizontal position [m];
  - velocity [m/s];
  - tilt [deg];
  - accelerometer bias [m/s²];
  - gyro bias z [deg/h].
- **Position error at 60 s and 120 s after t_loss**, with landing vs without
  (paired, the same seeds):
  - medians with percentile-bootstrap 95 % CIs;
  - 1 − landing/no-landing, with a paired CI (2000 resamples, seed 1).
- **New T_safe(50 m)**, for A1:
  - computed with the Part C k(t) of the same cell (G1_su150 or G2_su150, A1),
    applied unchanged to the landing runs;
  - median and IQR, next to the no-landing T_safe(50 m) on the same seeds with the
    same k(t).
  - **Validity.** The coverage of that k(t) on the landing runs at 60 s and 120 s
    is reported (CP 95 %). If coverage < 95 % or the CP lower bound < 90 %, the
    landing T_safe is reported as "not validated". There is no recalibration.

## Not changed

- The Part A–D criterion and results.
- The values above are not tuned after seeing results.
- No tag.
