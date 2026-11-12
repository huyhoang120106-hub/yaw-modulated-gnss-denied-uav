# Stage ENV1d result: closed loop (the estimate flies the vehicle), MATLAB R2022b, dev N = 50 — gate **PASS**

Criteria: `ENV1d_criteria.md` (e6f94f1), summary revision 1 (8f320f7, after the flights, before any output: diverged flights).
- Run on the user's machine with MATLAB R2022b.
- 4000 (flight type, seed) pairs: 3332 flown, 668 infeasible, none missing; 0 short branches.
- Console output of `env_matlab_run('summary1d')`, copied below. The per-cell tables (`env1d_tables.md`) are to be added when the file arrives.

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

## Cause hypothesis (not tested here)

- The controller uses the filter's drag model, including the estimated drag scale, for its feed-forward (`wpn_simulate`: `emc.drag.D2 = em.drag.D2*diag(xh(22:23))`).
- kdall's drag scale settles at 2–3.4× nominal in wind (ENV1b): an effective gain, not the physical drag.
- In closed loop, the controller then compensates a drag that is 2–3× too large. The vehicle's true air velocity departs from what the filter assumes, and the drag scale and wind estimates chase each other through the loop: a closed-loop coupling that replay cannot show.
- kd releases the scale only at the loss, so the coupling has less time to build; E0 has no free scale.

If this holds, the weakness is in **sharing one drag model between navigation and control**, not in the estimator alone.

**Stop here.** The per-cell tables will be added when they arrive. The next stage (the design of "ours" in closed loop) needs its own criteria.
