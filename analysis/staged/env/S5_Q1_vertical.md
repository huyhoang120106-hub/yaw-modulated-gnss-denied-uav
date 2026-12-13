# S5 Q1: can e3x observe the vertical wind well enough for E2 to identify a vertical law?

Script: `analysis/s5_q1_gramian.m` (commit 6f5778e, committed with its criteria before the first run; not edited after).
Raw output: `analysis/staged/env/S5_Q1_output.txt` (Octave, 230.6 s, `s5_q1_gramian`, deterministic, no seed).
Tags: ĐÃ KIỂM CHỨNG = read straight from the output; GIẢ THUYẾT = reasoning or an assumption.

## Method (ĐÃ KIỂM CHỨNG, from the script)
Linearised e3x (`e3x_dyn`, `e3x_meas`, Q as in `e3x_step`, Joseph update, consider states kd/Sa/Sg out of the gain) along
a 5 m/s cruise and the figure-eight (half width 10 m and 60 m, T8 = 45 s), headwind [-6 0 0] and crosswind [0 6 0] m/s, 60 s and 150 s
windows. Measurement sets: base (e3x as built), velH (+GNSS velocity N,E), vel3 (+N,E,D). 18 runs.
Metric g = 1 - P_post/P_prior of the filter covariance. Verdict rule fixed beforehand: IDENT g >= 0.5, WEAK 0.1..0.5, NOT < 0.1;
the vertical law counts as identifiable only if mean-wind D AND gust D are both IDENT.
The vertical mean wind (state 39) was given the same prior std (0.7 m/s) and process density as the horizontal one (GIẢ THUYẾT: fair reference; the e3x default is inert).

## Result (ĐÃ KIỂM CHỨNG)
**The vertical law is NOT identifiable in any of the 18 runs, 60 s or 150 s, with or without GNSS vertical velocity**
("vertical law identifiable ... 0 / 0" in every block).

Gust D (the slot that carries sigma_v, T_v): g between 0.001 and 0.107 in all 18 runs (NOT in 14 of 18 at 60 s; WEAK only in f8_60 cross6, g 0.102-0.107, and f8_60 head6 vel3 at 0.098 is still NOT).
Horizontal gusts: g 0.67-0.84 in all runs (IDENT). So the information on the vertical gust is about 1/8 to 1/100 of the horizontal one (g ratio, 0.006-0.107 vs 0.67-0.84).
Gust D posterior std stays at 0.79-0.83 m/s against prior 0.835 (150 s, all runs).

Mean wind D (state 39), g at 150 s:
- cruise: -0.02 .. 0.00 (NOT) for both winds.
- f8_10: 0.11-0.19 (WEAK).
- f8_60: 0.67 (head6) and 0.76-0.77 (cross6), IDENT; at 60 s only cross6 reaches IDENT (0.55-0.56), head6 is WEAK (0.45-0.47).
- Horizontal mean wind: g 0.29-0.40 (cruise), 0.35-0.52 (figure-eight) at 60 s/150 s, i.e. WEAK to borderline; so mean wind D on the large figure-eight is as well or better observed than the horizontal mean wind. That f8_60 nominal sits at the 45 deg tilt clamp (`max tilt 45.0 deg` in the output), outside the normal flight envelope (GIẢ THUYẾT: the gain comes from strong tilt, since the e3x vertical wind enters only through body x/y drag with tilt coupling, `e3x_dyn`; this was not tested separately).

GNSS vertical velocity (vel3 vs velH): changes g of the vertical states by at most 0.001-0.003 (e.g. f8_60 head6 gust D 0.097 -> 0.098, wbar D 0.468 -> 0.468). It does not help (ĐÃ KIỂM CHỨNG).
GNSS horizontal velocity (velH vs base) raises the horizontal gust g by about 0.02-0.06 and leaves the vertical states about unchanged (hypothetical measurement, e3x does not fuse it).

## Why (GIẢ THUYẾT)
e3x takes the vertical acceleration from the measured accelerometer z (no thrust model), so the vertical channel never sees the vertical gust as a force: the vertical gust enters only via the drag of the tilted body. A gust D changes drag along body z which e3x does not model, and body x/y drag only through tilt, so it is weak. GNSS vertical velocity cannot separate it because the accelerometer-z already explains the vertical velocity change.

## What would make it identifiable (GIẢ THUYẾT; the choice is the user's, not made here)
1. A thrust model (thrust from the motor command or a thrust estimate), so the vertical accelerometer residual becomes `a_z - thrust/m - drag_z`: this is the only route to the vertical gust force; not designed here.
2. Large tilt manoeuvres (like f8_60) would raise mean wind D to IDENT in about 150 s but not the gust D, so they do not identify sigma_v/T_v.
3. Do not extend E2 to a vertical law without 1; the alternative is to treat the vertical gust as a fixed ratio of the horizontal one (a model choice, not a result).

## Caveats (chưa kiểm / limits)
- CRB std (Schur complement) is printed but not used for the verdict: 12 of 36 Schur solves printed "matrix singular to machine precision" (line 123, `Info(N,N)\...`), so the CRB values are unreliable. It also bounds the initial gust value only (Q = 0), which is why it is far smaller than the filter std. The verdict rests on g alone, as the committed criteria say. The cause of the singularity was not traced (chưa kiểm; probably states with zero prior variance in `em.P0`).
- Nominal states are quasi-static trim, gyro 0, heading 0, constant wind, no rotation of the nominal attitude over time beyond the trim; the filter covariance is a linear analysis, not a Monte Carlo flight. No flight and no seed were used, so no test seed was touched.
- Thresholds 0.5 and 0.1 are GIẢ THUYẾT (no source), chosen before the run.
- The nominal tilt at 45 deg (f8_60) is the clamp, and the trim may not be flyable; `mp.c.tilt_max` from the mission params.
