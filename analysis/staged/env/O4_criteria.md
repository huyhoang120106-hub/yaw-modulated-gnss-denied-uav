# O4 criteria: E1i, the drag calibration with a time-varying wind (filter-error method)

Committed as final with the code before any O4 flight, after a pilot on the pilot seeds (below). Stage O4 belongs to the E1g optimisation. It fixes the drag calibration at its root, and realistically: **the flight is unchanged and no manoeuvre is added**. The user withdrew the PX4 forwards / backwards legs on 2026-11-16, because PX4 flies them once per vehicle, not in every mission.

## Root cause (`O4_diag.md`)

- E1g's calibration (`e1g_dragfit`) assumes a **constant wind** over its 60 s window.
- The real wind changes by about 1 m/s over 20 s. That is comparable to the air speed of the figure-eight (about 3 m/s).
- The misfit drives the error tail: |e| p90 0.19 in the DR flights, 0.36 in the offline harness. With the truth wind held constant, the same fit gives p90 0.04.
- It also makes the half-split uncertainty over-confident: 2σ coverage 0.56 in DR.

## The change (E1i = E1h + one change)

**E1i (`e1g_dragfit_fem.m`; bank member `e1i`; `e1g_params` `cal_method = 'fem'`).** Same data and window as E1h (5–65 s). The fit is the filter-error method of flight-vehicle system identification: Jategaonkar, *Flight Vehicle System Identification*, AIAA 2006, maximum likelihood with process noise.

**Model.**
- A Kalman filter over the fixes, with states the wind (a random walk whose intensity q is estimated) and the accelerometer bias.
- Measurement: the drag model.
- Noise: the filter's own accelerometer white-noise estimate (block mean, floored at nominal), plus the receiver's GNSS velocity accuracy (datasheet) mapped through the drag Jacobian.

**Fit.**
- For each form, the drag coefficients and q maximise the innovations likelihood. The forms are linear L, quadratic Q, and PX4's mixed M (EKF2_MCOEF + EKF2_BCOEF).
- The start is E1h's constant-wind fit.
- The form is chosen by AIC.

**Uncertainty.**
- Taken from the inverse observed information: the numerical Hessian of −log L.
- For M, it is the relative standard deviation of the drag at the window's rms air speed.
- It is floored at 2 % as before, and enters the drag-scale consider states as in E1h.

**Unchanged:** everything else is E1h's (noise awareness, measured σ and τ of the gust model, held drag, abstention).

## Flights (`o4_cells`, `o4_jobs`)

- Flyers **E1i** and **E1h**. Each flies its own flight; G3d's 6 core cells, path, branch and closed loop.
- **Seeds: dev block B, 92251–92300.** These are new; their purpose (O4) is written here before use.
- 2 × 6 × 50 = **600 flights** on the user's MATLAB (set `o4`).

## Decision (`o4_summary`; fixed now)

**Calibration error per flight** (evaluation only):
- e = d_cal(V)/d_true(V) − 1, along the air flow;
- taken at the **truth air velocity at the loss** (new log `env.vt0`, never read by a filter), with the flight's truth drag law;
- 2σ coverage as DR: |e| ≤ 2 se from the calibration's own sig_rel;
- pooled over the 6 core cells, paired by (cell, seed).

**Paired bootstrap:** 2000 resamples of the pairs, from a fixed stream.

**ACCEPT E1i** (it replaces E1h) if all of the following hold:
- (a) the difference E1i − E1h in **p90 |e|** has its 95 % CI **below 0**: the tail is smaller;
- (b) the difference E1i − E1h in **2σ coverage** has its 95 % CI **above 0**: the uncertainty is more honest;
- (c) in **no core cell and W** (20, 50 m) does the safe-distance HL ratio L*(E1i)/L*(E1h) have its CI **below 1**;
- (d) no file is missing.

Otherwise **REJECT**: E1h stays; hypotheses only.

**Also printed:** |e| median / p90 / max and coverage of both, the forms chosen, losses of control, per-cell medians and HL ratios.

If E1i is accepted and its coverage is still below 0.95, the remaining scale belongs to G4 (honest prediction), on the calibration seeds 94001–94200 (CLAUDE.md), not here.

## Self-checks done before the pilot

- `test_e1g_dragfit_fem` passes:
  - with a constant wind it recovers the drag at cruise within 10 %;
  - with a drifting wind it is closer to the truth than the constant-wind fit;
  - too few fixes are not calibrated.
- E1h's path is unchanged (`cal_method` defaults to the old batch fit). This is checked in the pilot: E1h's pilot flights must equal its O2 pilot flights (`O2_pilot.txt`, same seeds and platform).

## Pilot (pilot seeds 92101–92104, not block B; `O4_pilot.txt`)

- E1i and E1h × light, moderate × 4 seeds at 0.15 and 0.85 m/s² = 32 flights (Octave).
- Its purpose is to see the process before the large run:
  - E1i flies;
  - the FEM fit converges (forms, q, σ);
  - its run time;
  - E1h is identical to the O2 pilot;
  - `o4_summary` on real files.
