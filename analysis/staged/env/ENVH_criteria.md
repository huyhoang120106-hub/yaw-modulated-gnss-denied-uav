# ENV-H criteria (diagnosis): where does the position error come from after the loss?

Committed before any ENV-H result. One smoke flight (set `envhsmoke`) checks only that the code runs and reproduces ENV-G. It is not read as a result.

This is a **diagnosis** in Octave (cloud) on dev seeds. It has no gate and changes no estimator.

## Why

ENV-G, ENV1b and ENV1c: no variant of ours (kd, kdgm, khgm) beats kdall. The user asked for the root of the problem, not another add-or-remove change.

After the loss the drone has no ground reference:
- the drag model gives the air velocity;
- the ground velocity is the air velocity plus the wind.

So the position error splits into an air-velocity part and a wind part. Only the air-velocity part comes from a model that an algorithm can correct. This stage measures which part dominates, before any new design.

## Run

- The ENV-G flights of **E0 and kdall**, flown again: the same 7 winds, seeds 92101–92108, closed loop, 5 m/s, 300 s branch.
- 112 flights (`envh_cells`, `envh_jobs`).
- The only change is an extra log (`o.env.sw`, main filter, 1 Hz). It uses the truth for logging only, so the flights are identical to ENV-G.
- khgm is not included: its flying output is a mixture with no single wind state.

## Revision 1 (2026-11-13, before any ENV-H result)

The container was restarted while the first ENV-H run was going. `results/` (all ENV-G flight files and the wind data) and Octave were lost; no ENV-H result had been read.

Restored:
- Octave from the package manager (GNU Octave 8.4.0);
- the WFIP2 moderate records, rebuilt with `experiments/p2/wfip2_records.py` from the b0 files of the 51 moderate calibration/dev days (Wind Data Hub);
- the MoTUS caches, re-downloaded with `experiments/p1/motus_fetch.py`.

V0 cannot compare with the ENV-G flight files any more, since they are gone. It is replaced by:
- **V0 (revision 1):** `envg_summary`, run on the ENV-H files (linked under the ENV-G names), prints for every cell the same E0 and kdall medians as the committed `ENVG_summary_output.txt`, at the printed precision: T50, e300, along-track error at 120 s, speed ratio, coverage (`experiments/p2/envh_v0.py`).
- This checks the rebuilt wind data and the reinstalled Octave as well as the code.

If V0 fails, the result is INCONCLUSIVE, as before. Nothing else changes.

## The split (main filter, at time t after the loss)

With e the position error, ep0 = e at the loss and ew0 = the wind error at the loss:

| part | definition | can an algorithm reduce it? |
|---|---|---|
| (1) air | ∫ (air-velocity error) dt, integrated every filter step | yes: drag / airspeed model |
| (2a) wind at the loss | ew0 · t | yes, in the GNSS phase: wind estimate at the loss |
| (2b) wind change | ∫ (wind error) dt − ew0 · t | only by following a wind change that no sensor sees directly |
| (3) corrections | e − ep0 − (1) − ∫ (wind error) dt | position corrections of the filter, discretisation |
| (0) initial | ep0 | — |

Readings:
- **norm share** s = |part| / sum of the five norms;
- **cancellation** κ = |e| / sum of the norms (κ < 1: parts cancel each other);
- **wind tracking** ρ = 1 − |(2b)| / |∫ (true wind change) dt| (1: the filter follows the wind change; 0: it holds the wind).

They are read at the flight's own **T50** (the first second with |e| ≥ 50 m, primary) and at 60, 120 and 300 s. For each, the median over flights is reported with a distribution-free 95 % CI (order statistics).

## Checks and decision (fixed now)

| check | condition |
|---|---|
| V0 reproduction | revision 1: per-cell E0 / kdall medians equal the committed ENV-G output (see above) |
| V1 the split explains the error | median share of (3), kdall at T50, pooled, ≤ 0.20 |

If V0 or V1 fails, the result is **INCONCLUSIVE**.

Otherwise, for **kdall flying, at T50, pooled over the turbulent cells** (Dryden 0.5 and 1.0, von Kármán 0.5, light, moderate; calm and steady are reported only, since their wind does not change):

| median share | root | direction (proposed to the user, not started) |
|---|---|---|
| (2b) ≥ 0.50 | the wind change after the loss: an information limit | estimate what is measurable, bound what is not (wind statistics, predictor, return) |
| (1) ≥ 0.50 | the air-velocity / drag model | drag identification (yaw excitation) |
| (2a) ≥ 0.50 | the wind error already present at the loss | separate wind and drag in the GNSS phase |
| none | mixed | reported; the user decides |

The same readings are reported for E0, per cell and at the fixed times. If kdall's median κ is below 0.5 that is reported: its accuracy would then come from parts cancelling (for example the large drag scale against the wind error), which is the ENV-F mechanism.

Code:
- `wpn_simulate.m`: the `o.env.sw` / `ep0` / `ew0` / `wt0` log;
- `envh_cells`, `envh_jobs`, `envh_summary`.
