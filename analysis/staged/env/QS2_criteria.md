# Stage QS2 — the mapping by lag scan, then QS's question (criteria, written before the run)

Date 2026-12-05. User: "lm đi" (after QS FAIL at QS-0, `QS.md`).

QS-0 mixed the time mapping with E2's real observation error. QS2 tests the mapping alone, then runs QS's
unchanged question. Nothing in RN changes. Any fix goes to 3D or a dev block, after the user decides.

## Facts read before writing (code, not results)

- The observed wind sample at fix time tf uses the block-mean specific force of the block CENTRED on the fix
  (`e1g_post`: the fix at step m·ge owns steps m·ge − ge/2 … m·ge + ge/2 − 1); ge = 200 Hz / 5 Hz = 40 steps =
  0.2 s.
- The truth uses the measured wind instantaneously, linearly interpolated (`wpn_truth_step`, `wsub`).

## Data

As QS (pilot pair on 92754, `data/s3_wind.mat`, the user's interim CSVs). Side only: every cloud file
`results/env/cw_seg_*_cle2cmw_*.mat` (e2cm on the wide loop, other segments), to see whether the lag
peak sits at the same place on other days.

## Measures

- Block truth: the truth wind averaged over the 0.2 s block centred on each sample time (21 points, 0.01 s
  apart), shifted by a lag tau.
- Lag scan: c(tau) = mean over the two axes of corr(W_obs, block truth at t + tau), tau from −30 s to +30 s in
  0.05 s steps. tau* = the argmax.
- q_true, law_q, rho_c: as in `QS_criteria.md`, unchanged (truth on the pilot's sample times; sensitivity
  windows to 300 s and 600 s).
- q_err: the law of W_obs − block truth at t + tau*.

## Rules (CHECK; fixed before the run)

- QS2-0 (the mapping; must hold, else STOP): on BOTH pilot files |tau*| ≤ 1 s AND c(tau*) ≥ c(tau) + 0.2 for
  every |tau − tau*| ≥ 10 s (one clear peak, not a flat ridge). q_true uses the truth alone at lags 1–300 s,
  so an alignment within 1 s does not change it.
- QS-INFL, QS-TRUE: the rules of `QS_criteria.md` with the same numbers (they were never evaluated):
  QS-INFL: rho_strong > 1.5 AND rho_strong > rho_light. QS-TRUE: 0.67 ≤ rho_strong ≤ 1.5. Otherwise neither.
- Side, no verdict: tau* and c(tau*) on the cw files; corr per axis and mean offset at tau* on the pilot
  (the size of E2's observation error); q_err; the median relative law_q difference e2cm / e0cm / e0cmq5.

Small n (5 per class): the verdict is a direction for 3D, not a claim for the paper.

Script: `experiments/p2/qs2_diag.m` (Octave and MATLAB); it calls `qs_diag` for the part shared with QS.
Output: `QS2_output.txt`; report `QS2.md`.
