# ENV-D criteria (diagnostic pilot): who flies the vehicle after the loss?

Committed before any ENV-D flight except the one smoke set described at the end. A **pilot** in Octave (cloud), dev seeds. It decides whether a full MATLAB stage is worth running. It has no gate.

## Why

Every comparison so far (ENV1, ENV1b, ENV1c) is an **open-loop replay**: the controller flies on the true state, and all estimators only listen. Published outage studies do the same. They cut GNSS from a flight that was still flown with GNSS, or they simulate with the autopilot on the true or GNSS-aided state.

In a real total loss, the controller flies on the estimate. The estimate's error then changes the trajectory, which changes what the sensors see. Two things could differ from the replay:
1. the size of each estimator's error;
2. the ranking, or the size of the gap, between estimators.

## Design

Winds: light (MoTUS) and moderate (WFIP2), 5 m/s, heading held, 300 s after the loss. Seeds 92101–92108, so N = 8 per wind. Three flights per (wind, seed), with the same wind and sensor noise:

| flight | controller on | estimators logged |
|---|---|---|
| T | truth (replay, as ENV1–1c) | E0, kd, kdall (passive) |
| E | E0-std (closed loop) | E0 (flying), kdall (passive) |
| K | kdall (closed loop) | kdall (flying), E0-std (passive) |

Code: `env_run` cell fields `ctrl`, `main`, `bank`; `wpn_simulate` `opt.env.main`, member `stdp`; `envd_cells`, `envd_jobs`.

## Metrics

- **T_ε:** the time after the loss at which |estimate − truth| first exceeds ε, for ε = 25 and 50 m. Censored at 300 s. Time is used, not distance: in closed loop the ground speed itself can be wrong.
- e at 60, 120 and 300 s.
- True ground distance flown in 300 s (nominal: 1500 m).

## Readings (paired by seed, HL ratio with 95 % CI over the 16 pairs; reported, no gate)

| | ratio | question |
|---|---|---|
| R_open | T50 kdall / E0, both in flight T | the replay answer |
| R_own | T50 kdall (flight K) / E0 (flight E) | the real answer: each flies its own flight |
| A_E0 | T50 E0 (flight E) / E0 (flight T) | does flying on E0 change E0's error? |
| A_kdall | T50 kdall (flight K) / kdall (flight T) | the same for kdall |
| P_kdall | T50 kdall passive (flight E) / kdall flying (flight K) | does a passive estimate depend on who flies? |
| P_E0 | T50 E0 passive (flight K) / E0 flying (flight E) | the same for E0 |

Interpretation, fixed now:
- **Replay is valid** if A_E0, A_kdall, P_kdall and P_E0 all have CIs containing 1, and R_own is within 20 % of R_open.
- **Replay is biased** if any of them has a CI excluding 1. Then the open-loop numbers of ENV1–1c do not describe a real loss. A full closed-loop stage on MATLAB follows, with its own criteria.

## Smoke (Octave, before this file; seed 92101, light, 120 s; one seed, disclosed)

e at 120 s [m]:

| flight | E0 | kdall | distance flown |
|---|---|---|---|
| T (truth) | 162.5 | 34.5 | 600 m |
| E (E0 flies) | 206.4 (flying) | 116.5 (passive) | 422 m |
| K (kdall flies) | 94.3 (passive) | 46.2 (flying) | 641 m |

Flight T equals the ENV1b / ENV1c smoke exactly (code check). In this one flight, the passive errors depend strongly on who flies, and the E0-flown vehicle covers 30 % less ground than commanded.
