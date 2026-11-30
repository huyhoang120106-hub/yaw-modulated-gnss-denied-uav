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
