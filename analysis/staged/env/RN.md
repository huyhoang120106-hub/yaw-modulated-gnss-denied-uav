# Stage RN: result (revision 12, judged at W 20 = ±10 m)

Run: GitHub Actions run 49085875941, commit 822b5a0, MATLAB R2022b, 40 jobs, all succeeded (2026-12-13, 08:13–13:36 UTC).
Evaluator: `experiments/ml/rn12_eval.py` (committed e5cd293 with its planted test, before the run).
Command: `cd experiments/ml && python3 -I rn12_eval.py <fetch dir>/results/env/lh_features_rn.csv` (10 reps).
Tables fetched with `ci/gh_sim.sh fetch 49085875941 <dir>` (not committed, rule 9).

## Flights

- 5250 flight files; 5230 entered the final pass.
- 20 did not enter, all competitors: iaer, vb and iaert at seeds 92662, 92693 and 92709 (`ci_flights.csv`). OURS (e2cm) and the e0cm ablation entered on every segment.
- **Segments judged: 132, not the 135 the criteria text names.**
  - The committed evaluator keeps only segments where every flyer has an L* (`rn12_eval.py:70`), so those 3 segments drop out.
  - Counting a competitor non-entry as its failure could only favour e2cm, so dropping them is the conservative reading.
  - The verdict below is the evaluator's, unchanged.

## Gates at W 20 (judged)

| gate | result | verdict |
|---|---|---|
| SAFE: e2cm own bound, danger ≤ 10 % | mean safe distance 42.3 m, danger 0.8 % | PASS |
| C1 vs e0p (best e0p60q5, calibrated) | e2cm / it 0.99 [0.94, 1.04] | PAR |
| C1 vs iaer (best iaerq5) | 1.02 [0.97, 1.06] | PAR |
| C1 vs iaert (best iaertq5) | 0.97 [0.93, 1.02] | PAR |
| C1 vs vb (best vbq5) | 1.00 [0.95, 1.05] | PAR |
| C1 vs vbt (best vbtq5) | 0.97 [0.93, 1.02] | PAR |
| LAW vs e0cm | own-bound safe 1.08 [1.05, 1.13]; L* HL 1.14 [1.06, 1.24] | PASS |
| LAW vs e0cmq5 | 1.09 [1.05, 1.14]; L* HL 1.10 [1.03, 1.17] | PASS |

The competitors in C1 are given their best scale factor c for their own bound, chosen on half of the wind days so
that their danger is ≤ 5 % (calibrated dangers 4.2–5.1 %). e2cm uses its own bound unscaled.

**Evaluator line: "RN revision 12 (W 20): SAFE True; C1 True (C1-WIN False); LAW True".**

## Logged only

- **W 50:**
  - SAFE: 101.7 m, danger 0.8 %.
  - C1: WIN against every family, 1.13–1.20 (CI lower 1.06–1.13).
  - LAW: 1.21 / 1.23.
- **C3 (L\* parity at W 20, logged):** e2cm / best competitor 1.18–1.25, with CI lower 1.09–1.14.
- **ρ(60) light / moderate / strong** (honesty; 1 = honest, > 1 over-confident):
  - e2cm 0.42 / 0.48 / 0.59;
  - competitors' published settings 1.5–13.7 (e.g. iaer 3.92 / 5.09 / 12.47, e0p 1.53 / 2.26 / 5.00).
- Full evaluator output: kept with the fetched tables (scratchpad), reproduced by the command above.

## Reading (hypotheses, not judged)

- At ±10 m, e2cm is safe with no tuning: its own bound gives 0.8 % danger.
- The competitors reach the same safe distance only after their bound is scaled by a factor fitted on wind data
  (2–14× over-confident unscaled). With that post-hoc fit, they tie e2cm at W 20.
- Why the tie at W 20 but a win at W 50: GIẢ THUYẾT. At ±10 m every flyer stops after about 40 m (≈ 8 s at 5 m/s), before the wind law has time to matter. The law's benefit grows with the horizon.
- Stage RN status: gates SAFE and LAW pass; C1 is PAR, not WIN. The direction decision goes to the user.
