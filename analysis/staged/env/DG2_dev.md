# DG2 (dev gate, regime scale) — result: **PASS**

Run 49325454665 (commit 83c329a = 67367af + ci/sim_request.json only; s5-tests / s5-eval green on 67367af), 704 3D flights,
64 dev segments never flown in 3D x 11 flyers. Evaluator `experiments/ml/dg2_eval.py` and criteria `DG2_criteria.md` committed
before the run (2763739, e3e981e, 67367af). Command: `python3 -I experiments/ml/dg2_eval.py --flights dg2_flights.csv --features
dg2_features.csv --segments analysis/staged/env/DG2_dev_segments.csv --tests-green`. Dev data (all 64 segments were flown in 2D
earlier; 32 share a day with S6 segments): a development go/no-go, never a paper result.

## Verdict
- Mechanisms M0–M8 PASS (702/704 entered; the 2 non-entries are e0p, counted lost).
- G1 e2cm3 regime / e0p_def one-c: R = 1.205, 90 % [1.064, 1.357] PASS. G3 vs e0p: R = 2.037 [1.671, 2.322] PASS.
- G2 e2cm3 regime lost 2 of 64 PASS. GG every learned group within its binomial limit PASS.
- **VERDICT PASS.**

## Honest reading (director)
- The lead comes from E2 v3 itself, not from the regime grouping: e2cm3 with ONE c vs e0p_def R = 1.227 [1.068, 1.375] WIN;
  e2cm3 regime / e2cm3 one-c = 0.982 [0.889, 1.095] PAR; the placebo (200 random groupings of the same sizes) gives the same
  safe distance (share of placebos >= actual 0.458). On these 64 segments the self-identified regime scale adds nothing measurable.
- The wind law is what carries it: e2cm3 / e0cm3 (same v3 base, law not applied) one-c R = 1.388 [1.152, 1.555] WIN.
- The v3 step over v2 is not significant here: e2cm3 / e2cm2 one-c R = 1.077 [0.950, 1.268] PAR (but e2cm2 lost 4 of 64 vs 1).
- When EVERY flyer gets a regime rule on common features (wh_h, r95_0), E2 still leads e0p_def 1.225 (point, logged).
- By wind class vs e0p_def: light 1.495, moderate 1.057, strong 1.010 — the gain is in light wind; strong wind is a tie.
- True-error distance L20 median: e2cm3 160 m, e0p_def 120 m, IAE/VB 109–113 m. NEES60 e2cm3 1.15 (by class 1.3 / 0.85 / 1.4).

## Full evaluator output
```
          PASS  M0   704 rows for 704 expected flights (64 DG2 segments x 11 flyers, tag dg2)
          PASS  M1   failed flights 0 + non-entries of unknown class 0; clean non-entries (counted LOST at every c) per flyer {'e2cm3': 0, 'e0cm3': 0, 'e2cm2': 0, 'iaer2': 0, 'iaert2': 0, 'iaer1002': 0, 'iaert1002': 0, 'vb2': 0, 'vbt2': 0, 'e0p': 2, 'e0p_def': 0}
          PASS  M2   export rows 702 for 702 entered flights, every ds / dg column of W 20 and W 50 finite on 702 rows
          PASS  M3   C4a / C4b green on the run commit (--tests-green); mode flyer and cfg.sim empty on 704 of 704 flights
          PASS  M4a  ('e2cm3', 'e2cm2'): law finite and positive, >= 1 update applied, em = law (rel <= 1e-12), moved from build > 1e-06 on 128 of 128 flights (every entered flight; clean non-entries exempt)
          PASS  M4b  e0cm3: law identified, never applied on 64 of 64; the other 8 flyers carry no law on 512 of 512
          PASS  M5   GNSS velocity fused on 576 of 576 v2-base flights; vel_fused = 0 on 128 of 128 PX4 flights
          PASS  M6   events ordered and 4 loops on 702 of 702 entered flights; median error at the first loss 1.39 m (<= 3); alt_err <= 12.5 m on 702 of 702 rows (max 5.76); wall <= 3600 s on 704 of 704
          PASS  M7   v3 branch built and run (v3_flag = 1, v3_Tw > 0 at the entry) on 128 of 128 ('e2cm3', 'e0cm3') flights; absent (0, NaN) on 576 of 576 others
          PASS  M8   regime features ['law_sig', 'law_T', 'law_q', 'wh_h'] finite on every entered ('e2cm3', 'e0cm3') flight, export = flights table (rel <= 1e-05), none a copy of the class label (distinct values >= 0.5 of flights and class eta^2 <= 0.99)
Gate DG2 at W 20: 64 unseen dev segments in 5 day-grouped folds (segments [9, 17, 10, 17, 11], days [8, 12, 6, 8, 9]); every scale is chosen on the four other folds and judged on the held-out one; bootstrap 2000 replicates, groups (k-means k = 3) and every scale re-learned inside each replicate
One c per flyer, cross-fitted (c per fold; ! = INFEASIBLE: no c had lost <= 5 % on the selection folds); judged mean S; lost:
  e2cm3: c 0.8 0.8 0.8 0.8 0.8; judged mean S 94.99 m, lost 1 of 64
  e0cm3: c 0.8 0.8 0.8 0.7 0.7; judged mean S 68.43 m, lost 3 of 64
  e2cm2: c 0.8 0.7 0.8 0.8 0.8; judged mean S 88.24 m, lost 4 of 64
  iaer2: c 0.9 1.1 1.0 0.9 0.9; judged mean S 71.71 m, lost 3 of 64
  iaert2: c 0.9 1.0 1.0 1.0 1.0; judged mean S 70.42 m, lost 3 of 64
  iaer1002: c 0.9 1.1 1.1 1.0 1.1; judged mean S 68.55 m, lost 3 of 64
  iaert1002: c 0.9 1.0 1.0 1.0 1.0; judged mean S 70.08 m, lost 3 of 64
  vb2: c 0.9 1.0 1.0 1.0 1.0; judged mean S 72.20 m, lost 2 of 64
  vbt2: c 0.9 1.0 1.0 1.0 1.0; judged mean S 70.63 m, lost 3 of 64
  e0p: c 2.0 1.9 1.9 1.9 2.0; judged mean S 45.80 m, lost 3 of 64
  e0p_def: c 0.6 0.6 0.6 0.6 0.6; judged mean S 77.43 m, lost 1 of 64
Regime rule of e2cm3, held-out fold 0: 3 groups, 0 selection flights without features (lost at every c, no part in the groups)
  group low (centroid law_sig 0.399, law_T 7.86, law_q 0.0295, wh_h 2.38): selection n 14, c 0.8; judged n 4, lost 0, mean S 131.2 m
  group mid (centroid law_sig 1.29, law_T 6.22, law_q 0.001, wh_h 7.1): selection n 7, c 0.7; judged n 0, lost 0, mean S nan m
  group high (centroid law_sig 0.714, law_T 3.88, law_q 0.0369, wh_h 10): selection n 34, c 0.8; judged n 5, lost 0, mean S 85.8 m
Regime rule of e2cm3, held-out fold 1: 3 groups, 0 selection flights without features (lost at every c, no part in the groups)
  group low (centroid law_sig 0.388, law_T 8.4, law_q 0.0276, wh_h 2.32): selection n 18, c 0.8; judged n 0, lost 0, mean S nan m
  group mid (centroid law_sig 1.36, law_T 5.42, law_q 0.001, wh_h 7.95): selection n 6, c 0.7; judged n 1, lost 0, mean S 87.1 m
  group high (centroid law_sig 0.794, law_T 3.73, law_q 0.0401, wh_h 9.31): selection n 23, c 0.7; judged n 16, lost 2, mean S 86.8 m
Regime rule of e2cm3, held-out fold 2: 3 groups, 0 selection flights without features (lost at every c, no part in the groups)
  group low (centroid law_sig 0.377, law_T 8.98, law_q 0.0225, wh_h 2.45): selection n 14, c 0.8; judged n 4, lost 0, mean S 102.4 m
  group mid (centroid law_sig 1.29, law_T 6.22, law_q 0.001, wh_h 7.1): selection n 7, c 0.7; judged n 0, lost 0, mean S nan m
  group high (centroid law_sig 0.749, law_T 4, law_q 0.0401, wh_h 9.59): selection n 33, c 0.8; judged n 6, lost 0, mean S 99.4 m
Regime rule of e2cm3, held-out fold 3: 3 groups, 0 selection flights without features (lost at every c, no part in the groups)
  group low (centroid law_sig 0.394, law_T 8.58, law_q 0.0226, wh_h 2.29): selection n 16, c 0.8; judged n 5, lost 0, mean S 95.1 m
  group mid (centroid law_sig 0.476, law_T 2.95, law_q 0.0305, wh_h 9.42): selection n 18, c 1.1; judged n 7, lost 0, mean S 62.4 m
  group high (centroid law_sig 1.04, law_T 6.62, law_q 0.0534, wh_h 10.6): selection n 13, c 0.8; judged n 5, lost 0, mean S 68.5 m
Regime rule of e2cm3, held-out fold 4: 3 groups, 0 selection flights without features (lost at every c, no part in the groups)
  group low (centroid law_sig 0.414, law_T 8.54, law_q 0.0329, wh_h 2.21): selection n 11, c 0.8; judged n 7, lost 0, mean S 124.9 m
  group mid (centroid law_sig 1.29, law_T 6.22, law_q 0.001, wh_h 7.1): selection n 7, c 0.7; judged n 0, lost 0, mean S nan m
  group high (centroid law_sig 0.749, law_T 4.1, law_q 0.0408, wh_h 9.7): selection n 35, c 0.8; judged n 4, lost 0, mean S 101.6 m
G1 e2cm3 regime / e0p_def one-c: R = 1.205, 90 % interval [1.064, 1.357] (rule: R > 1.00 and lower > 1.00; invalid replicates 0): PASS
G3 e2cm3 regime / e0p one-c: R = 2.037, 90 % interval [1.671, 2.322] (rule: R > 1.00 and lower > 1.00; invalid replicates 0): PASS
G2 e2cm3 regime lost on the judged segments, pooled: 2 of 64 (rule: <= floor(0.05 n) = 3): PASS
  reference (logged): a perfectly exchangeable regime rule with these group sizes loses on average 4.47 of the judged flights, 95th percentile 8, and meets <= 3 with probability 0.337
  reference (logged): a perfectly exchangeable one-c rule with these fold sizes loses on average 3.76 of the judged flights, 95th percentile 7, and meets <= 3 with probability 0.476
GG learned groups, judged pooled over the folds by rank (rule: a group with n >= 10 fails when P(X >= lost | n, 0.05) < 0.05): PASS
  rank 0: judged n 20, lost 0
  rank 1: judged n 8, lost 0 (n < 10: reported only)
  rank 2: judged n 36, lost 2 (P = 0.543)
Logged comparisons (never gates), R = pooled S of the first / pooled S of the second, same cross-fit, 90 % interval (WIN / PAR / LOSE by that interval):
  e2cm3@R / e0cm3: R = 1.363 [1.147, 1.537] WIN; lost e0cm3 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / e2cm2: R = 1.057 [0.937, 1.233] PAR; lost e2cm2 0.0625 vs e2cm3@R 0.0312 unequal safety
  e2cm3@R / iaer2: R = 1.301 [1.114, 1.482] WIN; lost iaer2 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / iaert2: R = 1.325 [1.145, 1.502] WIN; lost iaert2 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / iaer1002: R = 1.361 [1.176, 1.562] WIN; lost iaer1002 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / iaert1002: R = 1.331 [1.155, 1.533] WIN; lost iaert1002 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / vb2: R = 1.292 [1.169, 1.516] WIN; lost vb2 0.0312 vs e2cm3@R 0.0312
  e2cm3@R / vbt2: R = 1.321 [1.154, 1.541] WIN; lost vbt2 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / e0cm3@R: R = 1.326 [1.152, 1.516] WIN; lost e0cm3@R 0.0469 vs e2cm3@R 0.0312
  e2cm3@R / e2cm3: R = 0.982 [0.889, 1.095] PAR; lost e2cm3 0.0156 vs e2cm3@R 0.0312
  e2cm3 / e0p_def: R = 1.227 [1.068, 1.375] WIN; lost e0p_def 0.0156 vs e2cm3 0.0156
  e2cm3 / e0p: R = 2.074 [1.701, 2.337] WIN; lost e0p 0.0469 vs e2cm3 0.0156 unequal safety
  e2cm3 / e0cm3: R = 1.388 [1.152, 1.555] WIN; lost e0cm3 0.0469 vs e2cm3 0.0156 unequal safety
  e2cm3 / e2cm2: R = 1.077 [0.950, 1.268] PAR; lost e2cm2 0.0625 vs e2cm3 0.0156 unequal safety
  leave-one-day-out e2cm3@R / e0p_def (scales fixed at the cross-fit): min 1.181 max 1.250 over 43 days; segments with S e2cm3@R > S e0p_def: 44 of 64; lost e0p_def 1 vs e2cm3@R 2
  leave-one-day-out e2cm3@R / e0p (scales fixed at the cross-fit): min 1.986 max 2.158 over 43 days; segments with S e2cm3@R > S e0p: 58 of 64; lost e0p 3 vs e2cm3@R 2
  by wind class e2cm3@R / e0p_def: light R 1.495 (n 23, lost e2cm3@R 0 e0p_def 0); moderate R 1.057 (n 25, lost e2cm3@R 1 e0p_def 1); strong R 1.010 (n 16, lost e2cm3@R 1 e0p_def 0)
  by wind class e2cm3@R / e0p: light R 3.028 (n 23, lost e2cm3@R 0 e0p 2); moderate R 1.654 (n 25, lost e2cm3@R 1 e0p 1); strong R 1.528 (n 16, lost e2cm3@R 1 e0p 0)
Groups x class label of the judged segments (descriptive; the label played no part in the groups):
  class  light  moderate  strong
  group                         
  high       3        18      15
  low       19         1       0
  mid        1         6       1
  mean share of the majority class inside a group 0.73 (1/3 = no relation, 1.00 = groups are the label)
Placebo (logged): the pooled safe distance of e2cm3@R is 5971 m; 200 random groupings of the same sizes give median 5951, 5-95 % [5624, 6140]; share of placebos >= actual 0.458
Variant, law features only ['law_sig', 'law_T', 'law_q'] (point): pooled S 93.72 m, lost 2 of 64; R vs e0p_def one-c 1.210
Variant, common features ['wh_h', 'r95_0'] for EVERY flyer (point; the competitors get a regime rule too): R = pooled S e2cm3@R / pooled S flyer@common: e0cm3 1.397 (lost 4); e2cm2 1.096 (lost 5); iaer2 1.248 (lost 1); iaert2 1.317 (lost 2); iaer1002 1.365 (lost 3); iaert1002 1.351 (lost 2); vb2 1.330 (lost 3); vbt2 1.355 (lost 3); e0p 1.705 (lost 8); e0p_def 1.225 (lost 2)
W 50 (logged, one c per flyer, point ratios): e2cm3 / e0cm3 = 1.378; e2cm3 / e2cm2 = 1.006; e2cm3 / iaer2 = 1.678; e2cm3 / iaert2 = 1.669; e2cm3 / iaer1002 = 1.653; e2cm3 / iaert1002 = 1.632; e2cm3 / vb2 = 1.606; e2cm3 / vbt2 = 1.643; e2cm3 / e0p = 2.624; e2cm3 / e0p_def = 1.457
Logged per flyer (all classes; median unless stated): L20 [m] / own-bound (c = 1) lost rate W 20, non-entry = lost / nees60 / nees3_60 / velocity error at the loss [m/s]:
  e2cm3: L20 160.1 / own-bound lost 0.016 / nees60 1.15 / nees3_60 3.2 / v at loss chưa có số (no v_first column)
  e0cm3: L20 111.5 / own-bound lost 0.000 / nees60 0.991 / nees3_60 3.12 / v at loss chưa có số (no v_first column)
  e2cm2: L20 160.2 / own-bound lost 0.000 / nees60 1.1 / nees3_60 3.03 / v at loss chưa có số (no v_first column)
  iaer2: L20 109.4 / own-bound lost 0.031 / nees60 3.46 / nees3_60 5.68 / v at loss chưa có số (no v_first column)
  iaert2: L20 111.0 / own-bound lost 0.016 / nees60 2.6 / nees3_60 5.33 / v at loss chưa có số (no v_first column)
  iaer1002: L20 109.3 / own-bound lost 0.047 / nees60 2.85 / nees3_60 5.01 / v at loss chưa có số (no v_first column)
  iaert1002: L20 113.3 / own-bound lost 0.016 / nees60 3 / nees3_60 5.42 / v at loss chưa có số (no v_first column)
  vb2: L20 111.1 / own-bound lost 0.031 / nees60 3.02 / nees3_60 4.65 / v at loss chưa có số (no v_first column)
  vbt2: L20 111.6 / own-bound lost 0.031 / nees60 2.37 / nees3_60 5.45 / v at loss chưa có số (no v_first column)
  e0p: L20 116.0 / own-bound lost 0.203 / nees60 2.86 / nees3_60 28 / v at loss chưa có số (no v_first column)
  e0p_def: L20 119.5 / own-bound lost 0.000 / nees60 1.65 / nees3_60 20.3 / v at loss chưa có số (no v_first column)
  class light: e2cm3 L20 186 nees60 1.3; e0cm3 L20 112 nees60 0.74; e2cm2 L20 173 nees60 1.6; iaer2 L20 107 nees60 2.5; iaert2 L20 118 nees60 1.5; iaer1002 L20 112 nees60 2.2; iaert1002 L20 119 nees60 1.5; vb2 L20 113 nees60 1.8; vbt2 L20 118 nees60 1.6; e0p L20 118 nees60 1.9; e0p_def L20 114 nees60 1.5
  class moderate: e2cm3 L20 137 nees60 0.85; e0cm3 L20 124 nees60 0.77; e2cm2 L20 162 nees60 0.8; iaer2 L20 112 nees60 3.5; iaert2 L20 107 nees60 2.2; iaer1002 L20 106 nees60 1.8; iaert1002 L20 113 nees60 3.1; vb2 L20 107 nees60 2.1; vbt2 L20 110 nees60 2.2; e0p L20 108 nees60 6.4; e0p_def L20 129 nees60 2.4
  class strong: e2cm3 L20 129 nees60 1.4; e0cm3 L20 111 nees60 2.1; e2cm2 L20 141 nees60 1.2; iaer2 L20 109 nees60 7.6; iaert2 L20 111 nees60 7; iaer1002 L20 109 nees60 6.4; iaert1002 L20 110 nees60 7.1; vb2 L20 114 nees60 4.7; vbt2 L20 116 nees60 7; e0p L20 134 nees60 1.5; e0p_def L20 139 nees60 1.3
VERDICT PASS: go on to the S7 preparation decision (user); this is a development decision, not a result
```
