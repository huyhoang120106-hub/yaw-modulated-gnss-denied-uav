# Stage ENV1d result: closed loop (the estimate flies the vehicle), MATLAB R2022b, dev N = 50 — gate **PASS**

Criteria: `ENV1d_criteria.md` (e6f94f1), summary revision 1 (8f320f7, after the flights, before any output: diverged flights).
- Run on the user's machine with MATLAB R2022b.
- 4000 (flight type, seed) pairs: 3332 flown, 668 infeasible, none missing; 0 short branches.
- Summary: `env_matlab_run('summary1d')` → `results/env_matlab/env1d_summary.mat` and `env1d_tables.md` (copied from the user, not in git).

**Gate: PASS** (pipeline complete, the three verdicts printed). Dev only.

## Diverged flights (closed-loop loss of control, ground speed > 50 m/s or non-finite state)

| flying estimator | before the loss | after the loss |
|---|---|---|
| E0 (A1, PX4-style) | 0 | 0 |
| **kdall (A4)** | 0 | **8** |
| kd | 0 | 2 |
| cons15 | 0 | 0 |

Each counts as beyond every ε from the divergence time. In replay, divergence cannot happen (the truth flies the vehicle).

## V1. Replay bias: T50 flying / T50 replay, same estimator

| estimator | median HL over cells | cells with CI < 1 | verdict |
|---|---|---|---|
| E0 | 1.01 | 2 of 20 | **unbiased** |
| kdall | **0.47** | **18 of 20** | **BIASED** |
| kd | 0.86 | 15 of 20 | inconclusive (median above 0.80) |
| cons15 | 0.85 | 12 of 17 | inconclusive |

The pilot is confirmed at scale. Replay overstates kdall's safe time by about 2×. It also overstates kd and cons15, by about 15 %, significantly in most cells. E0 is unaffected.

## V2. Closed-loop ranking against E0 (each flies its own flight)

| estimator | median HL T50 / E0 | better / worse cells (of 20) | median HL deviation at 600 s / E0 |
|---|---|---|---|
| kdall | 1.14 | 12 / 2 | **0.62** |
| kd | 1.13 | **15 / 0** | 0.99 |
| cons15 | 1.06 | 9 / 4 | 0.86 |

For comparison, replay ranked kdall at 2–3.7× E0 in D50 (ENV1b / ENV1c).

## V3. Passive proxy: T50 passive on E0's flight / T50 flying

| estimator | median HL | proxy |
|---|---|---|
| kdall | 1.17 | **not valid** |
| kd | 1.00 | valid |
| cons15 | 1.03 | valid |

## Reading (dev)

1. **The replay evaluation used by the outage literature, and by ENV1–ENV1c, is biased for estimators that estimate the drag scale in flight.** The bias is largest for kdall, the published VDM-style design. This is the main finding of ENV1d.
2. **In closed loop, the safe-time gain over a PX4-style fixed-drag EKF is modest:** about 13–14 % at ε = 50 m for kdall and kd.
   - kd is never significantly worse than E0 (0 of 20 cells). kdall is worse in 2 cells and **loses control in 8 flights**.
   - kdall's clear closed-loop advantage is at **long range**: 38 % less deviation at 600 s.
3. **kdall is the only estimator whose passive proxy fails** (1.17). It does better when it only listens on E0's flight than when it flies. Something in kdall's own loop hurts it: the 8 divergences are the extreme case.

## Per-cell detail (from `env1d_tables.md` and `env1d_summary.mat`, received after the first version of this report)

**Closed-loop ranking by threshold, HL ratio against E0 flying (range over the 20 cells):**

| | T25 | T50 | T100 | deviation at 300 s |
|---|---|---|---|---|
| kdall | 0.78–1.43 measured / turbulent; 3.0–4.6 calm, steady | 0.84–1.34; 2.3–3.8 calm, steady | 1.08–2.36 (sh08 0.75) | **0.22–0.73** |
| kd | 1.02–1.56 | 1.02–1.66, never < 1 | 1.00–1.51 | 0.57–1.38 (worse in moderate, strong, dry10) |
| cons15 | 0.27–1.24 | 0.31–1.27 (calm 0.31, steady 0.47) | 0.48–1.42 | 0.65–1.70 |

- kdall is **significantly worse than E0 at T50 under drag-model error**: dp30 0.85 [0.75, 0.96], sh08 0.84 [0.74, 0.99]. In light wind at 2–5 m/s it is not better (0.90, 0.93).
- kdall's gain grows with the threshold: T100 is 1.5–2.4× E0 in most cells, and the deviation at 300 s is 0.4–0.7× E0.

**Where the replay bias is (T50 flying / replay):**
- kdall: 0.31–0.57 in measured wind and the model-error cells; 0.85–0.88 in calm and steady wind.
- E0: 0.98–1.01 in measured wind. It is *better* in closed loop in low or synthetic turbulence (calm 1.15, steady 1.51, dry02 1.52, vk05 1.22) and worse under shape error (sh08 0.81).

**The vehicle's true ground speed up to T50, relative to the commanded speed (median over seeds):**

| flying | light | moderate (5–10 m/s) | strong (5–10 m/s) | dry10 / vk05 | calm / steady |
|---|---|---|---|---|---|
| E0 | **0.80–0.87** | 0.89–0.91 | 0.88–0.93 | **0.79 / 0.74** | 1.01 / 0.99 |
| kd | 0.89–0.92 | 0.93–0.95 | 0.93–0.98 | 0.82 / 0.78 | 1.00 / 0.98 |
| cons15 | 0.93–0.95 | 0.95–0.96 | 0.91–0.93 | 0.86 / 0.80 | 1.08 / 1.06 |
| kdall | 0.96–1.02 | 0.99–1.00 | 0.95–0.97 | 0.99 / 0.94 | 1.00 / 1.00 |

- **With E0 flying in turbulent wind, the vehicle flies 7–26 % slower than commanded.** The fixed-coefficient filter over-estimates its own speed, so the controller slows the vehicle down. This along-track bias is E0's main closed-loop error. It does not appear in calm or steady wind.
- kdall's drag scale, learnt while GNSS is available, removes the bias (0.94–1.02). That is the source of its long-range advantage.
- At 2 m/s in moderate and strong wind the sign reverses for E0 (1.09, 1.24).

**kdall's closed-loop weaknesses:**
1. **All 8 divergences are in low or synthetic turbulence:** calm 4 of 50 flights, steady 2, Dryden 0.2 m/s 1, von Kármán 1. None is in measured wind. These are the cells where replay showed kdall at its best.
2. Its early error is not monotone. Of the flights that cross 50 m within 60 s, 26–35 % are back below 50 m at 60 s (light / moderate at 5 m/s), and 24 % in strong wind. For E0 the share is 0–9 %.
3. The passive proxy fails in measured wind: passive on E0's flight / flying is 1.12–1.40. In calm and steady wind it is the other way round (0.73–0.75).

**kd:** never worse than E0 at T25 / T50 / T100. But it under-flies almost like E0, and at 300 s it is worse than E0 in moderate and strong wind (1.19–1.38).

## Correction (after the ENV-E pilot, `ENVE.md`)

- **The timing of kdall's 8 divergences was mis-logged.** A branch started from a diverged trunk overwrote the divergence time with the loss time, so a divergence before the loss was counted as "0.0 s after the loss". All 8 kdall flights have T25 = T50 = T100 = 0 exactly, the signature of that overwrite.
- One such flight was reproduced in Octave (ENV-E, calm, seed 92108): it diverges 9.5 s after the start, with GNSS available, with a negative estimated drag scale. The 8 MATLAB flights are very likely the same kind; that is not confirmed (different random streams).
- kd's 2 divergences have T > 0: they are genuine post-loss events.
- **Withdrawn:** the hypothesis below that kdall's divergences arise after the loss from the unobservable (scale, wind) direction.
- The tables and verdicts of this report do not change: a diverged flight counts as beyond every ε from max(divergence time − loss time, 0) = 0 in both readings. What changes is the interpretation: these are take-off failures of the scale estimation, possibly specific to our implementation of kdall (no positivity bound, scale free from the first second).

## Cause hypotheses (not tested here)

- **E0's speed bias.** In turbulence the mean of the quadratic drag exceeds the drag at the mean air velocity. A filter with the nominal coefficient reads that as a higher airspeed.
- **kdall's divergences.** In calm or steady air at constant velocity the drag scale and the wind are not separately observable: one steady drag reading fits many (scale, wind) pairs. After the loss nothing anchors them, and in closed loop a drift along that direction feeds back through the controller. In replay the estimate does not feed back, so the drift is harmless. This would be the classical loss of excitation of an adaptive loop.
- **Withdrawn:** the first version of this report suggested that the controller compensates a drag 2–3× too large. That is doubtful. The controller's feed-forward uses the filter's scale *and* the filter's air velocity, and their product matches the measured drag. The location of the divergences (calm air, where the scale is near 1) does not support it either.

**Stop here.** The next stage (the design of "ours" in closed loop) needs its own criteria.
