# DG2 (second dev gate) criteria: does E2 v3, with a stop scale it learns per wind regime, beat PX4 at equal safety on unseen dev segments?

Written 2026-12-14 by Research, **before any DG2 flight**, committed with `experiments/ml/dg2_eval.py`, `dg2_segments.py`, the planted tests
`experiments/ml/test_dg2_eval.py`, the segment list `DG2_dev_segments.csv` and `experiments/p2/dg2_seeds.m`. **Revision 2026-12-14, the director's decisions Q1-Q3 (Section 11), still before any DG2 flight:** 5-fold day-grouped cross-fit instead of two halves; all 64 segments; the wind feature is a 10 s mean BEFORE the entry. Governing: `CLAUDE.md`; `decisions.md` 2026-12-14
("Main claim: E2 identifies the wind regime itself and uses a regime-dependent safety scale"); `DG_dev_criteria.md` and `DG_dev.md` (the DG FAIL);
`S78_criteria_draft.md` Section 12 (safety map). The evaluator imports `dg_eval`, `s5_eval`, `s78_eval`; nothing is copied except the mechanism checks.
No flight, no `ci/sim_request.json`, no 93xxx / 94xxx seed. On a FAIL: hypotheses only, stop, no re-tuning on these segments, to the user. **Never a paper result.**

**What changed since DG.** DG FAIL (`DG_dev.md`): E2 v2 was more accurate (L20 150 vs 122 m) but one scale could not fit its bound across wind classes (NEES60 by class
0.69 / 0.67 / 2.5), R(e2cm2 / e0p_def) = 0.901, 90 % [0.811, 1.225]. Since then: E2 v3 (L28 fix, flyers `e2cm3` / `e0cm3`) and the user's main claim: E2 learns to
recognise the regime from what it senses and uses one scale per regime; the competitors do not identify the wind and keep one calibrated scale.

## 1. Question and meaning of the outcomes

Q: at equal target safety (lost <= 5 %), does `e2cm3` with a regime-dependent scale learned without truth labels fly a larger safe distance than `e0p_def` (PX4,
drag fusion off, the shipped default) and than `e0p` (drag on), at corridor W 20 (+-10 m), on segments that no 3D run has flown?

| outcome | meaning |
|---|---|
| PASS | the rule of Section 7 holds with every mechanism intact: development may go on to the S7 preparation decision (the S7 freeze still needs the user). No claim. |
| FAIL | mechanism-clean run, a gate failed (the report names which): hypotheses only, the user decides. |
| VOID | a mechanism check failed (including a label-like feature): the flights do not measure what the gate asks; no ratio is read; fix the defect (tested) and re-fly; not a re-tune. |
| INCOMPLETE | an input is missing (truth-isolation tests not confirmed green, or a required column absent). Never PASS. |

## 2. Flyers and flights

11 flyers (names of `config/p3n_flyers.m`): `e2cm3` (ours: v2 base + E2 v3, law applied), `e0cm3` (ablation: identifies the law, never applies it), `e2cm2` (v2, the step
v2 -> v3), the six competitors on the same v2 base `iaer2 iaert2 iaer1002 iaert1002 vb2 vbt2`, and the unchanged PX4 ports `e0p` (drag on), `e0p_def` (drag off;
`EKF2_ABL_LIM` 0.8). 64 segments x 11 flyers = **704 flights**, tag `dg2`, split `pair`. Wall time GIẢ THUYẾT 0.64 h (704 x 0.91 / 1000 on 40 jobs, `DG_dev_criteria.md`
Section 2, other flyer mix). The run request is written by the director only when the user names the run.

## 3. Segments (fixed now; file `DG2_dev_segments.csv`: seed, source, day, class, fold)

**Rule.** Start from the 150 dev-bank segments (`data/s3_segments.csv`, seeds 92651-92800). Remove: WQC-rejected (`data/s3_qc.csv`, qc_ok = 0): **7** (92696 92699 92753
92759 92772 92775 92787); rule-H unflyable among the QC-accepted (`experiments/wd/wind_fly.fly_check` on `data/s3_wind.mat`, the cleaned wind; there is no `s3_fly.csv`,
H is recomputed): **4** (92765 92774 92782 92792; the same 4 of 143 as `S7_data_criteria.md`); flown in any 3D run: **76** = the 60 S6 / DG seeds
(`experiments/p2/s6_seeds.m`; S5 5f / 5g / L25 / L28 diagnoses are all inside S6 or RN_PRE) + the 16 of `rn_pre_seeds.m` including the replaced 92775 (5f seeds 92651 92701
92751 are in RN_PRE); 92801-92850 (S5 unit tests) are outside the bank. **Left: 64** (the one overlap, 92775, is counted once). Rebuilt by `dg2_segments.py`; the test
re-derives the list and fails if the committed file differs.

| class (bank label, used ONLY for reporting) | unseen and clean | needed for 20 / 20 / 20 |
|---|---|---|
| light | 23 | 20 |
| moderate | 25 | 20 |
| strong | **16** | 20 |

**20 / 20 / 20 is impossible: the bank holds only 16 unseen strong segments (QC- and H-clean).** I did not reuse S6 segments. **Decided by the director (Q2, 2026-12-14, before any DG2 flight): all 64**; class labels for reporting only. Reasons: fly all 64 (23 / 25 / 16): more data in every class, G2's limit stays floor(0.05 x 64) = 3 (as the brief's 3 of 60), no arbitrary trimming. Alternatives:
56 = 20 / 20 / 16 balanced by trimming the two larger classes (G2 limit 2), or 60 with 4 S6 strong segments reused (not recommended: DG already flew them with
the competitors and E2 v3 was fixed after reading DG). Sources: asit 24, motus 20, wfip2 z21 21 m 20; 43 measurement days.

**What was already seen, stated openly.** (a) No 3D flight and no 3D log of these 64 exists. (b) All 150 segments were flown by the 2D programme (RN full, 5250 flights, and
earlier stages), and 2D diagnostics read individual ones (e.g. 92754 92758 92761 92768 in RQ; 92707 92793 in WL_diag, dated 2026-11-30, 2D versus 3D engine of those Octave
flights `chưa kiểm`). So the wind of these segments is not new to the development, only the 3D flights are. (c) **32 of the 64 segments lie on measurement days that also
hold S6 segments** (day-level weather seen in DG). (d) E2 v3 (sensor-only vbz, shaped known noise) was designed after the DG result and diagnoses on S6 seeds 92661 / 92712 / 92760
(L28); none of those is here. A PASS says "worth going on", never "E2 beats PX4"; the claims stay with S7 (94001-94600) and S8 (93201-93800). The evaluator refuses any
segment set that is not exactly these 64 seeds, and any seed of S6, RN_PRE or the forbidden blocks.

## 4. The five folds (fixed now; director's decision Q1)

Whole measurement days: key `<source>|<day>`; fold = integer value of SHA-256 of `<source>|<day>|dg2-fold` **mod 5** (`dg2_eval.fold_of`). Every flyer (the E2 regime rule AND every
competitor's one c) is chosen on the four other folds and judged on the held-out fold, so every segment is judged once by a scale that never saw its fold (or its day).
**The plain salt `dg2-fold` gave folds of 12 / 3 / 6 / 19 / 24 segments** (43 days are few and uneven): too unbalanced to learn from. Rule fixed in `dg2_segments.py` before trying
other salts: `dg2-fold`, `dg2-fold-2`, ... are tried in order and the first whose five folds all hold 9-17 segments (64 / 5 = 12.8) is used. That was the
**18th: `dg2-fold-18`** (17 earlier salts failed the size rule). Metadata only; no flight exists. Result (the file is the list; the test re-derives it):

| fold | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| segments | 9 | 17 | 10 | 17 | 11 |
| days | 8 | 12 | 6 | 8 | 9 |
| light / moderate / strong | 5 / 2 / 2 | 2 / 7 / 8 | 5 / 1 / 4 | 4 / 12 / 1 | 7 / 3 / 1 |

The class mix of the folds is uneven (strong: 8 in fold 1, 1 in each of folds 3 and 4); the class label plays no part in folds or groups; the unevenness is reported, not repaired.
(History: the first draft used two halves, salt `dg2-half`; replaced by the decision above.)

## 5. The regime features (what E2 senses; no truth, no class label)

Every feature is a quantity of the flyer itself at the final entry (the loss the stop rule is applied to; the law is re-identified every 10 s over its window, so this is the
latest one). Source: the export (`P3N_EXPORT`, dref `entry`), checked against the flights table.

| feature | column | what it is | exists? |
|---|---|---|---|
| gust intensity | `law_sig` | E2 law sigma, m/s | yes: export `p3n_export.m:38-40`, flights table `s5_check.m:69` (law_*). The two must agree (M8) |
| gust time constant | `law_T` | E2 law T, s | yes, as above |
| mean-wind drift | `law_q` | E2 law q (random-walk noise of the mean wind), m/s/sqrt(s) | yes, as above |
| wind strength | `wh_h` = hypot(`wh_n`, `wh_e`) | the flyer's own horizontal MEAN wind estimate over the **last 10 s before the entry**: `wh_n`, `wh_e` are the means of the north / east components of `wind_hat` (mean + gust, `lg.wind = nav.wind`) over the logged samples in (te - 10 s, te]. No look-ahead; GNSS is still available then (director, Q3). Reading: mean of the components, then the speed (the mean wind), not the mean of instantaneous speeds | **NO: `env.wind_hat` is logged (`p3n_log.m:48`) but not exported. New export columns `wh_n`, `wh_e`: Ticket** |

Transform: x -> log(max(x, floor)) with floors 0.05 (`e1g_params sig_floor`), 0.1 s, 1e-3 (`e2_qfloor`), 0.1 m/s; then standardised with the mean and sd of the
selection folds. **Not used, on purpose:** the tilt (the only logged tilt, `env.tilt`, is the TRUE tilt, `p3n_log.m:47`: truth; the flyer-side tilt of a hover is a monotone
function of its wind estimate, so `wh_h` carries it), `r95_0` (the filter's own position bound at the first sample AFTER the entry, i.e. look-ahead: it would make the group depend on the bound it then scales; used only in the
logged common variant), `cls`, `vib`, `L*`, `cen*`, `ds*`, `dg*`, `nees*`, `alt_err`, any truth-side or post-flight column (`FORBIDDEN_FEATURES`; the feature code asserts it).
Four features, fixed now, not selected on data; two logged variants (law features only; common features `wh_h`, `r95_0` for every flyer) never gate. If `wh_h` is noisy (one
sample of a filter whose wind state had the L28 leak) the variant without it shows it.

## 6. The regime rule (exactly)

On the selection folds (the four other folds; n flights, repeats allowed in the bootstrap): the flights with finite features are standardised; **k-means, k = 3 fixed now**; Lloyd, 10 initialisations
drawn by `numpy.random.default_rng(20261215)` from the distinct rows, the lowest inertia wins (ties: first); fewer than 3 distinct rows: k = their number. Each group gets
`dg_eval.select_idx` on its own flights: the c with the **largest mean safe distance S among those with lost <= floor(0.05 n_g)** (ties: smaller c); no such c: the fewest lost,
flagged INFEASIBLE. (The brief says "the largest c"; with S falling with c the DG rule picks the smallest feasible c, which is what the DG evaluator does and what I
implemented; a literal "largest c" would be the most cautious c on the grid, not equal safety.) A flight with no features (a non-entry) takes no part in the groups, is lost
at every c and counts in G2. A judged flight takes the c of the nearest selection centroid. Cross-fit by the five day-grouped folds of Section 4: learn on four folds, judge the fifth, five times; every
segment is judged once by a model that never saw its fold (test: changing the held-out fold changes neither its model nor its one-c scale). Groups are labelled low / mid / high by the centroid of
`wh_h` (reporting and pooling over the five folds only). **The one-c E2 result is logged** (`e2cm3` with one cross-fitted c, as DG), and so is `e0cm3` with the same regime rule on its
own features (identifies the law, never applies it): the pair `e2cm3@R / e0cm3@R` separates "the law applied in the filter" from "a regime-dependent scale".
Competitors: their own bound, **one** c, chosen on the four other folds and judged on the held-out one (the same five-fold cross-fit as E2).

## 7. The PASS rule (exactly)

Safe distance S(c) = ds20(c) x (1 - dg20(c)), lost earns 0, non-entry lost at every c (as DG). R = pooled S of the first flyer / pooled S of the second over the 64 judged
segments. Day-cluster bootstrap, 2000 replicates, seed 20261214, the days of each of the five folds resampled separately; **each replicate re-learns the groups (k-means) and every scale** on the four
other resampled folds and judges the held-out resampled fold; 5th percentile is the lower bound (one-sided 95 %).

PASS = all mechanism checks (Section 8) AND
- **G1** R(e2cm3 regime / e0p_def one-c) > 1.00 AND its 5th percentile > 1.00;
- **G2** `e2cm3` regime lost pooled over the judged segments <= floor(0.05 x 64) = **3** (non-entries lost). **Kept under the five-fold design** because a perfectly calibrated regime rule meets it about as often as the one-c reference does (Section 10: 0.52 against 0.48), the condition the director set;
- **G3** R(e2cm3 regime / e0p one-c) > 1.00 AND its 5th percentile > 1.00;
- **GG** every learned group (pooled over the five folds by rank) with n >= 10 judged flights is not improbably unsafe: fail when P(X >= lost | n, 0.05) < 0.05, one-sided exact
  binomial (the group fails from 3 lost for n = 10-16, from 4 for n = 17-28, from 5 for n = 29-40). **Adjusted from the brief ("judged lost > 2 when n >= 10") BEFORE
  the run:** a fixed "> 2" is a 1 % test at n = 10 but a 32 % false alarm at n = 40 at a true 5 %; the binomial rule is about 1-5 % per group at any n; at n = 10 it
  coincides with "> 2". Groups with n < 10 are reported only. The group counts and lost counts are printed, so the reader can apply any other rule.

G1 and G3 together with G2 and GG are an intersection-union (no multiplicity correction). The reference's lost rate is printed and flagged "unequal safety" beyond 2 points
(logged).

## 8. Mechanism checks (any FAIL: VOID, no ratio read)

As DG, with 704 expected rows (M0) and the DG constants for M1-M3, M5, M6, plus: **M4a** the law is updated on EVERY entered `e2cm3` and `e2cm2` flight (finite, positive,
>= 1 update applied, em = law, moved from build; clean non-entries exempt); **M4b** `e0cm3` identifies the law and never applies it, the other 8 flyers carry no law;
**M5** GNSS velocity fused on the 9 v2-base flyers, 0 on both PX4; **M7 the v3 flag ran:** `v3_flag` = 1 on every readable `e2cm3` / `e0cm3` flight and `v3_Tw` finite and > 0
at the entry of every entered one (the known-noise window of `e3g_post.m:168`, so the branch really executed), `v3_flag` = 0 and `v3_Tw` empty for every other flyer;
**M8 the regime features are real and not the label:** the four features finite and in range on every entered `e2cm3` / `e0cm3` flight, the export's law equals the flights
table's (rel <= 1e-5), no feature has fewer distinct values than half its flights or a between-class share of variance (eta^2) above 0.99 against the bank's class label
(a copy of the label; a genuine wind estimate correlates with the class but far less: the test plants a 0.3-0.95 case that must not void). A missing required column (flights:
`v3_flag`, `v3_Tw`, ...; export: `wh_n`, `wh_e`, `law_*`, `r95_0`): INCOMPLETE. The class label is read ONLY by M8, the per-class report and the group x class table; a test shuffles it and the
regime result is identical to 1e-12.

## 9. Logged, never gates

All 11 flyers' one-c cross-fits (c, judged S, lost); per fold the groups (centroid in natural units, selection n, c, INFEASIBLE, judged n, lost, mean S); R with 90 % interval
and WIN / PAR / LOSE for `e2cm3@R` against `e0cm3`, `e2cm2`, the six competitors, `e0cm3@R`, `e2cm3` one-c (what the regime scale adds), and for one-c `e2cm3` against `e0p_def`,
`e0p`, `e0cm3`, `e2cm2` (the v2 -> v3 step); leave-one-day-out range; segments where E2 flies farther; R and lost per wind class; the group x class table and the mean share of
the majority class (1/3 = unrelated, 1.00 = the groups are the label); the **placebo** (200 random groupings with the learned sizes, share of placebos at least as good);
the two feature variants; W 50 point ratios; per flyer L20, own-bound (c = 1) lost rate, NEES60 / 3-DoF, velocity at the loss; and the **exchangeable reference** (Section 10).

## 10. Statistical power, honestly (GIẢ THUYẾT where marked)

- **Spread of the ratio.** DG's own bootstrap intervals give sd(log R) = (ln 1.225 - ln 0.811) / (2 x 1.645) = 0.125 for G1 and 0.127 for G3 (`DG_dev.md` lines 36-37;
  60 segments); the old-flyer simulation gave 0.095 / 0.122 (`DG_dev_criteria.md` Section 9). With 64 segments but a re-learned k-means and 3 scales per replicate I take
  0.13-0.18 (GIẢ THUYẾT). Normal approximation: the true R at which the 5th percentile clears 1 with probability 50 % / 80 % is exp(1.645 s) / exp(2.487 s) = 1.23 / 1.36 (s = 0.125),
  1.28 / 1.45 (s = 0.15), 1.35 / 1.57 (s = 0.18). Not simulated: the false-PASS rate at R = 1 (chưa kiểm).
- **Where E2 stood.** DG: in-sample one-c R(e2cm2 / e0p_def) = 1.034 and cross-fit 0.901 (by class light 1.020, moderate 0.866, strong 0.813). So the regime scale plus v3
  must add about 1.23 / 0.901 = 1.4 (even chance) to 1.5 (80 %) over DG's cross-fit number, assuming PX4 does not move on other segments (GIẢ THUYẾT); what a per-class
  oracle scale would give on the DG logs is `chưa có số` (the DG tables are not in the repo). A PASS is not the expected case; the gate exists to know this before S7.
- **G2 is a coin flip even for a perfect rule, but now for the one-c competitors too.** A scale chosen with floor(0.05 n) allowed lost on n selection flights is the (n - a)-th order
  statistic of the need, so a new flight is lost with probability (a + 1) / (n + 1) whatever the distribution (exchangeable, continuous need). With two halves and k = 3 the group
  selection sets had about 10 flights, a = 0, p = 9 %. With five folds the selection set has 47-55 flights, groups of about 16-18, a = 0, p = 1/17-1/19 = 5.3-5.9 %; the one-c scale
  has a = 2, p = 3/48-3/56 = 5.4-6.2 %. Exact convolution of binomials with the REALISED fold sizes (9, 17, 10, 17, 11) and equal groups (the evaluator prints the same for the
  realised groups, for both rules); no day clustering, so optimistic; computed 2026-12-14 by an inline script (`scipy.stats.binom`):

  | design | expected lost of 64 | P(<= 3) | 95th percentile |
  |---|---|---|---|
  | one c per flyer, **5 folds** (E2 one-c and the competitors) | 3.76 | 0.476 | 7 |
  | **regime k = 3, 5 folds (this document)** | **3.58** | **0.516** | 7 |
  | (superseded) one c, two halves | 3.91 | 0.446 | 7 |
  | (superseded) regime k = 3, two halves | 5.53 | 0.186 | 9 |

  So G2 = 3 is kept (the director's condition holds: 0.52 against 0.48), and E2 regime and the competitors are judged at the same expected lost rate (about 5.6-5.9 %): equal safety
  by construction. The price is that G2 is still a near coin flip for any flyer, a perfect one included: PASS has probability at most about 0.52 times P(G1, G3, GG) (GIẢ THUYẾT: product,
  the events are positively dependent). Not a bug; it is what 5 % of 64 flights means.
- **GG** false alarm at a true 2 / 3.3 / 5 % lost rate, three groups of 21: 0.2 / 1.4 / 5.6 % (binomial, independent). **G2** false fail at p = 2 / 3.3 / 5 % with n = 64: 3.9 / 16 / 40 %.
- **Five folds and the bootstrap.** Each replicate re-learns five k-means fits and 5 x 11 one-c scales (evaluator run time at 2000 replicates `chưa đo`). The spread of R under
  five folds is `chưa có số` (DG's 0.125 was for two halves); I keep s = 0.13-0.18 as the working range.

## 11. Decisions of the director, before any DG2 flight (2026-12-14), and what stays open

- **Q1 decided by the director 2026-12-14, before any DG2 flight: (c) 5-fold day-grouped cross-fit** (balanced safety by construction), implemented in `dg2_eval.py` with tests; fold rule SHA-256 of
  `<source>|<day>|dg2-fold` mod 5 with the fixed salt sequence of Section 4 (the plain salt gave 12 / 3 / 6 / 19 / 24 segments); G2 kept at <= 3 of 64 because the exact reference gives 0.52 for the
  regime rule against 0.48 for one c (Section 10). The user's earlier phrase "day halves" is replaced by this decision (the director's authority, recorded).
- **Q2 decided by the director 2026-12-14, before any DG2 flight: all 64 segments (23 / 25 / 16)**; class labels only for reporting.
- **Q3 decided by the director 2026-12-14, before any DG2 flight:** no look-ahead: `wh_h` is the mean horizontal wind estimate over the last 10 s BEFORE the entry (Section 5; ticket in Section 12).
  `r95_0` (first sample after the entry) is therefore kept out of the regime features, as already written; it appears only in the logged common-feature variant and is look-ahead there too (a reviewer may say so).
- "largest c" in the brief = the DG reading (largest mean safe distance among the feasible c): confirmed by the director.
- **Open, not mine:** (1) k = 3 and the four features are fixed by the brief, not chosen on data; (2) wh_h's reading "mean of components, then speed" (Section 5) versus "mean of instantaneous speeds":
  one line to change before flights if you prefer the latter; (3) the folds are uneven in class (strong 8 / 2 / 4 / 1 / 1).

## 12. Ticket for the estimator / operations team (`checks/s5_check.m` tag `dg2`; I did not touch it)

1. `checks/s5_check.m` `case 'dg2'`: `seeds = dg2_seeds();` (`experiments/p2/dg2_seeds.m`, committed, 64 seeds, = `DG2_dev_segments.csv`); expected flyers, in this order:
   `e2cm3 e0cm3 e2cm2 iaer2 iaert2 iaer1002 iaert1002 vb2 vbt2 e0p e0p_def`; tag string `dg2` in every row; set `s3` (guard `s3_qc.csv`; all 64 are qc_ok = 1 and rule-H clean); split `pair`.
   Output `dg2_flights.csv` and `dg2_features.csv`.
2. **Flights table** = the `dg` columns (`REQ_FLIGHT_COLS` of `dg_eval.py`: tag seed flyer exists readable log_finite entered nonentry_class mode cfg_sim_n wall t_loss t_det t_regain t_f8
   t_runup t_entry n_loops e_first law_present law_sig law_T law_q n_law_app c3a_err c3_move vel_fused; optional v_first) **plus two new columns, every readable flight:**
   - `v3_flag`: 1 if the flyer was built with `fc.post.e2_v3` (`e2cm3`, `e0cm3`), else 0;
   - `v3_Tw`: the value of `E.v3_Tw` (`e3g_post.m:168`, the Gauss-Markov window of the known noise) at the entry; NaN for a flyer without the v3 branch and for a non-entry. It needs a
     field in `P3N_FLYER_LOG` (estimator team: where `E` lives in the flyer state is `chưa kiểm`).
3. **Export** (`p3n_export`, dref `entry`, `CF = 0.1:0.1:4`, `Wv = [20 50]`): the current columns, **appended after `cal_ok`** (no existing column moves) `wh_n`, `wh_e`: the **mean over the last 10 s BEFORE the entry** of the flyer's own
   wind estimate, `mean(e.wind_hat(1:2, k), 2)` with `k = find(e.t > te - 10 & e.t <= te)` (the log holds samples from the first loss on, so pre-entry samples exist; at 1 Hz about 10 of them, `chưa kiểm`: the logging period `n_log`), NaN if there is none. No sample after the entry may be used. These are flyer-side
   estimates (`lg.wind = nav.wind`); **never export `env.tilt`, which is the true tilt.** Must be finite for every entered `e2cm3` / `e0cm3` flight (M8); for the competitors and PX4 a NaN only
   disables their logged common-feature variant.
4. Unit test for the new columns in the pattern of `tests/test_p3n_dgcheck.m` (estimator team's area); tests green on the run commit (`--tests-green` needs the workflow `tests` run id).
5. `ci/sim_request.json` for tag `dg2` only when the user names the run. Evaluation (the segments file carries the `fold` column; the evaluator re-derives it from the rule):
   `python3 -I experiments/ml/dg2_eval.py --flights dg2_flights.csv --features dg2_features.csv --segments analysis/staged/env/DG2_dev_segments.csv --tests-green --out DG2.txt`
   (exit 0 PASS, 1 FAIL, 2 INCOMPLETE, 3 VOID). Workflow `tests` runs `test_dg2_eval.py` (pandas, numpy, scipy; about 15 s).

## 13. Debate, hostile reviewer (2026-12-14, short)

Innovator: the first gate in which the scale is learned per regime from the flyer's own law and the interval counts the learning (k-means and scales re-fitted in every bootstrap
replicate). Pragmatist: 704 flights, about 0.6 h, evaluator in seconds; only one new export column. Contrarian: (1) the segments are unseen in 3D but not in 2D, and 32 share days with S6;
(2) three scales from groups of about 17 are noisy and a = 0 gives 5.3-5.9 % rather than 5 % (Section 10), though the one-c competitors have the same slack; (3) the features are four numbers I chose, one of them a single noisy sample, and k = 3 is
not data-driven; (4) competitors get no regime rule in the gate (logged with common features, point only); (5) a PASS can vanish on S7 where c is calibrated on 600 segments. Each is stated,
not hidden; none is fixable on this bank (Q1 is the one that can be fixed by design). Not supported yet: any distance claim, the false-PASS rate, the spread of the new flyers, the benefit of
the regime scale on real logs.
