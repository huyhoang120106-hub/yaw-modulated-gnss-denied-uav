# Stage QS — is E2's q inflated in strong wind? (criteria, written before the run)

Date 2026-12-05. User: "kiểm chứng đi" (verify H-qstrong of `RN_interim.md`).

H-qstrong: in strong wind the law's q (mean-wind random walk) is larger than the wind's own q, because gust
or drag-model error leaks into the structure function of the OBSERVED wind (GNSS velocity − drag-model air
velocity). That would make E2's wind slot too loose before the loss.

This is a diagnosis. It changes nothing in RN (its runs and its rules stay as committed). Any fix goes to the
3D port or a dev block, and only after the user decides.

## Data

- D1, pilot pair on segment 92754 (strong, ASIT 2019-12-15), cloud files:
  `results/env/r4p_seg_v5_tdb2a_Y0_cle2cm_92754.mat` (e2cm), `results/env/e0cmp_seg_v5_tdb2a_Y0_cle0cm_92754.mat`
  (e0cm). The logged E2 samples `S0.env.e2obs` (t, W) and law `S0.env.e2law`.
- D2, the truth wind: `data/s3_wind.mat`, `segs_cms(row, 1:2, :)/100` (N, E, m/s), fs 20 Hz, sample 1 at
  t = 0 (as `wpn_simulate` reads it: `wd(:, floor(t*fs) + 1)` with linear interpolation).
- D3, the 15 interim segments (`rn_pre_seeds`): `law_q` of e2cm and e0cm (set rn) and e0cm (set rnq =
  e0cmq5), from the user's `lh_features_rn.csv`, `lh_features_rnq.csv`.

## Measures

- q_true: the SAME fitter (`e2_wind_law`, same `g` from `e1g_params`) on the truth wind sampled at the
  same times as E2's samples. For the 15 interim segments the flight's own sample times are not on the
  cloud; the pilot's times (e2cm, 92754) are used for every segment (same mission, same loops).
  Sensitivity: windows ending 300 s and 600 s (1 Hz, starting at the pilot's first sample).
- q_err (pilot): the fitter on the error series W_obs − w_true at the samples.
- rho_c = median law_q(e2cm) / median q_true over the 5 segments of class c.

## Rules (CHECK; fixed before the run)

- QS-0 (mapping; must hold, else STOP and the rest is not read): on the pilot, per axis, the correlation
  of W_obs and w_true at the samples ≥ 0.9 and |mean(W_obs − w_true)| ≤ 0.5 m/s.
- QS-INFL (H-qstrong confirmed): rho_strong > 1.5 AND rho_strong > rho_light.
- QS-TRUE (H-qstrong rejected: the wind's own q is that high): 0.67 ≤ rho_strong ≤ 1.5.
- Otherwise (rho_strong < 0.67, or > 1.5 but not above light): neither; reported as is.
- Side measures, reported, no verdict: the median relative difference of law_q between e2cm, e0cm and
  e0cmq5 (does the filter's use of the law change the law?); q_err on the pilot; the sensitivity windows.

Small n (5 per class): the verdict is a direction for 3D, not a claim for the paper.

Script: `experiments/p2/qs_diag.m` (Octave and MATLAB). Output: `QS_output.txt`; report `QS.md`.
