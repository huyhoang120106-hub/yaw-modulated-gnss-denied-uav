# Stage ENV0a result: estimator bank, baselines, yaw manoeuvres — **PASS** (7 of 7 checks, K7 reported)

Criteria: `ENV0a_criteria.md`. Revision 1 (ddb2ae1) was committed before any K flight finished.
- Flights: 36 on dev seeds 92101–92110, Octave 8.4.0, code ddb2ae1.
- Check: `checks/check_env0a.m`, run by `experiments/p2/env_chain0a.sh`.

| # | check | result | threshold |
|---|---|---|---|
| K1 | bank 'std' = in-loop E0, light, 10 seeds × 3 yaw branches | max \|Δe\| = **0 m** | < 1e-6 m |
| K2 | A0 (strapdown INS) drifts faster than A1 | median e_ins / e_std (120 s) = **28.8** [6.96, 108.9] | ≥ 2 |
| K3 | A2 (linear drag, still air), calm, truth = CB linear fit | median e_lin / e_std (120 s) = **0.09** [0.01, 0.15] | ≤ 1.5 |
| K4 | A3 (hold last wind), steady 5 m/s, σ_u 0 | median e_hold / e_std (120 s) = **0.88** [0.72, 1.40] | ∈ [0.67, 1.5] |
| K5 | Y1: heading at t_det + 10 s, rate limit | max error **0.00°**, max \|r\| **45.0°/s** | ≤ 2°, ≤ 47.25°/s |
| K6 | Y2: heading at t_det + 26 s, rate limit | max error **0.00°**, max \|r\| **45.9°/s** | ≤ 2°, ≤ 47.25°/s |
| K8 | yaw branch = separately flown flight (Y1, Y2; 3 seeds) | max \|Δe\| = **0 m** | < 1e-6 m |
| K7 | run time (report) | Y012 flight (3 branches × 600 s, 6 members): median **1965 s** [1770, 2012]; single-branch flight: median **778 s** [603, 849] (4 parallel Octave workers) | — |

## Reading (implementation checks, not results)

- Each baseline shows its known behaviour:
  - **A0** diverges as an unaided INS: 1.4–4.4 km at 120 s.
  - **A2** is very good where its assumptions hold (still air, linear drag). With that truth, A1's quadratic model is the wrong law, which explains 0.09.
  - **A3** matches A1 in steady wind without turbulence.
- The bank shares the sensor stream exactly (K1). The yaw branches are exact (K8). The finite manoeuvres respect the PX4 yaw-rate limit (K5, K6).
- **Disclosure (revision 1):** the first A0 implementation was not an INS. It was found by code review and replaced before any K flight finished. Its one smoke value is 1.75, and it is recorded in the criteria.
- **Seen in passing, not a result** (light wind, 10 seeds, Y0, deviation at 600 s):
  - E0 deviates 250–1150 m at 600 s.
  - kd is worse than E0 on some seeds (#3: 2451 m, #7: 2184 m).
  - cons15 and hold are often lower than E0.
  - lin is poor in real wind (its still-air assumption fails).
  - ENV1 (N = 50, all cells, paired CIs) decides. Nothing is changed in response to this.
- **Cost:** about 2000 s per Y012 flight in Octave on 4 workers. The ENV1 design (2350 Y012 flights) is therefore run in MATLAB R2022b by the user (official platform, CLAUDE.md), with ENV0a / ENV0b re-run there by `env_matlab_run('all')`. This Octave run is the cross-platform reference. The two platforms draw different random numbers (`rand_stream`), so the agreement is statistical.

## MATLAB R2022b run (official platform; user's machine, code 2f4ce0c, 2026-11-05)

`check_env0a` output, as sent by the user. **PASS on every check.**

| # | MATLAB | Octave (above) |
|---|---|---|
| K1 | 0 m | 0 m |
| K2 | 12.65 [5.42, 54.64] | 28.8 [6.96, 108.9] |
| K3 | 0.11 [0.04, 4.30] | 0.09 [0.01, 0.15] |
| K4 | 0.85 [0.65, 1.24] | 0.88 [0.72, 1.40] |
| K5 | 0.00°, 45.00°/s | 0.00°, 45.00°/s |
| K6 | 0.00°, 45.90°/s | 0.00°, 45.90°/s |
| K8 | 0 m | 0 m |
| K7, Y012 flight | **506 s** [461, 550] | 1965 s |
| K7, single branch | 193 s [154, 258] | 778 s |

- The two platforms draw different random numbers (`rand_stream`), so the per-seed values differ. The verdicts and the baselines' behaviour agree. MATLAB is about 3.9× faster per flight.
- Seen in passing (light wind, Y0, deviation at 600 s, 10 seeds; not a result): kd ends above E0 on 7 of 10 seeds (e.g. #4: 1995 against 195 m), and cons15 is often the lowest. This is the same pattern as in the Octave run. ENV1 decides.
