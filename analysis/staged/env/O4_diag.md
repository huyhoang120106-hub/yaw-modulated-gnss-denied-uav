# O4 diagnosis: why the drag calibration has a wide tail (development, offline)

This is a development diagnosis, not a gate. It runs no flight and uses no flight seed. Code: `experiments/p2/o4dev/` (`o4_harness.m`, `fem_fit.m`, a prototype).

## Harness

The harness replays E1g's calibration step (`e1g_dragfit`, window 5–65 s) on synthetic data:
- **Trajectory:** the wpr figure-eight (`p2d_reference`), then the 50–55 s speed-up to 5 m/s cruise.
- **Truth drag:** the per-seed `tdb2a` law (linear share at 10 m/s U[0.68, 0.98], CB magnitude).
- **Truth wind:** 60 s segments of the truth wind of the earlier TI-2V light / moderate files, read as truth for analysis only.
- **Noise:** accelerometer block means with the vibration noise (σ/√40), a bias, and the GNSS velocity noise.
- **Error:** taken at a 5 m/s cruise against the segment-mean wind, as the DR metric.
- **Draws:** offline harness seeds 1–100, not flight seeds.

The harness is somewhat harsher than the flights: its base tail p90 is 0.36, against DR's flown 0.19. It shows the same pattern.

## Results (|e| = relative drag error at cruise)

| variant | vib | n | |e| median | p90 | max | 2σ coverage |
|---|---|---|---|---|---|---|---|
| base (as E1g) | 0.85 | 100 | 0.087 | 0.362 | 0.713 | 0.43 |
| no accelerometer noise | 0.85 | 100 | 0.091 | 0.359 | 0.712 | 0.40 |
| mixed form 'M' offered (L / Q / M) | 0.85 | 100 | 0.086 | 0.320 | 0.713 | 0.45 |
| **truth wind constant during the window** | 0.85 | 100 | **0.018** | **0.039** | 0.072 | 0.83 |
| filter-error method (FEM), figure-eight | 0.85 | 40 | 0.091 | 0.258 | 0.367 | 0.68 |
| PX4 manoeuvre, batch fit as E1g | 0.85 | 40 | 0.698 | 0.914 | 0.935 | 0.12 |
| PX4 manoeuvre + FEM (L / Q) | 0.85 | 40 | 0.060 | 0.123 | 0.185 | 0.70 |
| **PX4 manoeuvre + FEM (L / Q / M)** | 0.85 | 40 | **0.046** | **0.099** | 0.119 | **0.77** |
| base | 2.2 | 40 | 0.079 | 0.382 | 0.544 | 0.47 |
| PX4 manoeuvre + FEM (L / Q) | 2.2 | 40 | 0.077 | 0.151 | 0.241 | 0.68 |

## Reading

- **The tail is caused by the wind changing during the 60 s window (T2).**
  - With the truth wind held constant, the same fit gives p90 0.04.
  - The accelerometer noise (no-noise variant) and the drag form (T3, mixed form offered) explain almost nothing.
- **At the figure-eight's air speed (about 3 m/s), wind changes of about 1 m/s over 20 s cannot be separated from drag** (O1's structure function). A time-varying wind model (FEM) helps only partly: p90 0.36 → 0.26.
- **The PX4 manual's procedure** (EKF2 drag fusion: fly repeatedly forwards / backwards / left / right between rest and maximum speed, then fit) fixes this when it is combined with a time-varying wind:
  - legs at 8 m/s with reversals, heading held;
  - FEM (a Kalman-filter likelihood with a random-walk wind, Jategaonkar, *Flight Vehicle System Identification*, AIAA 2006, filter-error method);
  - PX4's own mixed form (MCOEF linear + BCOEF quadratic).

  Together: p90 0.10, max 0.12, 2σ coverage 0.77.
- E1g's alternating-chunk holdout does not suit the PX4 legs. Its chunks align with the legs, giving p90 0.91. The batch fit therefore cannot simply be reused with that manoeuvre.

## Decision needed (user)

The PX4 manoeuvre changes the pre-loss flight of **every** estimator. All of them calibrate from the same data, and for E0 that is closer to the PX4 manual. Options:
- **A:** keep the figure-eight and use FEM only;
- **B:** add the PX4 legs to the pre-loss phase and use FEM with the L / Q / M forms.
