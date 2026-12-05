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
