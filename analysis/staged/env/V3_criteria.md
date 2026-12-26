# V3 criteria: E2 v3 = E2 v2 + loss smoothing (development gate)

Written 2026-11-30 before any V3 flight beyond the Octave pilot.

## Why

TD (`TD.md`):
- E2 v2's bad tail at W 50 is its **state at the loss**: O-init / E2 v2 is 1.70 on its 15 worst segments.
- There it drifts at 1.29 m/s in the first 10 s, against 0.33 m/s on all segments and 0.67–0.78 m/s for VB(s) on the same segments.
- Mostly strong wind with a long gust time constant.

Hypothesis: E2 v2's learned law (large σ, long T) makes its wind estimate noisy, so it is wrong at the instant of the loss.

## E2 v3 (`wpn_simulate` member `e2s`; uses no truth)

Everything as E2 v2, plus:
- **While GNSS is there:** its own wind estimate (mean + gust slots) is kept at each fix over the last **10 s** (CHECK: the window of O-init's best predictor, OHR / OB).
- **At the first missing fix of an outage** (when the vehicle sees the loss):
  - the wind is set to the mean of the kept estimates;
  - the gust slot is set to 0, with its law's stationary variance and no correlation;
  - the mean wind's variance is raised by the variance of the kept estimates.
- Nothing else changes. Nothing is tuned on the data.

## Flights (`s3_cells('e2s')`, `v3_jobs`; set `s3`; `env_matlab_run('v3')`)

- S3's 150 segments and seeds; E2 v3 only: **150 flights**, about 2.5 h on the user's MATLAB.
- The others are read from S3's and S3b's files (exact pairing).

## Rules (`v3_summary`, fixed now)

- **G-tail:** the 5 % quantile of E2 v3's L\* ≥ VB(s)'s, in strong wind **and** over all 150 segments, at both W. This is the weakness found in AP and TD.
- **G-noloss:** E2 v3 / E2 v2 (paired HL on L\*) ≥ 0.97 in ≥ 5 of the 6 (class, W) points.
- **G-honest:** E2 v3's ρ(60) in [0.67, 1.5] in ≥ 2 of 3 classes (as S3b's G1).

**V3 PASS = all three** → E2 v3 replaces E2 v2 as ours (then LH and the decisive runs use it).

**V3 FAIL** → E2 v2 stays; hypotheses only.

**Logged:**
- E2 v3 / best competitor;
- the 5 % and 10 % quantiles per class;
- the 10 s drift rate and L\* on TD's worst segments.

## Pilot (Octave; mechanics only)

- 3 segments (92651, 92701, 92751).
- **Checks:** the smoothing acts at both outages (`env.ls_n`); the shift `env.ls_dw` is finite; the flights enter the final pass; `v3_summary` reads the files.
- Octave does not reproduce MATLAB's flights number for number (`TD.md` session check), so no pilot number is judged.

## Pilot result (Octave, 2026-11-30; mechanics only, not judged)

- All 3 flights ran (1120–1303 s each) and entered the final pass.
- The smoothing acted at both outages (`env.ls_n`, e.g. 156.9 s and 671.8 s for seed 92651), with a finite shift of the wind estimate of 0.47–0.69 m/s.
- `v3_summary` reads the files (pilot files under S3's names; with 3 segments every rule prints FAIL, as expected).
- No pilot number is judged (Octave does not reproduce MATLAB's flights).
