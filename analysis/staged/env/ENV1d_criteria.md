# ENV1d criteria: the closed-loop stage (the estimate flies the vehicle), dev

Committed before any ENV1d flight except the smoke set described at the end. Runs on MATLAB R2022b (the official platform) with `env_matlab_run('env1d')`, then `env_matlab_run('summary1d')`.

## Why (after the ENV-D pilot)

The pilot (`ENVD.md`: Octave, N = 16, two winds, one speed) found that the open-loop replay used in ENV1–ENV1c is biased:
- kdall's T50 advantage over E0 fell from 2.61 in replay to 1.20 when each estimator flew its own flight;
- kdall's own T50 more than halved (0.46 [0.29, 0.84]);
- E0 was unaffected.

ENV1d tests this at scale on the official platform, and measures every estimator of the benchmark in closed loop. It designs no new estimator.

## Flights

- **Closed loop:** the controller flies on the main filter's estimate from take-off (`opt.env.truth_ctrl` false).
- **20 cells**, heading held, 600 s after the loss, e_stop 1000 m:
  - light (MoTUS), moderate and strong (WFIP2) × 2 / 5 / 8 / 10 m/s;
  - model error dp30, dm30, sh08 (light, 5 m/s);
  - calm and steady 5 m/s at 10 m/s;
  - Dryden σ 0.2 and 1.0 m/s and von Kármán σ 0.5 m/s at 5 m/s.
- **4 flying estimators per cell**, one flight each: E0-std (A1), kdall (A4), kd, cons15.
- **Passive members:**
  - on E0's flight: kd, kdall, cons15;
  - on every other flight: E0-std.
- Dev seeds 92101–92150, N = 50: 4000 (flight type, seed) pairs. Infeasible flights (airspeed > 14.7 m/s) are counted and skipped.
- **Replay reference:** the truth-controlled flights of the same seeds already flown on the same platform: ENV1c (E0, kd, kdall) and ENV1b (cons15). They are read from `results/env/env1c_*` and `env1b_*`. cons15 has no replay in the three synthetic-turbulence cells.

Code:
- `wpn_simulate`: `opt.env.main` = `'std' | 'kdall' | 'kd' | 'cons15'`.
- `env1d_cells`, `env1d_jobs`, `env1d_summary`.

## Metrics

- **T_ε:** the time after the loss at which |estimate − truth| first exceeds ε, for ε = 25, 50, 100 m; censored at 600 s. Time is used because in closed loop the ground speed itself can be wrong.
- **D_ε (closed loop):** the true ground distance flown at T_ε.
- Deviation at 60, 120, 300 and 600 s. It counts as 1000 m once the estimator is beyond e_stop.
- True ground distance flown in 600 s.
- Per cell: paired HL ratios with 95 % CI (Wilcoxon on log ratios). Pairs censored in both are left out.

## Verdicts (pre-registered; `env1d_summary` prints them)

**V1. Replay bias, per estimator m:** the ratio T50 (m flying) / T50 (m in replay).
- **BIASED** if the median over cells of the HL ratio is ≤ 0.80 *and* the CI upper bound is < 1 in at least half of the cells.
- **unbiased** if that median is within [0.90, 1.10].
- **inconclusive** otherwise.
- Pilot expectation: kdall BIASED, E0 unbiased.

**V2. Closed-loop ranking, per estimator m against E0** (each flying its own flight):
- the median over cells of HL T50 (m) / T50 (E0);
- the number of cells where m is significantly better and significantly worse;
- the median HL ratio of the deviation at 600 s.

No threshold. This is the measurement that replaces the replay ranking.

**V3. Passive proxy, per estimator m:** the ratio T50 (m passive on E0's flight) / T50 (m flying).
- **valid** if the median over cells is within [0.90, 1.10].
- If valid, later dev rounds may compare many candidates as passive members of one closed-loop flight, with a final check in which each flies.

**Gate:** pipeline complete (every flight present or counted infeasible) and the three verdicts printed. A branch that ends early with no estimator beyond e_stop (the flight diverged) is counted and reported.

## What follows

| outcome | next step |
|---|---|
| kdall BIASED (pilot confirmed) | The envelope and every comparison of the paper come from closed-loop flights. The ENV1–ENV1c D_ε numbers are kept only as the replay reference that demonstrates the bias. A design stage for "ours" in closed loop follows, with its own criteria. |
| kdall unbiased | The pilot is not confirmed. The replay results stand, and the pilot is reported as a negative check. |

Nothing is tuned after the results.

## Smoke (Octave, before this file; seed 92101, light, 5 m/s, 120 s; one seed, disclosed)

All four main configurations run. E0-flown and kdall-flown flights equal the pilot's smoke exactly (code check).

Deviation at 120 s [m] of the flying estimator, with the true ground distance (commanded 600 m):

| flying | deviation | ground distance |
|---|---|---|
| E0 | 206 | 422 m |
| kd | 118 | 508 m |
| cons15 | 130 | 506 m |
| kdall | 46 | 641 m |

## Revision 1 (after all ENV1d flights, before any summary output was seen)

`env1d_summary` stopped with an error on a flight with an empty branch log. In closed loop a flight can **diverge** (non-finite state or ground speed > 50 m/s; `wpn_simulate`, criterion amendment 2), even before the loss, and its branch then logs nothing after that time. The criteria did not say how such a flight counts. Fixed in the summary code only (no flight re-run, no threshold changed), following the repository's convention that a diverged branch's later errors are infinite:
- every estimator on a diverged flight counts as beyond every ε from max(t_div − t_loss, 0) on, unless it exceeded ε earlier;
- its deviation at any later log time counts as e_stop (1000 m);
- diverged flights are counted per flying estimator, before and after the loss, and reported.
