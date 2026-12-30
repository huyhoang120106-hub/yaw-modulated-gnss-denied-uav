# RN interim (15 of 150 segments, 2026-12-05): mechanics and descriptive medians

Source: the user's MATLAB output of `env_matlab_run('summaryrnpre')` (`rn_interim.m`), 15 segments of
`rn_pre_seeds.m`. **INTERIM: no RN label is decided from it and nothing is changed from it** (RN_criteria.md, interim
part). Medians are per flyer over its own 15 flights, not paired ratios, not the own-bound stop, no CI.

**Mechanics: PASS.** 525 / 525 flights done, 525 entered, 0 infeasible. Entry after the loss 514.8–515.1 s for every
flyer; spread across all 35 flyers per segment 0 s on 13 segments, 22 s and 19 s on two (median 0.2 s): the flyers
meet the same wind (revision 8 works).

| flyer (set) | L\*200 median [m] | NEES60 median |
|---|---|---|
| e2cm (OURS, frozen) | 686 | 1.30 |
| e0cmq5 (our mission, no E2 law, PX4 q) | 656 | 1.24 |
| e2c60 (Schmidt claim, 60 m) | 656 | 1.37 |
| e2o60 (E2 v2 on our path) | 577 | 0.85 |
| e2o (E2 v2, NM) | 521 | 1.03 |
| e0p60 (best competitor median, our path) | 495 | 2.36 |
| e0cm (our mission, no E2 law, q 0.01) | 480 | 1.79 |
| e0p (NM) | 339 | 2.20 |
| adaptive competitors, all variants | 253–334 | 2.1–10.9 |

Descriptive ratios of medians (not the RN rules): e2cm / e0p60 1.39; e2cm / e0cm 1.43; **e2cm / e0cmq5 1.05**;
e2o / e0p 1.54; e2o60 / e0p60 1.17; e0p60 / e0p 1.46 (our path helps PX4-style E0 most). PX4's q makes the adaptive
competitors less over-confident (NEES60 medians 2.1–5.0 vs 5.4–10.9) but not farther.

**What to watch in the full run (hypotheses, not decisions):**
- H-LAW: against e0cmq5 (honest, NEES60 1.24, nearly as far) LAW-SAFE (CI lower > 1) may fail; LAW-ACC (not
  significantly worse) likely holds. If so, E2's law adds little over E0 with PX4's q on our mission, and the paper's
  claim follows PLAN_v5 §8 (no rule changed now).
- H-OURS: e2cm ahead of every competitor flight by about 1.4× in medians; ALL needs the paired CI lower > 1 for each.

## Safety on the 15 segments (`experiments/ml/rn_interim_eval.py`, the user's six tables, 2026-12-05)

Danger = share of stops past the true exit. Own bound = each flyer stops where its own 95 % bound reaches W/2 (as
shipped). Fair = LH's stop (a scale or distance learned on training folds, by day, 5 % target), which helps the
over-confident competitors. Mean safe distance S (a stop past the exit counts 0). 15 segments on 15 days.

| | e2cm (ours) | e0cmq5 | best competitor |
|---|---|---|---|
| W 200, own bound: S, danger | 314 m, 0 / 15 | 267 m, 0 / 15 | e0p60 260 m, 2 / 15 (13 %); the adaptive ones 40–87 % |
| W 100, own bound: S, danger | 159 m, 1 / 15 (6.7 %) | 145 m, 0 / 15 | e0p60q5 116 m, 20 % |
| W 200, fair: S | 304 m | 252 m | e0p60q5 186 m (× 1.64) |
| W 100, fair: S | 145 m | 139 m | iaert60m2 139 m (× 1.05) |

- Exact 95 % CIs of the danger with 15 flights: 0 / 15 → [0, 22 %]; 1 / 15 → [0.2, 32 %]. A ≤ 10 % claim needs the 150.
- e2cm / e0cmq5, own-bound S at W 200: all 1.17; light 1.38, moderate 1.33, **strong 0.85** (L\* 454 vs 667 m).
- E2's identified mean-wind q (e2cm): median 0.094, range 0–0.165 m/s/√s; light 0.075, moderate 0.082, strong 0.121
  (PX4 0.05). H-qstrong (hypothesis, not acted on in RN): in strong wind the law's q is inflated (gust or drag-error
  leakage into the mean-wind structure function), which makes E2's wind estimate before the loss noisier (shorter L\*)
  and its bound conservative. To be checked on dev data (a 92xxx block stated first), not on RN's segments.
- Theory P2 (own-bound ratio larger in strong than light) points the other way here (5 segments per class).
