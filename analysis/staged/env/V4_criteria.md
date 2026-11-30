# V4 criteria: E2 v4 = E2 v3 + re-observation (development gate)

Written 2026-11-30 before any V4 flight beyond the Octave pilot.

## Why

- **V3** (`V3.md`): the loss smoothing improved the tail and the honesty, with no loss, but failed G-tail in strong wind.
- **WL** (`WL_diag.md`): E2's learned law has q 2.3–3.4× the truth's. On 8 Octave flights, the cause is the observation error.
  - The 900 s window mixes observed-wind samples made with the drag model **before** the calibration (nominal, off by up to 15 %) and **after** it.
  - On the run-up only, q falls to 1.07× the truth's (median), against 4.09× on 900 s.

## E2 v4 (`wpn_simulate` member `e2r`; no truth)

Everything as E2 v3 (E2 v2 + loss smoothing), plus **re-observation**:
- Each observed-wind sample keeps what it was made of:
  - the block-mean specific force minus the bias estimate;
  - the GNSS velocity;
  - the heading.
- At every law refit, all kept samples are re-made with the **current** drag model and drag scale (`e2_air_velocity`).
- The law is then fitted on samples that all use one drag model.
- Same window, lags, refit period and floors as E2 v2. Nothing is tuned.

## Flights (`s3_cells('e2r')`, `v4_jobs`; `env_matlab_run('v4')`)

S3's 150 segments and seeds, E2 v4 only: **150 flights**, about 2.5 h. The others are read from S3's, S3b's and V3's files.

## Rules (`v3_summary(od, 'e2r')`; `env_matlab_run('summaryv4')`; the same rules as V3, fixed now)

- **G-tail:** the 5 % quantile of E2 v4's L\* ≥ VB(s)'s, in strong wind **and** over all 150, at both W.
- **G-noloss:** E2 v4 / E2 v2 (paired HL) ≥ 0.97 in ≥ 5 of 6 points.
- **G-honest:** ρ(60) in [0.67, 1.5] in ≥ 2 of 3 classes.

**V4 PASS = all three** → E2 v4 replaces E2 v2 as ours.

**FAIL** → hypotheses only.

**Logged:**
- the law at the entry (σ, T, q per class), compared with the true law of the same segments (`WL_diag.md`);
- the drift rate on TD's worst segments.

## Pilot (Octave; mechanics, and the law against the truth)

- 4 seeds of the WL set (92796, 92781, 92660, 92701), with the samples logged.
- **Checks:**
  - the flights run;
  - re-observation acts (the logged samples are re-made);
  - the law's q against the true law over the same samples (expected nearer 1 than E2 v2's 4.09×; not judged);
  - `v3_summary(od, 'e2r')` reads the files.
