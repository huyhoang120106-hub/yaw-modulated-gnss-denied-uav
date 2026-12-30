# TI-1 criteria (feasibility): can the turbulence intensity be measured without the drag scale?

Committed before any TI-1 flight. One smoke flight (set `ti1smoke`: dry05, seed 92101) checked only that the extended log works: 17 rows, 22742 samples, all finite. It was not read as a result.

The user agreed to this step (2026-11-13: "làm đi"). It is a diagnosis on dev seeds. No estimator is changed.

## Why

- OBS-K: kdall's drag-scale error is a model bias, not missing information.
- OBS-P: an honest filter could be about 2 × more accurate than khgm.
- ENV1c: choosing the gust model by likelihood fails. "Small gusts + large drag scale" explains the data as well as the truth (kdgm).

The proposed estimator separates the two by construction: **measure the turbulence intensity first, with a statistic that does not contain the drag scale, then learn the drag scale with that gust model.**

Linearised quadratic drag along the body x axis (along-track):
- f' = 2 k c |U| u'
- mean f = k c U |U|

so std(f') / |mean f| = 2 σ_u / |U|: **k cancels**.

The body-frame horizontal specific force contains no thrust (thrust is along body z), so the closed loop does not enter it. The accelerometer scale error cancels in the ratio as well.

## Run

- E0 flying (closed loop, as ENV-G), the 7 ENV-G winds, seeds 92101–92108: 56 flights (`ti1_cells`, `ti1_jobs`).
- A 1 s branch after the loss, because only the GNSS phase is read.
- New log: `env_train_sample` appends the horizontal accelerometer reading and E0's bias estimate (rows 14:17; rows 1:13 unchanged), every 0.02 s.

## Readings (`ti1_summary`)

Per flight, over the straight cruise from the end of the speed-up + 10 s to t_loss (55 to 535 s long):
- f = acc − b̂_a (E0's bias estimate), body x.
- **I_hat** = sqrt(var(detrended f) − s_n²) / |mean f|. s_n² is the datasheet white-noise variance per sample, known to the estimator.
- **I_true** = 2 std(detrended u) / |mean u|, where u is the truth air velocity along body x (evaluation only).
- **s_hat** = I_hat · |mean of E0's own air-velocity estimate| / 2: σ_u from estimator quantities only.
- **s_true** = std(detrended u).

Ratios: r1 = I_hat / I_true and r2 = s_hat / s_true. Per cell: the median and IQR over the 8 seeds.

## Checks and decision (fixed now)

Turbulent cells: dry05, dry10, vk05, light (MoTUS), moderate (WFIP2).

| check | condition |
|---|---|
| T1 the intensity is measured | median r1 in [0.77, 1.30] in every turbulent cell |
| T2 σ_u is measured with the estimator's own airspeed | median r2 in [0.77, 1.30] in every turbulent cell |
| D it tells turbulence from none | calm median I_hat ≤ 0.25 × dry05 median I_hat |

| result | verdict | next (proposed to the user) |
|---|---|---|
| T1, T2, D pass | FEASIBLE | build the estimator (gust model from s_hat, then the drag scale) and compare on dev against the OBS-P bound, kdall, khgm and E0 |
| T1, D pass; T2 fails | PARTIAL | the intensity is measured, but the airspeed used for σ_u is not good enough; report where |
| T1 or D fails | NOT FEASIBLE | report the cause hypotheses; the idea is not built |

Also reported: the lateral ratio I_y / I_x, steady5, and the airspeed estimate against the truth.

## Limits

- 8 seeds per cell: a pilot, with no CI on the medians.
- The linearised relation ignores the σ²/U² term of the quadratic drag and any lateral-gust leak through the cross-axis error.
- The truth turbulence is synthetic (Dryden, von Kármán) or measured (MoTUS, WFIP2) through the ENV wind pipeline.
