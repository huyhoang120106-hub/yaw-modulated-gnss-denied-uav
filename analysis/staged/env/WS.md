# WS result: ROOT CONFIRMED (conditional on the stand-in estimate, see Sensitivity); no prediction room (PLAN_v5 S0; measured wind, no flight; 2026-11-28)

Criteria: `WS_criteria.md` (f7d5a9e, committed before any run on measured segments). Output: `WS_output.txt`.
- **Data:** 7476 quality-passed dev segments of the first build (fixed grid; kept as `results/wd_grid_v1`; the bank was later rebuilt with random non-overlapping starts).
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

## Sensitivity (logged, not judged; `WS_output_<case>.txt`)

The segment set grew while the WFIP2 dev build ran: 7884–8797 segments per case.

**ρ(120) and M / S1 at 120 s:**

| case | light: S1 / M | moderate: S1 / M | strong: S1 / M | M / S1 at 120 s (HL) |
|---|---|---|---|---|
| main (τ_e 3 s, σ_n 0.5) | 1.46 / 1.12 | 1.76 / 1.15 | 1.59 / 1.02 | 0.97–0.99 |
| τ_e 1 s | 1.70 / 1.12 | 2.26 / 1.14 | 2.23 / 0.99 | 0.95–0.99 |
| σ_n 1.0 | 1.44 / 1.21 | 1.72 / 1.21 | 1.55 / 1.00 | 0.97–0.99 |
| **τ_e 10 s** | 1.21 / 1.28 | 1.29 / 1.30 | 1.01 / 1.12 | 0.96–0.99 |
| **σ_n 0** | 0.81 / 1.02 | 1.04 / 1.06 | 0.79 / 0.86 | 0.95–0.98 |

**This qualifies the verdict.**
- **Where the gap holds:** M's honesty advantage over S1 holds when the vehicle's wind estimate is fast and noisy (τ_e ≤ 3 s, σ_n ≥ 0.5 m/s).
- **Where it vanishes:**
  - with a slow estimate (τ_e 10 s), both are overconfident at short horizons (about 1.8 at 30 s) and about equal at 120 s;
  - with a noiseless estimate (σ_n 0), S1 is already honest or under-confident at 120 s.

  S1's overconfidence in the main case comes, at least partly, from fitting a single layer to a noisy estimate's short lags.
- **The prediction gain** stays small in every case (1–5 %).

**So WS confirms the root only conditionally on the stand-in estimate.** The decisive check is E2 inside the real estimator, in the 2D simulator (PLAN_v5 S3). There the estimate is what the filter actually produces.

## Logged variant S2: E2's two-slot law (2026-11-28, after the verdict; `WS_output_s2.txt`)

**S2** is one Gauss-Markov gust layer plus a mean random walk, both fitted on lags 1–300 s. This is the form E2 takes inside the real filter, whose wind has two slots.

**The run.** It was rerun on `results/wd_grid_v1` once that build was complete (8797 segments: WFIP2 2990), so the verdict lines of this rerun are not the judged ones. Its rule outcome is the same (R1 FAIL, R2 PASS).

**ρ at 30 / 60 / 120 / 300 s:**

| class | S1 | M | S2 |
|---|---|---|---|
| light | 1.31 / 1.36 / 1.48 / 1.77 | 1.25 / 1.17 / 1.13 / 1.31 | 1.26 / 1.16 / 1.17 / 1.22 |
| moderate | 1.36 / 1.50 / 1.84 / 2.36 | 1.16 / 1.15 / 1.16 / 1.35 | 1.14 / 1.13 / 1.15 / 1.18 |
| strong | 1.45 / 1.39 / 1.54 / 2.08 | 1.23 / 1.07 / 0.99 / 1.00 | 1.17 / 1.06 / 1.08 / 1.03 |

**Reading:**
- The two-slot law is about as honest as the four-layer one, and more so at 300 s.
- Its mean prediction is the same as M's (1–3 % better than S1).
- So E2's two-slot form in the filter carries WS's result, under the same stand-in-estimate condition.
