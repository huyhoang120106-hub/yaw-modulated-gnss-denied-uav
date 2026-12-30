# Run `fc`: the fair comparison before S8 (criteria; written before any flight of it)
User 2026-12-22: "Làm lượt fc", after `PRE_S8_REVIEW.md`. This commit holds code, tests and criteria only. **It flies only when the user names the run.**

## 1. Question
Does E2 win because it learns today's wind law, or because every 3D rival was given a badly set constant one (sigma 1.2-1.8 m/s, T 13-20 s, q 0.01, whatever the wind)? Bug L32.

## 2. Flyers (tag `fc`, `checks/s5_check.m`; one change each to an existing flyer, which stays as it is)

| flyer | change | why |
|---|---|---|
| `e2cm5` | none | ours; also proves that the run equals the older ones (check X) |
| `e0cm5_q05`, `iaer1005_q05`, `vb5_q05` | q 0.05 | the user's decision of 2026-12-04 |
| `e0cm5_q10`, `iaer1005_q10` | q 0.10 | the best constant in 2D (`RC.md`, `S3.md`) |
| `e0cm5_med`, `iaer1005_med` | sigma 0.6458, T 7.206, q 0.03418 | median of the 597 laws E2 v5 identified on the S7 calibration segments |
| `e0cm5_pool`, `iaer1005_pool`, `vb5_pool` | sigma 0.7495, T 7.4598, q 0.05831 | the one law that fits the MEAN structure function of those 597 laws |
| `iaer1005_our` | the calibration figure-eight of E2 (60 m, heading changes, all loops) | the path was a hidden advantage of E2 |
| `e0p_def_cm` | magnetometer without soft iron and motor-current field | the other flyers get a heading with white noise only |

- The constants come from S7 calibration data (`experiments/ml/s7_const_law.py`, table `S7_e2_laws.csv`), are exact (no +-20 % draw as the E0 values have) and hold from the first step. `config/p3n_wlaw.m`.
- A constant tuned with E2's own identification on 600 flights of the same sites is a STRONG rival: a real user would not have it. That is intended.
- Not covered: IAE and VB still have no noise awareness and fit the drag with the forms L or Q (E2 also M). `e0cm5_*` has everything E2 has except the learned law, so the LAW family is the clean test.
- The unchanged rivals come from older runs of the same 139 segments: `iaer1005`, `vb5`, `e0p_def` (c0d), `e0cm5` (v5).
- Not here: the Goodall-type tuner (L34); it needs its own design and the user's decision.

## 3. Run and evaluation
- 139 dev segments (`v5_seeds`), set `s3`, split `pair`, 13 flyers = **1807 flights**, nparts 80 (coprime with 13), post `s5_check('fc')`. About 80 flight-hours on 40 machines: roughly 3 h. No S7 and no S8 segment.
- Evaluator `experiments/ml/fc_eval.py`, tests `test_fc_eval.py`. Mechanics, all must pass, else no ratio is printed: K0-K3 (rows, files, no override, export), K4 (tests green),
  **L** (every rival holds exactly its constant law at the entry; only `e2cm5` applied an identified one; base flag), **X** (`e2cm5` has the L20 and L50 of the runs c0d and v5 within 1e-6).
- Score as in V5 / C0: S at equal safety, one scale c per flyer, cross-fitted over two halves of whole days, 90 % day-cluster bootstrap that re-chooses c. W 20 main, W 50 beside it. Per class: point ratios, descriptive.
- Families: LAW {e0cm5 and its 4 constants}, IAE {iaer1005, its 4 constants, `_our`}, VB {vb5, `_q05`, `_pool`}, PX4 {e0p_def, `_cm`}. The strongest member = the largest mean S **on these same segments**, per width:
  chosen after the fact in favour of the rival, so our lead can only look smaller.
- AHEAD: lower end > 1. BEHIND: upper end < 1. LEVEL: otherwise (not "equal"). The interval of the law ratio was about +-0.03 on these segments (`COND.md`), so a lead of about 4 % is visible.

## 4. Reading, fixed now
| LAW family | what follows |
|---|---|
| AHEAD at W 20 | "learning in the flight beats the best constant law" becomes a gated hypothesis of S8 (P3), beside P1 |
| AHEAD at W 50 only | that claim is made at +-25 m only; none for the law at +-10 m |
| LEVEL at both | the claim becomes "as far as the best constant law, with nothing tuned beforehand"; the user reconsiders the journal |
| BEHIND at a width (and not AHEAD at the other) | no claim that learning flies farther; stop and ask the user |

- IAE, VB, PX4: every member that beats the present S8 opponent of its family replaces it. A family where E2 is not AHEAD at W 20 loses the claim "farther than" for that family unless S7 / S8 show it.
- In every case: the strongest members are then flown on S7 (600 segments), their scales frozen, and only then S8. No change of E2 follows from this run.
- Dev numbers never enter the paper as results.
