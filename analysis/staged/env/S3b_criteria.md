# S3b criteria: E2 v2, its wind law from the observed wind (PLAN_v5 §8 option b; development gate)

Written 2026-11-30, after S3's FAIL (`S3.md`) and the user's choice of option (b) ("làm b đi"), before any S3b flight beyond the Octave pilot.

**The question.** S3 failed on honesty (G1, 1 of 3 classes) while passing L\* (G2, 6 of 6). Hypothesis H1: E2 fits its law on the filter's own **smoothed** wind estimate, which hides part of the wind's variance (WSC: a slow estimate gave q 0.015 against the true 0.08). S3b asks whether the same law, fitted on an **unsmoothed observation of the wind**, makes E2 honest without losing L\*.

## E2 v2 (as coded; bank member `e2o`)

Everything as E2 (`S3_criteria.md`), with one change: **what the law is fitted on.**
- **E2:** once a second at a GNSS fix, the filter's own wind estimate (mean + gust state).
- **E2 v2:** once a second, at the fix that owns a complete accelerometer block, the **observed wind**
  w_obs = v_GNSS − R(ψ̂) v_a,
  - v_GNSS: the GNSS velocity at the fix (NED);
  - ψ̂: the filter's heading at the fix;
  - v_a: the body-frame air velocity that **the filter's own drag model** gives for the block-mean specific force (accelerometer minus the filter's bias estimate), from inverting f = −(d₀ + D₁k v_a + |v_a| D₂k v_a)/m (`estimator/e2_air_velocity.m`, Newton; the same D₁, D₂, drag scale k as the EKF uses).
- The block mean averages the accelerometer's white noise; what is left (and the GNSS velocity noise) is white and is absorbed by the law's s_n² term. The filter's correlated accelerometer error state (vibration) is not subtracted: zero-mean, short; it adds to s_n² and to the short-lag σ.
- Same lags (1–300 s), window (900 s), refit every 10 s, floors, frozen at the loss. **No parameter is changed or tuned.**
- Code: `estimator/e1g_post.m` (`e2_obs` branch at the block end), `experiments/p2/e1g_params.m` (`e.e2_obs`, default false), `experiments/wpn/wpn_simulate.m` (member `e2o`).

## Flights (`s3_cells('e2o')`, `s3b_jobs`; set `s3`)

- **The same 150 segments and seeds as S3** (`data/s3_segments.csv`, dev block J 92651–92800), the same mission, truth and vibration groups.
- **Only E2 v2 is flown: 150 flights**, about 2.5 h on the user's MATLAB (S3: about 66 flights per hour).
- The other flyers are read from S3's files (`results/env/s3_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat`, already on the user's machine). Pairing per segment is therefore exact: the same wind, sensor seed and truth for every flyer.
- **Why not fresh segments.** S3's segments have been seen, but no setting of E2 v2 comes from them: the change follows the synthetic WSC result, and nothing is tuned. It is a development gate; the claims come from the calibration and test sets (S7, S8). Re-flying all competitors on fresh segments would cost about 18 h. This choice is disclosed.

## Reading (`s3b_summary`; `env_matlab_run('summarys3b')`)

As `s3_summary`, with E2 v2 in E2's place: final pass, per class, L\*_W (W = 20, 50 m), ρ(τ) at τ = 30, 60, 120 s.

## Rules (S3's, unchanged; fixed now)

- **G1, honesty:** E2 v2's ρ(60) in [0.67, 1.5] in at least 2 of the 3 classes.
- **G2, no loss in L\*:** E2 v2 / the best competitor (largest median L\* among E0 (PX4), IAE-R, IAE-R(s), VB, VB(s), per class and W; paired HL) ≥ 0.90 in at least 5 of the 6 points.

**S3b PASS = G1 and G2** → E2 v2 replaces E2 as "ours"; then S4 (the maps in 2D).

**S3b FAIL** → STOP; hypotheses only; the user chooses between (a) and (c) of PLAN_v5 §8 or a new option.

## Logged, not judged

- E2 v2 / E2 and E2 v2 / E1h q ×10 (paired HL, per class and W);
- the law of E2 v2 and of E2 at the entry (σ, T, q, s_n), per class;
- every flyer's ρ at every τ; the share entered; run time.

## Pilot (Octave, before the run)

**Segments:** seeds 92651 (light), 92701 (moderate), 92751 (strong), E2 v2 and E2 (re-flown on the current code for a like-for-like pair).

**Purpose (mechanics only, no judgment):**
- the observed-wind samples are formed and finite;
- the law is fitted and set in the Q;
- the mission runs;
- the run time;
- `s3b_summary` reads the files (tested on the pilot files).

## Pilot result (Octave, 2026-11-30; mechanics only, not judged)

- **Mechanics: OK.** All 6 flights ran and entered the final pass; E2 v2's observed-wind samples were finite, its law was fitted and set. Run time 1015–1173 s per flight (E2: 898–1064 s) in Octave.
- **`s3b_summary` reads the files** (tested on the pilot files under S3's names; flyers without files print NaN, as intended).
- **Laws at the entry, E2 v2 vs E2** (one flight per class, seeds 92651 / 92701 / 92751):

  | class | σ [m/s] | T [s] | q [m/s/√s] | s_n [m/s] |
  |---|---|---|---|---|
  | light | 0.58 vs 0.48 | 4 vs 3 | 0.038 vs 0.058 | 0.16 vs 0.09 |
  | moderate | 0.46 vs 0.43 | 3 vs 3 | 0.155 vs 0.150 | 0.10 vs 0.10 |
  | strong | 0.83 vs 0.77 | 7 vs 9 | 0.168 vs 0.170 | 0.44 vs 0.36 |

- **What this suggests (not a result).** On these three flights the two laws are close: the observed wind gives a slightly larger σ and s_n, but not the larger q that H1 predicts. In this filter the GNSS-aided wind estimate may not be slow enough for the smoothing to hide much. S3b's 150 flights decide; nothing is changed.
