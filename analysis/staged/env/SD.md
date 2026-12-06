# SD result: FAIL (R1 safer 0/6, R2 farther safely 4/6); S3b diagnosis; 2026-11-30, user's MATLAB

Criteria: `SD_criteria.md`. Output (with the S3b diagnosis): `SD_output.txt`. Ours = E2 v2 (S3b PASS, as fixed in the criteria).

## Verdict (VERIFIED)

- **R1, safer: FAIL, 0 of 6.** E2 v2's danger rate is above 10 % in 3 points. It is below every competitor's in only 1 point (strong W 50, 30.0 against 30.6–91.1 %), and there it is above 10 %.
- **R2, farther safely: PASS, 4 of 6.** Mean safe distance / best competitor: 1.12, 1.24 (light W 20, W 50), 1.04, 1.23 (moderate), 0.96, 1.22 (strong). The paired HL shift is above 0 in all 6 points; the ratio misses 1.10 in moderate W 20 and strong W 20.
- **SD FAIL.** STOP: hypotheses and checks below, the user decides.

## Findings (VERIFIED, from `SD_output.txt`)

1. **Danger rate of E2 v2** (light W 20 / W 50, moderate, strong): 6.0 / 6.0, 8.0 / 14.0, 16.0 / 30.0 %.
   - Far below E0 (PX4-style filter with its own bound): 57.9–91.1 %.
   - **Not below VB / VB(s) in light and moderate wind:** they have 0–2 %, but they stop earlier (median 42–43 m against E2 v2's 48–49 m at W 20).
   - In strong wind at W 50, it is the lowest of the five competitors' set: 30.0 against 30.6–46.0 %. Only E1hd (not a competitor) is lower, 2.0 %.
2. **The autopilots' default time limits (E0 filter):**
   - ArduPilot's 30 s: danger 86.1–100 % in every point.
   - PX4's 5 s: danger 8.9–38.9 % for a mean safe distance of only 17–35 m.
3. **At equal danger (each flyer scales its own bound, danger ≤ 5 %, in-sample, grid 0.5 … 4 with steps of 0.5 around 1):** E2 v2 / best competitor 0.67, 0.89, 0.60, **1.18**, 0.90, 0.80 (computed from the printed metres: 28/42, 80/90, 26/43, 80/68, 26/29, 56/70). Ahead only in moderate W 50.
4. **Why E2 v2 is more honest than E2 (S3b diagnosis):**
   - Its **errors are smaller:** paired |e| ratio E2 v2 / E2 0.89–0.97 at 30/60/120 s in light and moderate wind, 0.96–1.00 in strong wind.
   - Its **covariance is unchanged:** √trace P ratio 0.98–1.04.
   - Its **q is unchanged per segment:** paired median 0.99, higher in 50–57 % of segments.
   - **S3's H1 (smoothing makes q too small) is refuted** by this.
5. **The W 20 decision falls early:** the median stop distances at W 20 are 42–49 m, i.e. roughly 8–10 s at the 5 m/s mission speed. W 50: 89–122 m.

## Hypotheses (NOT checked) and the check for each (`sd_sweep`, no flights)

- **Ha. At W 20 the decision is made in the first ~10 s, where the long-horizon wind law (q) hardly matters.** What decides it is the error and the bound at the entry and in the first seconds, where VB / IAE are more conservative. Check: `sd_sweep` (3), the median |e| and own bound at the entry and at 10 s, per flyer.
- **Hb. Part of the danger is first passage.** The bound is pointwise (5 % at the stop moment), but danger counts any moment before the stop, so even an honest filter exceeds 5 %. Check: `sd_sweep` (2), danger at the stop against at any moment.
- **Hc. The coarse grid penalises E2 v2.** Its danger is 6.0 % at c = 1 in light wind, just above 5 %, so the grid forces it to c = 1.5. Check: `sd_sweep` (1), c in steps of 0.05.
- **Hd. Strong wind:** every competitor has danger ≥ 10 % at W 20 (10.0–73.3 %) and ≥ 30.6 % at W 50; only E1hd is lower (6.0 / 2.0 %). The cause is not the wind law alone. Not checkable from these files.

## What is not concluded

- No statement that E2 v2 is "safer" than VB or IAE. On this data it is not.
- No statement about the autopilots themselves: the time limits were applied to our PX4-style E0 filter, not to PX4 or ArduPilot software.

## The three checks (`sd_sweep`, `SD_sweep_output.txt`; 2026-11-30)

**Hb, first passage: REFUTED (VERIFIED).** E2 v2's danger at the stop moment is nearly its danger at any moment: 6.0/6.0, 6.0/6.0, 8.0/8.0, 12.0/14.0, 16.0/16.0, 26.0/30.0 %. The danger is the error at the stop itself, not earlier crossings.

**Hc, coarse grid: PARTLY (VERIFIED).** On the fine grid, E2 v2 / best competitor at equal danger (computed from the printed metres):

| class, W | danger ≤ 5 % | danger ≤ 10 % |
|---|---|---|
| light 20 | 43 / 51 = 0.84 | 51 / 51 = 1.00 |
| light 50 | 106 / 97 = 1.09 | 113 / 97 = 1.16 |
| moderate 20 | 39 / 46 = 0.85 | 52 / 47 = 1.11 |
| moderate 50 | 85 / 79 = 1.08 | 98 / 81 = 1.21 |
| strong 20 | 31 / 38 = 0.82 | 34 / 39 = 0.87 |
| strong 50 | 59 / 70 = 0.84 | 73 / 72 = 1.01 |

The grid hid E2 v2's lead at light W 50. At 5 % it still trails at W 20 in every class and in strong wind.

**Ha, W 20 decided in the first ~10 s: CONFIRMED, and the mechanism is seen (VERIFIED).**
- At the entry every flyer has the same own bound, 5.1 m (5.2 m for E1hd in strong wind).
- At 10 s, E2 v2's own bound is **smaller** than VB's: 11.0 / 11.5 / 11.8 against 13.1 / 13.2 / 13.0 m (ratios 0.84 / 0.87 / 0.91).
- The median true errors at 10 s, E2 v2 against VB, are 5.6 / 4.6 / 6.6 against 4.9 / 5.2 / 8.0 m (ratios 1.14 / 0.88 / 0.82). So in light wind E2 v2 has a larger error under a smaller bound. In moderate and strong wind both are smaller.
- **The decisive evidence is the bound each flyer needs for ≤ 5 % danger at W 20, taken at 10 s** (own bound × its c, from the two outputs):
  - light: VB 0.8 × 13.1 = 10.5 m against E2 v2 1.1 × 11.0 = 12.1 m;
  - moderate: VB 0.9 × 13.2 = 11.9 m against E2 v2 1.15 × 11.5 = 13.2 m;
  - strong: VB 1.2 × 13.0 = 15.6 m against E2 v2 1.35 × 11.8 = 15.9 m.
- In every class, VB reaches the same safety with a smaller bound. **Its bound separates the risky flights from the safe ones better in the first seconds.** This is an inference from medians and c, so it is checked directly below.

**What it means (HYPOTHESIS, not checked):**
- E2 v2's mechanism, a wind law over lags of 1–300 s, sets the long-horizon growth. In the first ~10 s the error comes from what the filter does not know at the moment of the loss, chiefly its velocity and wind estimate errors.
- VB and IAE adapt their noise to each flight's own residuals, so their early bound follows the flight.
- **Check:** per flight, the rank correlation between the own bound and the true error at 10 s and at 30 s, per flyer.

**Also seen (VERIFIED, not a competitor):** E1hd, the earlier assembled design with the rehearsal drift correction, has the lowest danger at W 50 in every class (2.0 %). It has the largest equal-danger distance at moderate and strong W 50 (94 and 83 m), but not at light W 50 (69 m, against E2 v2's 106).

## The rank check (`SD_rank_criteria.md`, `SD_rank_output.txt`; 2026-11-30): option A DROPPED by its rule

**VERIFIED:**
- **He is refuted.** E2 v2's own bound ranks the flights by their true error *better* than every competitor's (IAE-R, IAE-R(s), VB, VB(s)).
  - Spearman at 10 s: 0.31 / 0.21 / 0.20 (light / moderate / strong), against the competitors' best 0.21 / 0.08 / 0.14.
  - Spearman at 30 s: 0.50 / 0.44 / 0.24, against 0.19 / 0.09 / 0.26.
  - It is ahead in 5 of these 6 cells; strong wind at 30 s is the exception (0.24 against IAE-R's 0.26).
- E2 v2 also ranks better than E2: 0.23 / 0.03 / 0.11 at 10 s.
- E0 (PX4-style) has the highest correlation at 10 s: 0.47 / 0.54 / 0.33. Its errors are large and very unequal across flights (median |e| at 10 s 17.8–20.1 m), which makes them easy to rank.
- **All the correlations are weak** (|ρ_s| ≤ 0.54). In the first seconds, no filter's bound says much about which flight is in trouble.

**What it means:**
- **VERIFIED:** the W 20 gap at equal danger is not the bound's ranking.
- **HYPOTHESIS (not checked):** it is the tail. Equal danger at 5 % is set by the few worst flights: the 95th percentile of |e| / own bound at the stop. E2 v2 needs c 1.10–1.35 at W 20 where VB needs 0.80–1.20. Its worst ~5 % of flights are further outside its bound in the first seconds, while on the bulk it ranks better.
- **Check:** the 95th percentile of |e| / r95 at 10 s per flyer.

**Decision taken (the user asked me to decide):** A is dropped by the pre-written rule. **Go with B**:
- the claim as it stands;
- S4 next, with E2 v2;
- the W 20 and strong-wind gaps reported as limits;
- the tail check folded into S4's reading, so no separate round.
