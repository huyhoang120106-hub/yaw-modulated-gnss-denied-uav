# S5 Q1 thrust: does a thrust model reduce the HORIZONTAL error after GNSS loss?

Script: `analysis/s5_q1_thrust.m` (criteria in its header, commit 5a94833; the later commit only fixes a struct-field
initialisation, no criterion or threshold touched). Raw output: `analysis/staged/env/S5_Q1_thrust_output.txt`
(Octave, `s5_q1_thrust`, deterministic, no seed, no flight, no test seed).
Tags: ĐÃ KIỂM CHỨNG = read from the output or checked by a command; GIẢ THUYẾT = reasoning / assumption, not tested.

## Question and criterion (fixed before the run)
Verdict = median over the 12 cases (3 paths x 2 winds x loss at 60 / 150 s) of sigma_h(with thrust)/sigma_h(without) at 60 s
after the loss, sigma_h = sqrt(P_NN + P_EE) of the open-loop (no GNSS) propagated posterior. CLEAR <= 0.8, SMALL 0.8-0.95, NONE > 0.95.

## Model (ĐÃ KIỂM CHỨNG, from the script)
- Arm A (without) = e3x as in S5_Q1_vertical: accelerometer z is an input; body-z drag not modelled.
- Arm B (with): the z input is replaced by f_z = (-kT_hat*S + fd_z)/m - nu (S = sum of squared rotor speeds from the commands);
  accelerometer z becomes a measurement (variance em.R_acc); the velocity dynamics use the full 3-axis drag; new states eps
  (relative kT error, prior std 0.10 = top of p3.sk8.thrust_err_range, GIẢ THUYẾT read as 1 sigma; random walk 0.05 per sqrt(150 s),
  GIẢ THUYẾT) and nu (thrust error not predicted by the commands, OU, tau = p3.plat(1).tau_up = 0.05 s, std 2 % of T/m base, RANGE 0.5-5 %).
- Jacobians of arm B (velocity rows, accelerometer-z row) checked against central finite differences of the nonlinear
  functions: max error 1.25e-9 (F, scale 9.8) and 9.7e-10 (H, scale 9.9), command `s5_q1_thrust('smoke')` (ĐÃ KIỂM CHỨNG).

## Result (ĐÃ KIỂM CHỨNG)
**VERDICT: NONE.** Median ratio60 = 1.0415 (> 0.95). Thrust does not reduce the horizontal position error; it makes it slightly larger.

| ratio sigma_B/sigma_A | 30 s | 60 s | 120 s |
|---|---|---|---|
| median of 12 cases | 1.070 | 1.041 | 1.026 |
| min / max | 1.025 / 1.169 | 1.017 / 1.109 | 1.006 / 1.072 |

Every one of the 12 cases has ratio > 1 at 30, 60 and 120 s. Per path at 60 s: cruise 1.017-1.029, f8_10 1.037-1.048, f8_60 1.062-1.109.
Absolute sigma_h, cruise head6 loss at 60 s, A: 2.81 m at the loss, 28.8 / 64.6 / 137.4 m at +30 / 60 / 120 s; B: 2.81, 29.9 / 66.5 / 138.8 m.

g at the loss, median of the 12 cases, A -> B (range of B over cases):
- vertical wind: mean D 0.086 -> 0.322 [0.031, 0.868]; gust D 0.024 -> 0.480 [0.255, 0.605]
- horizontal wind: mean N 0.366 -> 0.369, mean E 0.366 -> 0.366, gust N 0.775 -> 0.772, gust E 0.751 -> 0.771 (no change beyond 0.02)
- tilt: tilt 1 0.907 -> 0.900, tilt 2 0.836 -> 0.530 [0.069, 0.923] (worse), tilt 3 0.995 -> 0.995

So the thrust model does what the earlier analysis predicted for the vertical channel: gust D goes from NOT (g 0.006-0.103) to
g 0.26-0.61 (cruise 0.50-0.61, f8_10 0.38-0.50, f8_60 0.26-0.47), and mean D rises in all 12 cases. Under the old g classes both vertical
states reach IDENT (g >= 0.5) only in cruise cross6 (gust D 0.50, mean D 0.03-0.05: NOT) , i.e. in none of the 12 cases: gust D is IDENT in 4 of 12
(cruise 3: 0.60, 0.61, 0.50, 0.50; f8_10 cross6 150 s 0.498 is just below), mean D and gust D both IDENT only in none (f8_60 head6 has mean D 0.75-0.87 but gust D 0.46-0.47).
Horizontal wind and horizontal position do not benefit.

Sensitivity (not used for the verdict), median ratio60 over the 12 cases: nu std 0.5 % 1.041; 5 % 1.042; eps prior 0.05 1.041; 0.30 1.041;
no kT drift 1.041. All NONE. Even the optimistic end (nu 0.5 %, no thrust-command noise to speak of) does not turn the ratio below 1.

## Why (GIẢ THUYẾT, not tested)
1. A thrust model acts on body z. The horizontal specific force is already thrust-free (body x/y measure only drag), so a
   thrust measurement adds no new equation on horizontal wind; it can help the horizontal position only through the tilt, and the
   tilt gets information only via the drag airspeed, which z does not change much.
2. Arm B replaces a near-exact input (accelerometer z, noise density acc_nd) by a thrust model whose error (nu, eps, kd in z) is larger,
   and this error acts along the body-z axis whose NED direction depends on the tilt; this is consistent with the worse tilt 2 (g 0.84 -> 0.53)
   and the slightly larger sigma_h. The ratio does not move with nu std 0.5-5 % or eps prior, so the cause is more likely structural
   (the full 3-axis drag with the +-15 % drag-scale consider states entering the velocity dynamics) than the noise level. Not isolated (no run
   with only part of the changes).
3. The user's idea (accumulated error pushes the vehicle off its heading; known thrust should expose it): in this linear analysis the thrust direction
   error is the tilt error itself, which is not measured by the thrust magnitude; only a heading / tilt sensor or drag does that. Not shown by a run beyond the numbers above.

## Caveats (chưa kiểm / limits)
- Linear-Gaussian analysis along a quasi-static trim (as S5_Q1_vertical), not a flight; sigma_h is the covariance of the filter, not an error actually flown.
- The thrust noise (nu), eps prior, kT drift are GIẢ THUYẾT / RANGE with no measured source for the SK8 (only p3.sk8.thrust_err_range, tau_up_range are user ranges).
  The sensitivity shows the verdict does not depend on them within the ranges tried; a thrust that is far more accurate than 0.5 % was not tried.
- The accelerometer z scale / cross-axis is not modelled (as in the x/y rows only Sa exists); a real thrust model from commands also needs the motor-lag model, taken here as the OU nu.
- The same nominal (xy-drag trim, tilt limit 45 deg; f8_60 sits at the 45 deg clamp) as S5_Q1_vertical; not re-derived with z drag.
- Open-loop after the loss keeps accelerometer x/y, heading and barometer, drops only GNSS.
- Only the horizontal sigma at 0 / 30 / 60 / 120 s was output; per-axis sigma and the contribution of each state to the horizontal growth were not computed.
