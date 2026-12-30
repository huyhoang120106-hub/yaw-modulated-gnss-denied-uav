# S7c (IAE / VB on E2 v5's base, 600 S7 segments): MECHANICS PASS, scales frozen (v5b)

Run 50967490169 (commit 9646ffb, 6 flyers, 3600 flights, 119 jobs, all success, wall median 123 s per flight). Merged with the 6000 flights of version v5 by
`experiments/ml/s7c_merge.py` (9600 rows); judged by `experiments/ml/s78_eval.py calibrate --version v5b` (criteria `S78_criteria.md` Section 15, committed before the flights in
067dee9). Output: `S7_calib_v5b.json`, which replaces `S7_calib_v5.json` for S8. The entries of the 10 old flyers, the margin and x_max are identical in both files (checked).

**All numbers below are S7 = calibration data (in-sample). They are NOT results of the paper.**

## Ratios of mean S, each flyer at its own calibrated c (90 % paired bootstrap over 103 days, 4000 draws; `analysis/diag_s7c/s7c_ci.py`)

| ratio | W 20 (+-10 m, main) | light / moderate / strong | W 50 (+-25 m) | light / moderate / strong |
|---|---|---|---|---|
| e2cm5 / iaer1005 (chosen IAE, same base) | 1.208 [1.187, 1.231] | 1.31 / 1.19 / 1.11 | 1.453 [1.399, 1.507] | 1.69 / 1.44 / 1.21 |
| e2cm5 / vb5 (chosen VB, same base) | 1.210 [1.189, 1.233] | 1.31 / 1.19 / 1.12 | 1.453 [1.399, 1.507] | 1.69 / 1.44 / 1.20 |
| e2cm5 / e0p_def (chosen PX4) | 1.283 [1.254, 1.314] | 1.45 / 1.27 / 1.13 | 1.521 [1.464, 1.581] | 1.79 / 1.53 / 1.23 |
| e2cm5 / e0cm5 (wind law alone) | 1.130 [1.110, 1.152] | 1.22 / 1.12 / 1.03 | 1.318 [1.271, 1.364] | 1.53 / 1.31 / 1.09 |
| e0cm5 / iaer1005 (E2 without the law) | 1.069 [1.061, 1.077] | 1.07 / 1.06 / 1.08 | 1.103 [1.090, 1.116] | 1.10 / 1.10 / 1.11 |
| iaer1005 / iaer1002 (the base alone) | 1.129 [1.113, 1.144] | 1.16 / 1.14 / 1.08 | 1.090 [1.076, 1.103] | 1.11 / 1.09 / 1.07 |
| old opponents: e2cm5 / iaer1002, / vb2 | 1.364, 1.365 | | 1.583, 1.577 | |

- The new base makes IAE and VB about 13 % better at W 20. Both now beat the PX4 port (iaer1005 / e0p_def 1.062), so IAE / VB, not PX4, are the strongest opponents.
- E2's lead over IAE / VB falls from 1.36 to 1.21 at W 20 and from about 1.58 to 1.45 at W 50; it stays above 1 in every wind class (point values).
- Of the 1.21, the wind law gives 1.13 and the rest of E2 (noise awareness, fuller drag calibration) 1.07. The paper must say so (Section 15 item 6).
- Weak point: in strong wind at W 20 the wind law alone gives only 1.03.
- IAE and VB are practically equal to each other (0.998), so they are not two independent confirmations.

## Evaluator output

```
          PASS  M0   9600 rows for 9600 expected flights (600 S7 segments x 16 flyers, tag s7)
          PASS  M1   failed flights 0 + non-entries of unknown class 0; clean non-entries (counted LOST at every c) per flyer {'e2cm5': 3, 'e0cm5': 2, 'iaer5': 2, 'iaert5': 3, 'iaer1005': 3, 'iaert1005': 3, 'iaer2': 3, 'iaert2': 3, 'iaer1002': 3, 'iaert1002': 3, 'vb5': 3, 'vbt5': 3, 'vb2': 3, 'vbt2': 3, 'e0p': 4, 'e0p_def': 9}
          PASS  M2   export rows 9547 for 9547 entered flights, every ds / dg column of W 20 and W 50 finite on 9547 rows
          PASS  M3   C4a / C4b green on the run commit (--tests-green); mode flyer and cfg.sim empty on 9600 of 9600 flights
          PASS  M4a  ('e2cm5',): law finite and positive (sig = 0 bound allowed for ('e2cm5',)), >= 1 update applied, em = law (rel <= 1e-12), moved from build > 1e-06 on 600 of 600 flights (every entered flight; clean non-entries exempt)
          PASS  M4b  e0cm5: law identified, never applied on 600 of 600; the other 14 flyers carry no law on 8400 of 8400
          PASS  M5   GNSS velocity fused on 8400 of 8400 v2-base flights; vel_fused = 0 on 1200 of 1200 PX4 flights
          PASS  M6   events ordered and 4 loops on 9547 of 9547 entered flights; median error at the first loss 1.3 m (<= 3); alt_err <= 12.5 m on 9547 of 9547 rows (max 9.46); wall <= 3600 s on 9600 of 9600
          PASS  M7   v3 branch built and run (v3_flag = 1, v3_Tw > 0 at the entry) on 1200 of 1200 ('e2cm5', 'e0cm5') flights; absent (0, NaN) on 8400 of 8400 others
          PASS  M8   regime features ['law_sig', 'law_T', 'law_q', 'wh_h'] finite on every entered ('e2cm5', 'e0cm5') flight, export = flights table (rel <= 1e-05), none a copy of the class label (distinct values >= 32 and class eta^2 <= 0.99), law_sig = 0 bound allowed for ('e0cm5', 'e2cm5')
          PASS  M10  largest true tilt of every readable ('e2cm5', 'e0cm5', 'iaer5', 'iaert5', 'iaer1005', 'iaert1005', 'vb5', 'vbt5') flight <= 1.5708 rad (90 deg): 4800 of 4800 flights (max 0.882 rad)
          PASS  M8s  strapdown base took effect (no strap_flag in the S7 table; evidence instead): e2cm5 stop-distance curves (W 20 and 50) differ from e2cm3 on 597 of 597 seeds entered by both
          PASS  M8c-iaer5 strapdown base took effect: iaer5 curves (W 20 and 50) differ from iaer2 on 597 of 597 seeds entered by both
          PASS  M8c-iaert5 strapdown base took effect: iaert5 curves (W 20 and 50) differ from iaert2 on 597 of 597 seeds entered by both
          PASS  M8c-iaer1005 strapdown base took effect: iaer1005 curves (W 20 and 50) differ from iaer1002 on 597 of 597 seeds entered by both
          PASS  M8c-iaert1005 strapdown base took effect: iaert1005 curves (W 20 and 50) differ from iaert1002 on 597 of 597 seeds entered by both
          PASS  M8c-vb5 strapdown base took effect: vb5 curves (W 20 and 50) differ from vb2 on 597 of 597 seeds entered by both
          PASS  M8c-vbt5 strapdown base took effect: vbt5 curves (W 20 and 50) differ from vbt2 on 597 of 597 seeds entered by both
S7 MECHANICS PASS
S7 calibration (s78-calib-v1): n 600 segments seeds 94001..94600; DEFF 1.62778 (n_eff 369, k 358, lost allowed on S7 a = 17 of 600); x_max (P2 band, S8) 21 of m_eff 369
DEFF by flyer: e0cm5 1.28, e0p 1.28, e0p_def 1.63, e2cm5 1.03, iaer1002 1.04, iaer1005 1.18, iaer2 1.12, iaer5 1.36, iaert1002 1.11, iaert1005 1.22, iaert2 1.13, iaert5 1.23, vb2 1.11, vb5 1.34, vbt2 1.11, vbt5 1.27
flyer: c20 (lost, mean S) | c50 (lost, mean S) [floor / INFEASIBLE]
  e2cm5: c 1.2 (14, 86.09 m) | c 1.3 (17, 156.31 m)
  e0cm5: c 1.2 (15, 76.16 m) | c 1.2 (13, 118.64 m)
  iaer5: c 1.5 (15, 69.03 m) | c 1.6 (14, 104.38 m)
  iaert5: c 1.5 (12, 69.35 m) | c 1.5 (17, 107.11 m)
  iaer1005: c 1.4 (17, 71.25 m) | c 1.5 (15, 107.58 m)
  iaert1005: c 1.4 (17, 71.20 m) | c 1.5 (16, 107.27 m)
  iaer2: c 1.4 (15, 61.66 m) | c 1.5 (11, 96.83 m)
  iaert2: c 1.4 (16, 60.58 m) | c 1.4 (16, 98.39 m)
  iaer1002: c 1.3 (16, 63.12 m) | c 1.4 (17, 98.72 m)
  iaert1002: c 1.3 (16, 62.75 m) | c 1.4 (16, 98.37 m)
  vb5: c 1.4 (17, 71.14 m) | c 1.5 (14, 107.56 m)
  vbt5: c 1.5 (12, 69.28 m) | c 1.5 (16, 107.30 m)
  vb2: c 1.3 (16, 63.09 m) | c 1.4 (14, 99.11 m)
  vbt2: c 1.4 (15, 60.68 m) | c 1.4 (15, 98.59 m)
  e0p: c 2.1 (17, 44.75 m) | c 2.5 (17, 73.84 m)
  e0p_def: c 0.8 (16, 67.09 m) | c 0.8 (13, 102.74 m)
chosen member per family (W 20, mean S at its own c): IAE: iaer1005, VB: vb5, PX4: e0p_def
strongest member on the SAME base as E2 (secondary S1b): IAE: iaer1005, VB: vb5
regime e2cm5: k 3, n per group [210, 59, 328], c per group [1.0, 1.2, 1.0], INFEASIBLE [False, False, False]; in-sample mean S 93.83 m, lost 29
regime e0cm5: k 3, n per group [310, 225, 63], c per group [1.0, 0.9, 1.1], INFEASIBLE [False, False, False]; in-sample mean S 82.25 m, lost 27
```

## Exploratory, AFTER the freeze (director, 2026-12-22): self-reported stop against one fixed stop distance

Not in the criteria; S7 only; changes nothing frozen. `analysis/diag_s7c/fixed_stop.py`. FIXED = the largest single stop distance with at most 17 of 600 lost, per flyer.

| flyer | W 20: self stop / fixed stop, mean S m | ratio | Spearman(own stop, true run) | share of the true run used | W 50 ratio |
|---|---|---|---|---|---|
| e2cm5 | 86.1 / 78.7 | 1.09 | 0.64 | 0.45 | 1.25 |
| e0cm5 | 76.2 / 73.0 | 1.04 | 0.34 | 0.57 | 1.02 |
| iaer1005 | 71.2 / 71.5 | 1.00 | 0.33 | 0.62 | 1.04 |
| vb5 | 71.1 / 72.3 | 0.98 | 0.33 | 0.62 | 1.02 |
| e0p_def | 67.1 / 72.4 | 0.93 | 0.10 | 0.53 | 0.94 |

- Reviewer question found here: "why not simply stop at a fixed distance?" For IAE, VB and PX4 the own bound is worth nothing over that; for E2 it is. This baseline is not in the S8 criteria.
- E2's self stop against the best competitor with a fixed stop: 1.19 (W 20), 1.43 (W 50).
- True run before leaving +-10 m: median 155 m (E2) against 111 m (iaer1005), ratio 1.40; only 1.21 of it reaches the metric, because the worst few per cent of flights set c.
- E2's lost flights at W 20 by class (light / moderate / strong): 2 / 3 / 9.
