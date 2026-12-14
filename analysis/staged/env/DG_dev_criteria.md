# DG (dev gate) criteria: does E2 itself beat PX4 drag-off at equal safety on dev?

Written 2026-12-14 by Research, **before any DG flight**, committed with the evaluator `experiments/ml/dg_eval.py` and its planted tests
`experiments/ml/test_dg_eval.py`. Governing: `CLAUDE.md`; `decisions.md` 2026-12-14 ("E2 v2 base", "Main claim at equal safety"); `S6_criteria.md`
Section 1; `S78_criteria_draft.md` and `s78_eval.py` (the stop-scale grid, `FlyerData`, the loaders are imported, not copied).
**Name.** The file is `DG_dev_criteria.md` because `DG_criteria.md` is the unrelated 2026-12-02 drag-uncertainty diagnosis (history, still
referenced by `env_run.m` / `wpn_simulate.m`). Everywhere else this stage is called DG.

**What DG is.** S7 is on hold until E2 itself (not E2 plugged into PX4: user, 2026-12-14) beats PX4 with drag fusion off at equal safety on dev. DG is
that go / no-go: one run of 10 flyers on 60 dev segments, one pre-written rule. **It is never a paper result.** On a FAIL: hypotheses only, stop, no
re-tuning on these segments, to the user. No threshold below changes after a number is seen.

## 1. Question and meaning of the outcomes

Q: at equal safety (each flyer's own stop-rule scale c chosen so that at most 5 % of flights are lost), does `e2cm2` fly a larger safe distance than
`e0p_def` (PX4 EKF2 port, drag fusion off, the shipped default) and than `e0p` (drag fusion on), at corridor W 20 (+-10 m)?

| outcome | meaning |
|---|---|
| PASS | E2 v2 clears both PX4 variants on dev under the pre-registered rule: development may go on to S7 preparation (the S7 freeze still needs the user). No claim. |
| FAIL | the rule failed with every mechanism check intact: E2 does not (yet) beat PX4 on dev. Hypotheses only; the user decides the direction (PLAN_v5 Section 8 rows). |
| VOID | a mechanism check failed: the flights do not measure what the gate asks; the gate says nothing, no ratio is read. Fix the defect (a bug, tested) and re-fly; this is not a re-tune. |
| INCOMPLETE | an input is missing (the truth-isolation tests are not confirmed green, or a required column is absent). Never PASS. |

## 2. Flyers and flights

10 flyers (names of `config/p3n_flyers.m`; the 8 v2 flyers are the base flyer plus `fc.vel = true`, GNSS velocity fused, commit f731da2):
`e2cm2` (ours), `e0cm2` (ours without the wind law applied), `iaer2`, `iaert2`, `iaer1002`, `iaert1002`, `vb2`, `vbt2` (the published competitors on the
same v2 base), `e0p` (PX4, drag on), `e0p_def` (PX4, drag off), the last two unchanged (L25: `EKF2_ABL_LIM` 0.8). 60 segments x 10 flyers = **600
flights**; tag `dg`; split `pair`. Wall time: 0.91 h per 1000 flights on 40 jobs (S6 re-run, `S6.md`), so 600 flights is about 0.55 h (GIẢ THUYẾT:
600 x 0.91 / 1000, the S6 mix of flyers). The request is written by the director only when the user names the run.

## 3. Segments, and what was already seen

The **same 60 segments as S6** (`experiments/p2/s6_seeds.m`, dev block 92xxx, calibration/dev days): 20 per wind class, 51 distinct measurement days
(asit 25, wfip2 24, motus 11 segments). Committed with the half assignment as `DG_dev_segments.csv` (columns seed, source, day, class, half).

**Stated openly:** (a) these segments were already flown in S6 by the old flyers and their numbers were read (`S6.md`); (b) the v2 base was motivated by
the PX4 diagnosis on the 120 dev logs of these very segments (`decisions.md` 2026-12-14: velocity error at the loss 0.57 vs 0.12 m/s, 59 of 60). So DG is
**not independent of development**: an optimistic bias is built in. A DG PASS says "worth going on", never "E2 beats PX4". Fresh data for any claim stay S7
(94001-94600, calibration of c) and S8 (93201-93800). No 93xxx or 94xxx seed is read here; the evaluator refuses any segment set that is not exactly
the 60 S6 seeds (guard on both blocks).

## 4. The half split (fixed now)

By measurement day, so no day sits in both halves. Day key = `<source>|<day>` (a calendar date at two different sites is two days). Half A if the
integer value of SHA-256 of the string `<source>|<day>|dg-half` is **even**, else half B (`dg_eval.in_half_a`). Result, from the committed file:

| | segments | days | light / moderate / strong | asit / motus / wfip2 |
|---|---|---|---|---|
| A | 30 | 26 | 10 / 10 / 10 | 15 / 4 / 11 |
| B | 30 | 25 | 10 / 10 / 10 | 10 / 7 / 13 |

Half A seeds: 92656 92659 92666 92668 92673 92676 92681 92683 92687 92693 92703 92705 92708 92710 92720 92728 92733 92736 92737 92742 92752 92755 92757 92762 92769 92771 92783 92784 92791 92794.
Half B seeds: 92652 92654 92661 92664 92671 92678 92685 92690 92695 92698 92712 92716 92718 92724 92726 92730 92743 92745 92748 92704 92760 92766 92767 92777 92781 92785 92790 92796 92798 92799.
(The file is the list; the test re-derives it from the rule.)
**Disclosure of the salt.** The plain key (no salt) gave 22 / 38 segments; I tried the salts `dg` (31 / 29, classes 6 / 12 / 11 against 14 / 8 / 9) and
`dg-half` and kept `dg-half` because it gives 30 / 30 and 10 / 10 / 10 per class. This used segment metadata only; no flight of any DG flyer exists.

## 5. Endpoint and rule (all at W 20, grid CF = 0.1:0.1:4, 40 scales, c = 1 found by value)

Safe distance of a flight at scale c: S(c) = ds20(c) x (1 - dg20(c)) from the export columns `ds20_k`, `dg20_k` (`p3n_export_eval.m`, `stoprule`); lost
(dg = 1) earns 0. A non-entry or an unreadable flight has no export row and is **lost at every c with S = 0**, for every flyer alike; it is never
dropped. `dg` must be non-increasing in c on every row (`MonotoneError` otherwise: VOID).

**Choice of c (per flyer, on the selection half).** Among the c whose lost count on the selection half is at most floor(0.05 n) (n = 30: 1 lost), take the
c with the **largest mean S**; equal means (within 1e-9 m): the smaller c. If no c reaches the target the flyer is flagged INFEASIBLE and takes the c with
the fewest lost (then the largest mean S). Each flyer has its own single c per selection half.

**Cross-fit.** c chosen on A is judged on B and c chosen on B is judged on A. Every segment is therefore judged once, on a c chosen without it. Pooled
over the 60 judged segments: R(f) = sum S(e2cm2) / sum S(f). (Ratio of the two sums of the paired per-segment safe distances. A per-segment ratio is
undefined when a lost flight has S = 0; the per-segment sign count and the leave-one-day-out range are logged beside it.)

**Interval.** Day-cluster bootstrap, 2000 replicates, seed 20261214 (`s78_eval.BOOT_SEED`), percentile interval. Each replicate resamples the days of
A and the days of B separately (with replacement, same number of days), **re-chooses every flyer's c on the resampled selection half**, judges it on the
other resampled half, and forms the pooled ratio. So the interval includes the variability of the choice of c, not only of the judged segments. The lower
bound used is the **5th percentile** (lower end of the two-sided 90 % interval = a one-sided 95 % bound: the stricter reading of "90 % lower bound").

## 6. The PASS rule (exactly)

PASS = all mechanism checks pass (Section 7) AND all three:
- **G1** R(e2cm2 / e0p_def) > 1.00 AND its bootstrap 5th percentile > 1.00;
- **G2** the lost count of `e2cm2` pooled over the 60 judged segments (half A judged with the c chosen on B, half B with the c chosen on A) is
  <= floor(0.05 x 60) = 3 (non-entries count as lost). Amended 2026-12-14 by the director BEFORE any DG flight (Q1 below; the per-half rule
  falsely fails a calibrated E2 23-69 % of the time, Section 9);
- **G3** R(e2cm2 / e0p) > 1.00 AND its 5th percentile > 1.00 (E2 is also not worse than PX4 with drag on).

Both G1 and G3 are required (intersection-union), so no multiplicity correction is applied. FAIL = a mechanism-clean run where any of G1-G3 fails; the
report names which. G2 is a floor on E2's own safety, not on the reference's: the reference's judged lost rates are printed and flagged "unequal safety"
when they differ from E2's by more than 2 points (logged, not a gate).

## 7. Mechanism checks (any FAIL: VOID, the ratios are not read)

M0 600 expected rows (60 seeds x 10 flyers, tag `dg`, no duplicate). M1 every flight has a readable file and a finite log (no crash); a non-entry has a
known class (a clean non-entry counts as lost). M2 an export row with all ds / dg columns of W 20 and W 50 finite exists for every entered flight and for
no other. **M3 the estimator never reads truth:** `--tests-green` (C4a / C4b green on the run commit) and on every flight `mode = flyer`, `cfg.sim` empty
(without `--tests-green`: INCOMPLETE). **M4a `e2cm2` law updated on every one of its ENTERED flights** (amended 2026-12-14 before any DG flight: the logger writes the law at the
entry only, `p3n_advance.m:104`, so a clean non-entry has no law fields; it is lost at every c already): law finite and positive, >= 1 update applied,
em equal to the law, moved from the build value (the S5 C3a thresholds). M4b `e0cm2` identifies the law and never applies it (on its entered flights, as M4a); no other flyer has a law
(so the ablation is real). M5 `vel_fused = 1` on all 8 v2 flyers, 0 on `e0p`, `e0p_def` (the v2 base did run; PX4 is the unchanged port). M6 sanity with
the S5 / S6 constants: event order `t_loss <= t_det < t_regain < t_f8 < t_runup < t_entry` and 4 loops on entered flights, median error at the first loss
<= 3 m, `alt_err` <= 12.5 m on every export row, wall <= 3600 s. A missing required column: INCOMPLETE.

## 8. Logged, never gates

Secondary comparisons R = mean S e2cm2 / mean S f (same cross-fit, 90 % interval, WIN / PAR / LOSE by that interval): `e0cm2` (what the wind law adds on
the new base), `iaer2`, `iaert2`, `iaer1002`, `iaert1002`, `vb2`, `vbt2`, and the two PX4 flyers. Also: chosen c per flyer and half; lost counts; ratios per
wind class; leave-one-day-out min and max of R at fixed c; segments where E2 flies farther; the in-sample single-c sensitivity (optimistic for every flyer
alike); the same cross-fit at W 50 (point ratios); per flyer: median true-error distance L20, own-bound (c = 1) lost rate at W 20 (non-entry = lost), median
NEES at 60 s (1 and 3 DoF), velocity error at the loss (median of the column `v_first`, `chưa có số` if the column is absent), per wind class.

## 9. Statistical power, honestly (GIẢ THUYẾT where marked)

- **Size.** 60 segments on 51 measurement days (43 days with one segment): about 1.2 segments per day, so the day clustering costs little, but the
  effective sample for choosing c is small: 30 segments in each half (26 and 25 days).
- **Spread of the gate's own ratio.** `experiments/ml/dg_power.py` applied to the S6 re-run tables of the OLD flyers (run 49227633116, commit 7e77d74, scratch
  fetch; the rule of this file, 2000 replicates): sd of log R over the replicates 0.095 (e2cm / e0p_def), 0.122 (e2cm / e0p), 0.070 (e2cm / e0cm). With
  a normal approximation the true R at which the 5th percentile clears 1 with probability 50 % / 80 % is 1.17 / 1.27 (vs e0p_def) and 1.22 / 1.35 (vs e0p).
  GIẢ THUYẾT that the new flyers have a similar spread (they fly the same segments with the same stop rule; a velocity-fusing filter may differ).
  Not simulated: the false-PASS rate at a true R = 1 (chưa kiểm; by construction near 5 % for G1 alone).
- **Where the old flyers stood (logged in S6, read already).** On the old base the same rule gives R(e2cm / e0p_def) = 0.722 (90 % interval 0.611-0.828),
  R(e2cm / e0p) = 1.097, R(e2cm / e0cm) = 1.197. So the v2 base must raise E2's equal-safety distance by about 1/0.722 = 1.39 only to reach parity with
  drag-off PX4 and by about 1.17 / 0.722 = 1.6 for an even chance to PASS (GIẢ THUYẾT: a ratio of the old R and the table's 50 % point, assuming the
  competitor does not move). A PASS is not a likely outcome; the gate exists so that this is known before S7.
- **The lost-rate gate G2 is strict, and it is noisy.** With n = 30 per half, at most 1 lost is allowed. If the lost probability of E2's chosen c is p,
  P(2 or more lost in one judged half) = 0.12 / 0.26 / 0.45 and P(either half fails) = 0.23 / 0.45 / 0.69 for p = 2 / 3.3 / 5 % (binomial, independent segments:
  `scipy.stats.binom`, no clustering, so optimistic). So even a correctly calibrated E2 fails G2 about one run in four to two. The pooled alternative
  (at most 3 of 60 judged lost) would fail 3 % / 14 % / 35 % at the same p. I kept the per-half rule as asked and do not change it; Q1 below.
- **One non-entry.** A segment lost at every c (a non-entry) inside a selection half of 30 allows no second one: in a bootstrap replicate that draws it
  twice no c reaches the target and the flyer takes the fewest-lost c. Non-entries of `e2cm2` therefore widen its interval (logged by the lost counts).

## 10. Work requested before the run (not done here)

- **Kỹ thuật:** extend `checks/s5_check.m` with tag `dg` (seeds `s6_seeds()`, the 10 flyers above) writing `dg_flights.csv` / `dg_features.csv`
  (`p3n_export`, dref `entry`, CF 0.1:0.1:4) with two new flights-table columns: `vel_fused` (the built `fc.vel`, 1 / 0, for every readable flight) and
  `v_first` (norm of the velocity error `env.ev(3:4, 1)` at the first logged sample, the loss; optional for the verdict) and the law fields
  (`law_present`, `law_sig`, `law_T`, `law_q`, `n_law_app`, `c3a_err`, `c3_move`) for EVERY readable flight, not only entered ones (M4a). A unit test
  for the new columns. Commit the tests green (`--tests-green` needs the workflow `tests` run id on the run commit).
- **Vận hành:** `ci/sim_request.json` for tag `dg` (post `s5_check('dg')`), only when the user names the run; evaluation:
  `python3 -I experiments/ml/dg_eval.py --flights dg_flights.csv --features dg_features.csv --segments analysis/staged/env/DG_dev_segments.csv --tests-green --out DG.txt`.
- The workflow `tests` now also runs `test_dg_eval.py` (pandas, numpy, scipy).

## 11. Deviations from the brief and open points (for the director)

1. File name `DG_dev_criteria.md` (name clash, above).
2. R is the ratio of sums (the brief says "paired ratio of safe distance (per segment) mean"): a per-segment ratio is undefined for a lost flight.
3. The bootstrap re-chooses c in every replicate and the lower bound is the 5th percentile: both are stricter than a conditional bootstrap / a 10th
   percentile. A hostile reviewer would ask for exactly this; it lowers the chance of a PASS.
4. Added mechanism checks beyond the brief: M2 (export complete), M4b (the ablation is inert), M5 (the v2 base ran), M6 (S5 / S6 sanity constants).
5. INFEASIBLE convention (fewest lost) and the salt `dg-half` (Section 4) are my choices, written here before any flight.
6. **Q1 (user, via the director):** keep G2 per half (chance of a false FAIL for a calibrated E2 about 23-69 %, Section 9) or judge the lost rate pooled over
   the 60 judged segments (<= 3 lost)? Recommendation: pooled, because the gate then answers the question about E2's safety with less noise.
   **Decided 2026-12-14 by the director, before any DG flight: pooled** (a design detail under rk-gates; evaluator and tests changed in the same commit).
7. **Q2:** a PASS is unlikely on the old numbers (Section 9). Whether a gate that probably FAILS is worth 0.55 h is the user's call; it costs little and
   it settles the question before S7.

## 12. Debate, hostile reviewer (2026-12-14, short)

Innovator: the cross-fit with a re-chosen c is the first gate in this project whose interval counts the choice of c. Pragmatist: 0.55 h, evaluator in
seconds, nothing new to fly beyond the 8 v2 flyers. Contrarian: the segments are not fresh (Section 3), 30-segment halves make c noisy and G2 noisy
(Section 9), the competitors received the velocity sensor (user's own rule: not their algorithms), and a PASS here can still vanish on S7; none of these is
fixable without new data, so each is stated, not hidden. Not supported yet: any distance claim; the false-PASS rate; the spread of the new flyers.
