# S7 freeze

Calibration file: `analysis/staged/env/S7_calib.json` (format s78-calib-v1), sha256
`f761439106bc18fbfb07b5dad4443d1d6836f584c0e5ff8b7eaab0edb10a8a08`. It is the only thing S8 judging reads from S7 (S78_criteria.md Section 4).

- Flights: run 50616642830 (commit 9a0be34), estimators frozen at cac31e1; 600 calibration segments 94001-94600 x 10 flyers.
- Evaluator: `experiments/ml/s78_eval.py calibrate --features s7_features.csv --flights s7_flights.csv --segments data/s7/s7_segments.csv --tests-green`
  at commit d9b1945 (M8 amendment, S78_criteria Section 12, user 2026-12-20); tests green on d9b1945.
- From here a change to an estimator, the mission, the export, the evaluator or this file needs the user (S78_criteria Section 4); S8 test data is
  untouched (93201-93800 not built, no test day read).

## Calibration output (verbatim)

```
          PASS  M0   6000 rows for 6000 expected flights (600 S7 segments x 10 flyers, tag s7)
          PASS  M1   failed flights 0 + non-entries of unknown class 0; clean non-entries (counted LOST at every c) per flyer {'e2cm3': 3, 'e0cm3': 2, 'iaer2': 3, 'iaert2': 3, 'iaer1002': 3, 'iaert1002': 3, 'vb2': 3, 'vbt2': 3, 'e0p': 4, 'e0p_def': 9}
          PASS  M2   export rows 5964 for 5964 entered flights, every ds / dg column of W 20 and W 50 finite on 5964 rows
          PASS  M3   C4a / C4b green on the run commit (--tests-green); mode flyer and cfg.sim empty on 6000 of 6000 flights
          PASS  M4a  ('e2cm3',): law finite and positive, >= 1 update applied, em = law (rel <= 1e-12), moved from build > 1e-06 on 600 of 600 flights (every entered flight; clean non-entries exempt)
          PASS  M4b  e0cm3: law identified, never applied on 600 of 600; the other 8 flyers carry no law on 4800 of 4800
          PASS  M5   GNSS velocity fused on 4800 of 4800 v2-base flights; vel_fused = 0 on 1200 of 1200 PX4 flights
          PASS  M6   events ordered and 4 loops on 5964 of 5964 entered flights; median error at the first loss 1.36 m (<= 3); alt_err <= 12.5 m on 5964 of 5964 rows (max 9.46); wall <= 3600 s on 6000 of 6000
          PASS  M7   v3 branch built and run (v3_flag = 1, v3_Tw > 0 at the entry) on 1200 of 1200 ('e2cm3', 'e0cm3') flights; absent (0, NaN) on 4800 of 4800 others
          PASS  M8   regime features ['law_sig', 'law_T', 'law_q', 'wh_h'] finite on every entered ('e2cm3', 'e0cm3') flight, export = flights table (rel <= 1e-05), none a copy of the class label (distinct values >= 32 and class eta^2 <= 0.99), law_sig = 0 bound allowed for ('e0cm3',)
S7 MECHANICS PASS
S7 calibration (s78-calib-v1): n 600 segments seeds 94001..94600; DEFF 1.62778 (n_eff 369, k 358, lost allowed on S7 a = 17 of 600); x_max (P2 band, S8) 21 of m_eff 369
DEFF by flyer: e0cm3 1.14, e0p 1.28, e0p_def 1.63, e2cm3 1.46, iaer1002 1.04, iaer2 1.12, iaert1002 1.11, iaert2 1.13, vb2 1.11, vbt2 1.11
flyer: c20 (lost, mean S) | c50 (lost, mean S) [floor / INFEASIBLE]
  e2cm3: c 1.2 (15, 67.72 m) | c 1.2 (15, 142.55 m)
  e0cm3: c 0.9 (16, 61.85 m) | c 1 (9, 101.60 m)
  iaer2: c 1.4 (15, 61.66 m) | c 1.5 (11, 96.83 m)
  iaert2: c 1.4 (16, 60.58 m) | c 1.4 (16, 98.39 m)
  iaer1002: c 1.3 (16, 63.12 m) | c 1.4 (17, 98.72 m)
  iaert1002: c 1.3 (16, 62.75 m) | c 1.4 (16, 98.37 m)
  vb2: c 1.3 (16, 63.09 m) | c 1.4 (14, 99.11 m)
  vbt2: c 1.4 (15, 60.68 m) | c 1.4 (15, 98.59 m)
  e0p: c 2.1 (17, 44.75 m) | c 2.5 (17, 73.84 m)
  e0p_def: c 0.8 (16, 67.09 m) | c 0.8 (13, 102.74 m)
chosen member per family (W 20, mean S at its own c): IAE: iaer1002, VB: vb2, PX4: e0p_def
regime e2cm3: k 3, n per group [291, 247, 59], c per group [1.0, 1.0, 1.2], INFEASIBLE [False, False, False]; in-sample mean S 75.24 m, lost 28
regime e0cm3: k 3, n per group [278, 258, 62], c per group [0.9, 0.7, 0.9], INFEASIBLE [False, False, False]; in-sample mean S 65.72 m, lost 19
calibration written: S7_calib.json (sha256 f761439106bc18fbfb07b5dad4443d1d6836f584c0e5ff8b7eaab0edb10a8a08)
```
