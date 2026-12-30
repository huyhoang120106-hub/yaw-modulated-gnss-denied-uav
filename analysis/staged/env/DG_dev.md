# DG (dev gate) — result: **FAIL** (G1)

Run 49270728360 (commit 9992024 = 982a005 + ci/sim_request.json only; tests s5-tests / s5-eval green on 982a005), 600 3D flights,
60 S6 dev segments x 10 flyers (E2 v2 base). Evaluator `experiments/ml/dg_eval.py` as committed before the run (criteria
`DG_dev_criteria.md`). Command: `python3 -I experiments/ml/dg_eval.py --flights dg_flights.csv --features dg_features.csv
--segments analysis/staged/env/DG_dev_segments.csv --tests-green`. Dev segments already seen in S6: never a paper result.

## Verdict
- Mechanism M0–M6: all PASS (600/600 entered, no crash, law on 60/60 e2cm2, v2 base on 480/480, PX4 unchanged).
- **G1 e2cm2 / e0p_def: R = 0.901, 90 % [0.811, 1.225] -> FAIL** (rule: R > 1 and lower > 1).
- G2 e2cm2 lost pooled 2 of 60 -> PASS. G3 e2cm2 / e0p: R = 1.369 [1.226, 1.862] -> PASS.
- **VERDICT FAIL.** Per the criteria: hypotheses only, no re-tuning on these segments, S7 stays on hold.

## Full evaluator output
```
          PASS  M0   600 rows for 600 expected flights (60 S6 segments x 10 flyers, tag dg)
          PASS  M1   failed flights 0 (no file / unreadable / non-finite log) + non-entries of unknown class 0; clean non-entries (counted LOST at every c) per flyer {'e2cm2': 0, 'e0cm2': 0, 'iaer2': 0, 'iaert2': 0, 'iaer1002': 0, 'iaert1002': 0, 'vb2': 0, 'vbt2': 0, 'e0p': 0, 'e0p_def': 0}
          PASS  M2   export rows 600 for 600 entered flights, every ds / dg column of W 20 and W 50 finite on 600 rows
          PASS  M3   C4a / C4b green on the run commit (--tests-green); mode flyer and cfg.sim empty on 600 of 600 flights
          PASS  M4a  e2cm2: law finite and positive, >= 1 update applied, em = law (rel <= 1e-12), moved from build > 1e-06 on 60 of 60 flights (every entered flight; clean non-entries exempt, counted lost)
          PASS  M4b  e0cm2: law identified, never applied (em equals the build values) on 60 of 60; the other 8 flyers carry no law on 480 of 480
          PASS  M5   GNSS velocity fused (vel_fused = 1) on 480 of 480 v2-flyer flights; vel_fused = 0 on 120 of 120 PX4 flights
          PASS  M6   events ordered and 4 loops on 600 of 600 entered flights; median error at the first loss 1.45 m (<= 3); alt_err <= 12.5 m on 600 of 600 rows (max 10.4); wall <= 3600 s on 600 of 600
Gate DG at W 20: 60 S6 dev segments (30 in half A on 26 days, 30 in half B on 25 days); bootstrap 2000 replicates, c re-chosen inside each replicate
Cross-fitted c (chosen on the other half; INFEASIBLE = no c on the grid had lost <= 5 % on the selection half): flyer: c(A) c(B)
  e2cm2: 0.9  1.3; judged mean S 68.32 m, lost 2 of 60
  e0cm2: 1.0  0.6; judged mean S 64.96 m, lost 4 of 60
  iaer2: 1.0  0.9; judged mean S 72.39 m, lost 4 of 60
  iaert2: 1.0  1.0; judged mean S 73.64 m, lost 1 of 60
  iaer1002: 1.0  1.0; judged mean S 72.23 m, lost 2 of 60
  iaert1002: 1.0  1.0; judged mean S 73.23 m, lost 1 of 60
  vb2: 1.0  1.0; judged mean S 72.32 m, lost 2 of 60
  vbt2: 1.0  1.0; judged mean S 72.09 m, lost 2 of 60
  e0p: 1.6  1.7; judged mean S 49.89 m, lost 3 of 60
  e0p_def: 0.5  0.7; judged mean S 75.83 m, lost 3 of 60
G1 e2cm2 / e0p_def: R = 0.901, 90 % interval [0.811, 1.225] (rule: R > 1.00 and lower > 1.00; invalid replicates 0): FAIL
G3 e2cm2 / e0p: R = 1.369, 90 % interval [1.226, 1.862] (rule: R > 1.00 and lower > 1.00; invalid replicates 0): PASS
G2 e2cm2 lost on the judged segments, pooled: 2 of 60 (A 0.0000, B 0.0667) (rule: <= floor(0.05 n)): PASS
Logged secondary comparisons (never gates), R = mean S e2cm2 / mean S flyer, same cross-fit, 90 % interval:
  vs e0cm2: R = 1.052 [0.890, 1.459] PAR; lost e0cm2 0.0667 vs e2cm2 0.0333 unequal safety
  vs iaer2: R = 0.944 [0.849, 1.251] PAR; lost iaer2 0.0667 vs e2cm2 0.0333 unequal safety
  vs iaert2: R = 0.928 [0.840, 1.240] PAR; lost iaert2 0.0167 vs e2cm2 0.0333
  vs iaer1002: R = 0.946 [0.877, 1.288] PAR; lost iaer1002 0.0333 vs e2cm2 0.0333
  vs iaert1002: R = 0.933 [0.828, 1.243] PAR; lost iaert1002 0.0167 vs e2cm2 0.0333
  vs vb2: R = 0.945 [0.881, 1.266] PAR; lost vb2 0.0333 vs e2cm2 0.0333
  vs vbt2: R = 0.948 [0.850, 1.240] PAR; lost vbt2 0.0333 vs e2cm2 0.0333
  vs e0p_def: R = 0.901 [0.811, 1.225] PAR; lost e0p_def 0.0500 vs e2cm2 0.0333
  vs e0p: R = 1.369 [1.226, 1.862] WIN; lost e0p 0.0500 vs e2cm2 0.0333
  leave-one-day-out e2cm2 / e0p_def (c fixed): min 0.881 max 0.919 over 51 days; segments with S e2cm2 > S e0p_def: 13 of 60
  leave-one-day-out e2cm2 / e0p (c fixed): min 1.338 max 1.393 over 51 days; segments with S e2cm2 > S e0p: 51 of 60
  by wind class e2cm2 / e0p_def: light R 1.020 (n 20, lost e2cm2 1 e0p_def 1); moderate R 0.866 (n 20, lost e2cm2 0 e0p_def 0); strong R 0.813 (n 20, lost e2cm2 1 e0p_def 2)
  by wind class e2cm2 / e0p: light R 1.538 (n 20, lost e2cm2 1 e0p 0); moderate R 1.396 (n 20, lost e2cm2 0 e0p 1); strong R 1.172 (n 20, lost e2cm2 1 e0p 2)
Sensitivity (in-sample, one c per flyer on all 60 segments, same rule, optimistic): e2cm2 c 0.9 S 77.4 lost 3; e0cm2 c 0.8 S 65.6 lost 2; iaer2 c 1.0 S 73.0 lost 2; iaert2 c 1.0 S 73.6 lost 1; iaer1002 c 1.0 S 72.2 lost 2; iaert1002 c 1.0 S 73.2 lost 1; vb2 c 1.0 S 72.3 lost 2; vbt2 c 1.0 S 72.1 lost 2; e0p c 1.6 S 50.7 lost 3; e0p_def c 0.6 S 74.8 lost 3
  e2cm2 / e0p_def = 1.034; e2cm2 / e0p = 1.526
W 50 (logged, cross-fit, point ratios): e2cm2 / e0cm2 = 1.427; e2cm2 / iaer2 = 1.507; e2cm2 / iaert2 = 1.546; e2cm2 / iaer1002 = 1.539; e2cm2 / iaert1002 = 1.547; e2cm2 / vb2 = 1.654; e2cm2 / vbt2 = 1.544; e2cm2 / e0p_def = 1.580; e2cm2 / e0p = 2.290
Logged per flyer (all classes; median unless stated): L20 [m] / own-bound (c = 1) lost rate W 20 over the 60 segments, non-entry = lost / nees60 / nees3_60 / velocity error at the loss [m/s]:
  e2cm2: L20 150.1 / own-bound lost 0.033 / nees60 0.954 / nees3_60 2.2 / v at loss chưa có số (no v_first column)
  e0cm2: L20 116.4 / own-bound lost 0.017 / nees60 1.03 / nees3_60 2.27 / v at loss chưa có số (no v_first column)
  iaer2: L20 110.4 / own-bound lost 0.033 / nees60 3.78 / nees3_60 5.68 / v at loss chưa có số (no v_first column)
  iaert2: L20 113.7 / own-bound lost 0.017 / nees60 3 / nees3_60 5.14 / v at loss chưa có số (no v_first column)
  iaer1002: L20 115.0 / own-bound lost 0.033 / nees60 2.89 / nees3_60 4.87 / v at loss chưa có số (no v_first column)
  iaert1002: L20 115.7 / own-bound lost 0.017 / nees60 3.27 / nees3_60 5.3 / v at loss chưa có số (no v_first column)
  vb2: L20 116.2 / own-bound lost 0.033 / nees60 2.81 / nees3_60 4.68 / v at loss chưa có số (no v_first column)
  vbt2: L20 116.3 / own-bound lost 0.033 / nees60 2.66 / nees3_60 4.77 / v at loss chưa có số (no v_first column)
  e0p: L20 113.5 / own-bound lost 0.150 / nees60 2.77 / nees3_60 24.2 / v at loss chưa có số (no v_first column)
  e0p_def: L20 122.0 / own-bound lost 0.000 / nees60 1.47 / nees3_60 22.3 / v at loss chưa có số (no v_first column)
  class light: e2cm2 L20 253 nees60 0.69; e0cm2 L20 139 nees60 0.44; iaer2 L20 122 nees60 4; iaert2 L20 124 nees60 2.3; iaer1002 L20 122 nees60 2.5; iaert1002 L20 124 nees60 2.6; vb2 L20 127 nees60 2.8; vbt2 L20 127 nees60 2.4; e0p L20 119 nees60 2.4; e0p_def L20 116 nees60 0.72
  class moderate: e2cm2 L20 146 nees60 0.67; e0cm2 L20 103 nees60 1.1; iaer2 L20 110 nees60 3.4; iaert2 L20 108 nees60 2.8; iaer1002 L20 116 nees60 2.7; iaert1002 L20 112 nees60 3.2; vb2 L20 113 nees60 2.4; vbt2 L20 111 nees60 2.4; e0p L20 110 nees60 4; e0p_def L20 127 nees60 1.8
  class strong: e2cm2 L20 122 nees60 2.5; e0cm2 L20 105 nees60 2.6; iaer2 L20 108 nees60 5.6; iaert2 L20 109 nees60 4; iaer1002 L20 109 nees60 5.3; iaert1002 L20 110 nees60 4.2; vb2 L20 113 nees60 5.1; vbt2 L20 110 nees60 3.6; e0p L20 109 nees60 3.1; e0p_def L20 122 nees60 1.6
VERDICT FAIL: hypotheses only, no re-tuning on these segments, to the user
```

## Hypotheses (not tested; no change made)
- H1 (accuracy is not the problem): true-error distance L20 median e2cm2 150 m vs e0p_def 122 m, e0cm2 116 m, IAE/VB 110–116 m
  (light 253 vs 116, moderate 146 vs 127, strong 122 vs 122). The loss is in the stop rule at equal safety, i.e. the BOUND SHAPE.
- H2 (one scale c cannot fit E2's bound across wind classes): E2 NEES60 by class 0.69 / 0.67 / 2.5 (light / moderate / strong):
  too wide in light and moderate, too narrow in strong. The c that keeps strong wind safe throws away light-wind distance
  (c chosen 0.9 on A, 1.3 on B: unstable). e0p_def's NEES is flatter (0.72 / 1.8 / 1.6) and it shrinks with c 0.5–0.7.
- H3 (L28, found the same day, not in this run): E2's observed wind takes vbz from the filter's unobservable vertical wind; the
  leak grows with tilt, i.e. with wind, which fits H2 (strong-wind bound too narrow, law q/T off). Fix proposed: sensor-only
  fixed point for vbz + a tilt-dependent known-noise term in the law fit.
- H4: the per-flight safety map (pre-registered secondary of S7/S8) addresses H2 directly; it is not the DG main rule.
