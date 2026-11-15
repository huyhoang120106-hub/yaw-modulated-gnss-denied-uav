# O2 criteria: E1h, the wind model measured (intensity and time constant)

Committed as final with the code before any O2 flight, after a pilot on the pilot seeds (below). Stage O2 belongs to the E1g optimisation (user, 2026-11-15: optimise E1g fully, then compare). It follows O1 (`O1.md`: H1 supported).

## The change (E1h = E1g + one change)

**E1g today (block 2).**
- It measures the gust intensity σ from the lag statistic of the **detrended** wind series w = U − v_a:
  - U: the GNSS velocity in the body frame;
  - v_a: the air-velocity fluctuation from the drag force through the calibrated drag Jacobian.
- It keeps the **nominal** time constant, 16.6 s.
- O1 showed that the resulting wind model's increments are 4–18× too small at the lags the filter tracks. The wind state lags: at 0.15 m/s², E1g's velocity error at the loss is 1.5–1.6× E0+noise's.

**E1h (`e1h_wind.m`; bank member `e1h`; `e1g_params` `wfit`).**
- Same blocks and the same w, but **not detrended**.
- Every 10 s of the GNSS phase (as E1g), the half structure function D(τ) = E[(w(t+τ) − w(t))²]/2 is computed at the lags 0.2, 0.4, 1, 2, 5, 10, 20 and 40 s. A lag is used only once the window holds 5× it.
- It is fitted by the Gauss–Markov form D = σ²(1 − e^(−τ/T)) + s_n², where s_n is the white measurement noise of w:
  - least squares relative to D;
  - σ², s_n² ≥ 0;
  - T on a log grid of 0.5–300 s.
- **Both σ and T set the gust state:** its decay, its transition entry and its process noise.

Everything else is E1g's: the noise awareness, the drag calibration, the abstention at low air speed, and the floor of σ.

## Flights (`o2_cells`, `o2_jobs`)

- Flyers: **E1h, E1g, E0+noise**. Each flies its own flight; closed loop; G3d's 6 core cells (light, moderate × 0.15, 0.85, 2.2 m/s², `tdb2a`), path, 5 m/s, heading held, 300 s branch.
- **Seeds: dev block A, 92201–92250.** These are new; their purpose (O2, E1g optimisation) is written here before use.
- 3 × 6 × 50 = **900 flights** on the user's MATLAB (set `o2`).

## Decision (`o2_summary`; fixed now)

- **Safe distance L*_W** as G3d (W = 20, 50 m). A loss of control before the loss gives L* = 0, floored at 1 m.
- Per core cell and W: the paired HL ratio L*_W(E1h) / L*_W(E1g), with a 95 % CI.
- **ACCEPT E1h** (it replaces E1g in the next stages) if all of the following hold:
  - (a) at **both 0.15 m/s² cells and both W**, the CI is **above 1**;
  - (b) in **no core cell and W** is the CI **below 1**;
  - no file is missing.
- Otherwise **REJECT**: E1g stays; hypotheses only.
- Also printed (reported, no rule):
  - E1h / E0+noise;
  - the O1 velocity error at the loss |v0| (E1h / E1g);
  - E1h's measured σ and T at the loss (median and IQR per cell);
  - the losses of control.

## Pilot (pilot seeds 92101–92104, not block A; `O2_pilot.txt`)

- E1h, E1g and E0+noise × light, moderate × 4 seeds at 0.15 m/s², plus E1h at 0.85 m/s². That is 32 flights (Octave).
- E1g and E0+noise at 0.85 are known from the G3d pilot (`G3d_pilot.txt`, same seeds and platform).
- Its purpose is to see the process before the large run:
  - E1h flies;
  - its σ and T are plausible against the offline truth-wind fit (`O1.md`: light 0.68 m/s / 6.3 s, moderate 0.99 m/s / 7.4 s);
  - losses of control;
  - `o2_summary` on real files;
  - the run time.
