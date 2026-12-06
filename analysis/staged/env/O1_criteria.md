# O1 criteria: diagnosis of the G3d low-vibration loss (no new flight)

The stage is a diagnosis, not a gate. Its reading rules are fixed here, before the script is run on the G3d files. It belongs to the E1g optimisation (O1–O3, user 2026-11-15).

## Question

At 0.15 m/s², E1g flew a shorter safe distance than E0+noise. They differ only in the measured gust model, by −17 to −33 %. The question is whether that loss is already present **at the loss** or arises **after** it:
- **at the loss:** the wind / air-velocity estimate lags. This is H1, a wind state too stiff to follow the slow drift;
- **after the loss:** the gust model's behaviour after the loss, e.g. its nominal time constant. This is H2.

## Method (`o1_diag.m`; no flight)

- Data: the G3d files (`results/env/g3d_*`, seeds 92133–92182) of E1g (`e1g`), E0+noise (`e0c`) and E0 (`e0p`).
- For each flight, take the flying estimator's horizontal position-error vector after the loss (1 Hz log). Fit by least squares, per axis, over t = 1–10 s:

  e(t) = e0 + v0·t + a·t²/2

  The norms give:
  - |e0|, the position error at the loss;
  - **|v0|, the velocity (air-velocity / wind) error at the loss**;
  - |a|, the error acceleration after the loss.
- Flights that lost control before 10 s are left out.
- Per core cell, print the medians and the paired Hodges–Lehmann ratios E1g / E0+noise and E1g / E0, each with a 95 % CI.

## Reading rules (fixed now)

Applied at the two 0.15 m/s² cells:

| outcome | reading |
|---|---|
| CI of **|v0|** E1g / E0+noise **above 1 in both cells** | **H1 supported**: the loss is in the state at the loss. O2 (measure the slow drift) is the next step |
| |v0| CI not above 1 in both, but **|a|** CI **above 1 in both** | the loss arises after the loss. **H2** (gust time constant, O3) is the next step |
| neither | not resolved. A dedicated logging run (the flying estimator's wind error) is proposed, on new dev seeds (block 92201–92250) |

The 0.85 / 2.2 cells are printed for contrast; no rule applies to them.

## Seeds (user 2026-11-15)

The dev range is extended from 92201 on, in blocks of 50, each block's purpose written before use, up to 93200 (93201+ are test). The block for the final comparison is never used for tuning.
