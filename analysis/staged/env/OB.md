# OB result: decision A, the bound direction (by the fixed rule); 2026-11-30

- Criteria: `OB_criteria.md` (4fdca22, before any flight; pilot 26b2e4b).
- Run: the user's MATLAB, 300 flights. Output: `OB_output.txt`.

## Verdict

- **Labels in 6 points:** A (R1's CI upper bound < 2) in **4**; B, C and D in 0. The two points without a label are light and moderate wind at W 50 (R1 1.95 [1.64, 2.30] and 1.76 [1.47, 2.13]).
- **OB decision: A, the bound direction, on to S4.**

## Findings (from `OB_output.txt`)

| class | W | O-init / best competitor (R1) | O-init / E2 v2 (R2) | E2 v2 / best | O-full / O-init (lower bound) |
|---|---|---|---|---|---|
| light | 20 | 1.46 [1.23, 1.74] | 1.16 [1.06, 1.28] | 1.19 | 5.03 |
| light | 50 | 1.95 [1.64, 2.30] | 1.27 [1.13, 1.46] | 1.38 | 4.17 |
| moderate | 20 | 1.26 [1.11, 1.53] | 1.04 [0.92, 1.16] | 1.21 | 5.39 |
| moderate | 50 | 1.76 [1.47, 2.13] | 1.14 [0.94, 1.41] | 1.47 | 4.83 |
| strong | 20 | 1.24 [1.07, 1.43] | 1.15 [1.06, 1.25] | 1.10 | 4.60 |
| strong | 50 | 1.68 [1.38, 1.98] | 1.38 [1.21, 1.60] | 1.17 | 4.48 |

1. **Perfect knowledge at the loss buys at most about 1.2–2.0× over the best competitor.**
   - R1 is 1.24–1.46 at W 20 and 1.68–1.95 at W 50.
   - No point reaches 2 (B or C).
2. **E2 v2 is already close to that bound.**
   - O-init / E2 v2 is 1.04–1.38; in moderate wind its CI includes 1.
   - Of the room between the best competitor and the bound (on a log scale, from separate paired ratios, so approximate), E2 v2 takes at W 20:
     - about 83 % in moderate wind (1.21 against 1.26);
     - about 45 % in light (1.19 against 1.46) and strong wind (1.10 against 1.24).
3. **The wind after the loss dominates the error.**
   - Knowing it (O-full) multiplies L\* by at least 4.2–5.4 over O-init in every point.
   - These are lower bounds: O-full is censored in 2–54 % of flights.
   - This is the part no estimator without new information can recover.
4. **Mechanics.**
   - The oracles acted at the final-pass loss: O-init's wind error 0.71 m/s there, the gust part; O-full's 0 throughout.
   - No file was missing.

## What it supports, and what it does not

- **Supports:** a decisive (≥ 2×) win on L\* by a better state estimate at the loss is not available on this setup for estimators that dead-reckon as E2 v2 does. The error is dominated by the wind after the loss.
- **Does not claim:**
  - a physical limit for every algorithm (O-init bounds estimators with E2 v2's post-loss model);
  - a test-set result (development segments).
- **Consistent with AP** (`AP.md`, H2): no feature known at the loss carried the bad tail.
