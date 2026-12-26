# OS criteria: where is the room between E2 v2 and the bound? Drag or the state at the loss? (diagnosis)

Written 2026-11-30 before any OS flight beyond a two-flight mechanics pilot.

## Why

At long horizons, O-init (truth drag plus truth state at the final-pass loss) is 1.15–1.57× E2 v2's L\*, the most in strong wind (1.44–1.57; `LH_headroom_output.txt`). V3 (state smoothing) moved the tail a little; V4 (re-observation) did not fix the law. Before another fix, find which part holds the room.

## Oracles (`wpn_simulate` members, E2 v2 base; bound only, never an estimator)

| oracle | what it is |
|---|---|
| **O-drag** (`e2od`) | only the truth drag law at the calibration, as O-init's drag part |
| **O-state** (`e2ow`) | only the wind (10 s low-pass, gust 0), bias and tilt at the final-pass loss, as O-init's state part |

Settings and floors as O-init's (OB).

## Flights

- `s3_cells('osplit')`, `os_jobs`; `env_matlab_run('os')`.
- S3's 150 segments and seeds × 2: **300 flights**, about 4.5 h.
- Then `env_matlab_run('lhexport')`, which reads e2od / e2ow too.

## Reading (`experiments/ml/os_eval.py`, fixed now)

Per class and W (20, 50, 100, 200), paired HL of L\* with bootstrap 95 % CIs:
- O-drag / E2 v2;
- O-state / E2 v2;
- O-init / E2 v2;
- each part's share of O-init's log gain.

| label | condition |
|---|---|
| **DRAG** | O-drag's CI lower bound > 1.05 and its share ≥ 0.6 |
| **STATE** | the same for O-state |
| **BOTH** | both CI lower bounds > 1.05, neither share ≥ 0.6 |
| **NEITHER** | otherwise |

**Decision** on strong wind at W 100 and 200, where the room is:
- **DRAG** → the next fix is the drag (calibration on the run-up, or the drag estimated online).
- **STATE** → the next fix is the state at the loss (bias–wind separation, e.g. the event-triggered heading change the user allowed).
- **BOTH / NEITHER** → to the user.
