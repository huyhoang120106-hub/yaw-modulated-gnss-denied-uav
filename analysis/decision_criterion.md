# WP1 decision criterion (fixed before any result)

Fixed by the user on 2026-10-14, before any WP1 number was computed. It is
copied here unchanged. The model choice and the baseline configuration below
are fixed at the same time; the results are in `analysis/break_null_direction.md`.

## Criterion (user, verbatim)

Metric: tilt CRB (1-sigma) on BOTH horizontal tilt axes, computed over the first
60 s after t_loss, using the GNSS-phase information as prior, with the OU gust model.
Decision is made at dw/dt = 0.01 m/s^2; results at 0.005 and 0.05 are reported
but do not change the class.

Classes:
- STRONG: tilt CRB <= 3 mrad on both axes.
- USEFUL: tilt CRB <= 10 mrad on both axes (or <= 3 mrad on one axis only).
- WEAK: otherwise.

Feasibility constraints (a mechanism violating any of them is reported but
cannot be STRONG): vertical excursion <= 1 m, bank angle <= 30 deg,
acceleration <= 3 m/s^2; no extra sensor beyond IMU, magnetometer, barometer,
motor speeds (except W2 ground-station uplink, labeled "external information").
A mechanism violating any constraint is reported but cannot be STRONG.
Rank STRONG mechanisms by tilt CRB, then by cost (energy, excursion, assumptions).

## Wind model of the CRB (user, verbatim)

Wind-rate Gauss-Markov process: wd is first-order Gauss-Markov with stationary
std = dw/dt and correlation time tau_wd = 100 s (ASSUMPTION), plus OU gusts;
CRB = covariance of the linearized consistent filter (posterior CRB). W1-W3 add
information on wd. Sensitivity check on tau_wd in {30, 300} s for the decision
case (dw/dt = 0.01 m/s^2) only; report whether any mechanism changes class.

## How the metric is read (fixed with the criterion)

- **Tilt CRB.** It is read from the posterior CRB at t_loss + 60 s. The tilt is the
  2 x 2 horizontal block of the attitude error (a small world-frame rotation).
  "Both axes" is taken axis-free: the larger and smaller principal standard
  deviations of that block. So "both axes <= 3 mrad" means the larger one is
  <= 3 mrad, and "one axis only" means only the smaller one is. Values about the
  along-wind and cross-wind axes are reported next to them.
- **Implied drift** at 60 s and 120 s after t_loss: g sigma t^2 / 2 for the larger
  principal tilt sigma. The posterior CRB of horizontal position at the same times
  is reported next to it.
- **Rank.** The rank and the null space come from the deterministic observability
  Gramian of the outage window [t_loss, t_loss + 60 s] along the same nominal
  trajectory, with no process noise and no priors. They show structure only;
  the class comes from the CRB.
- **Feasibility.** It is checked on the nominal trajectory over the outage:
  - vertical excursion: max |p_D - p_D(t_loss)|;
  - bank angle: the angle of the thrust axis from vertical, including the tilt
    that holds the vehicle against the drag;
  - acceleration: the largest |a| of the commanded kinematic acceleration.
- **Cost, for ranking STRONG mechanisms.** The energy proxy is the mean
  (T - mg)^2 / (mg)^2 plus the mean squared body rate [rad^2/s^2] over the
  window. Also reported: the excursion (max horizontal distance from the nominal
  path, and vertical excursion), and the assumptions used.

## Baseline configuration (fixed with the criterion)

Every mechanism is a change from this baseline:

- **Sensors.**
  - IMU (ICM-20689 noise densities).
  - Motor speeds: the thrust is known, with the Phase 2 velocity process noise q_v.
  - 3-D magnetometer, Hanoi field (WMM2025: dip 32.17 deg, declination -1.75 deg).
    Its body-frame error has heading accuracy 2 deg, which is not calibrated in flight.
    White noise as `p.mag.heading_noise` at `p.mag.rate`.
  - Barometer OFF. M4 turns it on (0.3 m at 20 Hz).
- **Accelerometer.** The drag-aided accelerometer model of Phase 1. Its error is
  the white noise of the Phase 2 filter (`p.imu.acc.noise_density` and
  `e.acc_model_sigma` per sample). The drag coefficients are unknown per axis,
  with the Phase 2 mismatch (+/-15%, std 0.15/sqrt(3)), and carried as three constant states.
- **Wind.** Mean 7 m/s toward 30 deg (horizontal, as Phase 2) plus three parts:
  - a wind-rate state wd, Gauss-Markov, stationary std dw/dt, tau_wd = 100 s;
  - OU gusts, horizontal sigma 1.5 m/s and tau 16.6 s (Phase 2 filter);
  - a vertical gust from MIL-F-8785C at 20 m.
- **IMU biases.** Random walks of the Phase 2 filter (q_ba, q_bg); initial
  uncertainty from the ICM bounds.
- **GNSS phase (prior).** 60 s, horizontal position at 5 Hz (white 0.5 m plus the
  Gauss-Markov error 1.5 m, 60 s). The trajectory before t_loss is the Phase 2
  manoeuvre (figure-eight with a +/-90 deg yaw manoeuvre), then the lead-in to
  the case's trajectory.
- **What the outage keeps from the GNSS phase.**
  - It keeps the GNSS-phase information on everything except the wind rate and
    the magnetometer error. Their covariance is reset to the prior at t_loss, as
    for a filter that does not carry these states.
  - W1 keeps the wind rate.
  - M5 "with calibration" keeps the magnetometer error.
- **Heading.** Nose-forward unless a case says fixed heading; hover cases keep heading 0.
- **Decision case.** dw/dt = 0.01 m/s^2 and tau_wd = 100 s.
