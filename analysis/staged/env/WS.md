# WS result: ROOT CONFIRMED; no prediction room (PLAN_v5 S0; measured wind, no flight; 2026-11-28)

Criteria: `WS_criteria.md` (f7d5a9e, committed before any run on measured segments). Output: `WS_output.txt`.
- **Data:** 7476 quality-passed dev segments.
  - Sources: ASIT 2955, MoTUS 2852, WFIP2 z21 1669; the WFIP2 dev build was still running, so this is the set at the time of the run.
  - Classes: light 4345, moderate 2424, strong 707.
- **The loss:** at 1000 s in each segment, with 600 s of history.
- **The stand-in estimate:** τ_e 3 s, σ_n 0.5 m/s.

## Verdict by the fixed rules

| class | n | R1: M / best at 120 s (HL [95 % CI]) | ρ(120) M | ρ(120) S1 |
|---|---|---|---|---|
| light | 4345 | 0.99 [0.98, 1.00] vs S1: no | 1.12 | 1.46 |
| moderate | 2424 | 0.97 [0.96, 0.98] vs S1: no | 1.15 | 1.76 |
| strong | 707 | 0.98 [0.96, 1.00] vs S1: no | 1.02 | 1.59 |

- **R2 (honesty): PASS.** M is within [0.67, 1.5] in every class; S1 is outside in all three.
- **R1 (prediction): FAIL.** M is only 1–3 % better than the best baseline (S1), not the 10 % required.
- **WS: ROOT CONFIRMED, without prediction room.**

## What the numbers say

1. **The wind's future cannot be predicted much better than a decent single-scale model does.**
   - Holding the current estimate (B1) is about twice as bad: at 120 s, 106 m against 53–58 m for B2, S1 and M.
   - Beyond that, the multi-scale law adds only 1–3 % to the mean.
   - This is the user's premise, measured: the error from the unknowable wind change sets the floor.
2. **The spread can be known.**
   - The single-scale model with a fixed mean random walk (E1h's structure) is overconfident, and more so with the horizon: ρ 1.35 at 30 s and 1.90 at 300 s.
   - The multi-scale law fitted on the 600 s before the loss stays near honest: ρ 1.13–1.25 across horizons.
   - By source at 120 s: WFIP2 S1 1.87 against M 1.22; ASIT 1.51 against 1.05; MoTUS 1.51 against 1.15.
3. **M stays slightly overconfident** at the shortest and longest horizons (ρ 1.23 at 30 s, 1.25 at 300 s). The 600 s history cannot separate the slowest layer well; the 300 s layer is often fitted near zero.

## What follows by PLAN_v5 Section 8 (written before the result)

The plan's row "RC NO ROOM"-like case applies to the wind part. E2's aim is **C1 / C2 (an honest uncertainty, then the safe-distance chain)**, not a longer L\*. C3 is expected at parity.

WS supports C1's base:
- a filter's long-horizon uncertainty can be made honest from the vehicle's own pre-loss data;
- the single-scale structure used today cannot do it.

**Limits of WS:**
- **Wind only.** The vehicle's own errors (IMU, drag) and the real estimator are left out. The stand-in estimate is a filtered truth plus noise; sensitivity cases are below.
- **One loss time per segment.**
- **Dev data only.**
- **Two later script fixes** (2026-11-28): memory streaming, and a floor in the structure-function fit. Neither changes the main case's computation; the floor only matters for σ_n = 0.

## Sensitivity (logged, not judged)

See below; filled when the runs finish.
