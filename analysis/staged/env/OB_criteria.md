# OB criteria: the oracle-based performance bound on the current setup (diagnosis, not a claim)

Written 2026-11-30, before any OB flight beyond the Octave pilot. The user agreed ("oke làm đi") after the review of the plan
(three layers: benchmark → oracle-based performance bound → safety-distance prediction, S4).

## The question

How much better than the competitors could **any** improvement of the state estimate at the loss make the final pass,
on the current mission, segments and measure? And how much of the error is due to the wind after the loss?

**Name.** "Oracle-based performance bound", not "physical limit": O-init bounds estimators that dead-reckon the way
E2 v2 does after the loss (the same post-loss models). A method with a better post-loss wind prediction is not bounded
by it. O-full gives the reference for that part.

## The two oracles (measurement only, never an estimator; `wpn_simulate` members `e2oi`, `e2of`)

Both are **E2 v2** (`e2o`, S3b), changed only as follows.

| | what it is given from the truth | when |
|---|---|---|
| **O-init** (`e2oi`) | the truth drag law (per unit mass, at its mass), in place of its own calibration; drag scale 1 with the floor uncertainty | at the calibration (the figure-eight after the return) |
| | the wind = the truth's 10 s low-pass (the best predictor of the coming wind), gust state 0; the accelerometer bias and the tilt = the truth; the covariance they imply (no correlation with the other states, floors 1e-4 m²/s², 1e-8 rad², 1e-6 m²/s⁴; the gust state at the stationary variance of its own gust law) | at the **final pass's loss** (the second outage: the first GNSS fix missing after the vehicle crosses the edge) |
| | **nothing after it**: it dead-reckons with its own filter, its own wind law (σ, T, q) and its own vibration-noise model | |
| **O-full** (`e2of`) | everything O-init has, plus the truth wind (mean slot = truth, gust slot 0, no correlation, floor 1e-4 m²/s²) written into the filter **at every step** of the final pass's outage | the whole final pass |

- The settings and floors are those of OHR's `e1ho_dwb` (CE's ceiling), unchanged.
- **Difference from CE's oracle:** CE's acted at the first loss (`k == k_loss`). On the NM mission the judged pass is the second outage; OB's oracles act at **that** loss (`oracle.final`).
- No threshold, stop rule, flight condition or distance definition is changed.

## Flights (`s3_cells('oracle')`, `ob_jobs`; set `s3`; `env_matlab_run('ob')`)

- **The same 150 segments and seeds as S3 / S3b** (`data/s3_segments.csv`, dev block J 92651–92800), the same NM mission, truth drag law (tdb2a), vibration groups.
- 2 oracles × 150 = **300 flights**, about 4.5 h on the user's MATLAB (S3: about 66 flights per hour).
- E2 v2 and the competitors are read from S3b's and S3's files: same wind, sensor seed and truth per segment.

## The measure (`ob_summary`; `env_matlab_run('summaryob')`)

- **L\*_W** (W = 20, 50 m): the distance from the entry until the **true** error first exceeds W/2, as S3 / S3b (floor 1 m).
  If it never does in the logged pass, L\* = the end of the pass, and the flight is counted **censored** (printed).
- **Not SD.** SD stops each flyer by its own covariance; the oracles' covariance is set artificially at the floors, so their own-bound stop has no meaning. The bound is on the true error only.
- Per class (light / moderate / strong) and W, paired Hodges–Lehmann ratios with 95 % CIs (`wsr_hl` on log ratios):
  - **R1 = O-init / best competitor** (largest median L\* among E0 (PX4), IAE-R, IAE-R(s), VB, VB(s) in that class and W);
  - **R2 = O-init / E2 v2**.
- Logged: E2 v2 / best; **O-full / O-init** (the error due to the wind after the loss); censored shares; the oracles' wind error at and through the final-pass loss (mechanics check: O-full's maximum should be about 0).
- If many oracle flights are censored, R1 and R2 are **lower bounds** of the ratio; this is stated with the result.

## Decision rules (fixed now; thresholds as proposed by the user, gap and overlap closed)

Labels per (class, W) point:
- **C:** R1 ≥ 3.
- **B:** R1 ≥ 2 and R1's CI lower bound > 1.5.
- **A:** R1's CI upper bound < 2.
- **D:** R2's CI upper bound < 1.15 (E2 v2 is already close to the bound).

Decision: the first that holds in **at least 4 of the 6 points**, in this order:
1. **C** → keep searching for a better estimator.
2. **B** → re-examine where the estimator can improve (O-init vs E2 v2, and which part).
3. **A or D** → the bound direction: on to S4 (safety-distance prediction).
4. Otherwise → no conclusion; to the user.

The ratios are decision thresholds agreed with the user, not physical laws.

## What OB does not claim

- Not a physical limit for every possible algorithm (see "Name").
- Development segments (seen in S3); the claim-grade bound is re-measured on the calibration / test sets (S7, S8).

## S4 metric (recorded now, used when S4's criteria are written)

With D_actual = L\* and D_pred = the safe distance predicted before the loss:
- E_cal = (1/N) Σ |D_pred − D_actual|, also split into the over-optimistic part (D_pred > D_actual) and the conservative part;
- coverage = share with D_actual ≥ D_pred;
- over-optimism rate = share with D_pred > D_actual (the main safety number).

## Pilot (Octave, before the run; mechanics only, not judged)

- 3 segments (seeds 92651 light, 92701 moderate, 92751 strong) × 2 oracles.
- **Checks:**
  - the flights run and enter the final pass;
  - the oracle acts at the final-pass loss (`env.ewf0` set; O-full's `env.ewfmax` about 0);
  - `ob_summary` reads the files.
- No ratio from the pilot is reported.

## Pilot result (Octave, 2026-11-30; mechanics only, not judged)

- **Mechanics: OK.** All 6 flights ran and entered the final pass.
- **The oracle acts at the final-pass loss:** `env.ewf0` is set in all 6 (the loss 424–515 s after the first one).
  - O-init: wind error right after the oracle 0.45–1.16 m/s. This is the gust part the 10 s low-pass leaves out, as intended; it then grows by itself.
  - O-full: wind error 0 at and through the loss (`ewfmax` 0) in all 3.
- **Censoring is expected for O-full at W 50** (its true error stayed below 25 m over the logged pass in part of the pilot): its ratios will be lower bounds.
- **`ob_summary` reads the files** (pilot files under S3's names; flyers without files give NaN, as intended).
- Run time 964–1916 s per flight in Octave (E2 v2's S3b pilot: 1015–1173 s).
- No ratio from the pilot is reported.
