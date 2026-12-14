> **User decisions 2026-12-14** (`analysis/decisions.md`): main claim = equal-safety distance with c calibrated on S7
> (Q6 yes); delta 0.10, S7 lost <= 20/600 (Q1); safety map per flight = pre-registered secondary (design still to be
> written here); no drag-calibrated IAE / VB variants; PX4 EKF2_ABL_LIM 0.8. Q2-Q5, Q8-Q10 as recommended below.
> Still a draft until the map section, `s78_eval.py` and its planted tests exist.

# S7 / S8 main comparison at EQUAL SAFETY: pre-registration (DRAFT 2026-12-14)

DRAFT by Research, before any S7 or S8 flight. Not committed, not approved. It becomes binding only when the director commits it
together with the evaluator (`experiments/ml/s78_eval.py`, planted tests) after the user answers Q1-Q10 (Section 10).
Nothing was run on the project. One arithmetic check outside the project (scipy beta-binomial, scratchpad, 2026-12-14) produced
the margin table of Section 3.4; it is reproducible from the formula given there.

Governing: `CLAUDE.md`; `PLAN_v5.md` (C1, revision 2026-12-13, Section 8); `RN_criteria.md` revision 12 (the equal-danger
scheme this draft replaces by a finite-sample one); `S6_criteria.md` (flyer list, "stronger" rule); `S7_data_criteria.md`
(segments, blinding, release guard); `C0_criteria.md`; `decisions.md` 2026-12-13 / 2026-12-14. User decision 2026-12-14:
"too cautious is not acceptable: go far AND be careful enough".

## 1. Claim and what changes

**Claim to test (C1, main):** at EQUAL SAFETY (each flyer stops on its own 95 % bound, scaled by one frozen factor c
chosen so that its lost rate is at most 5 % with stated probability), E2 (`e2cm`) flies farther than each published competitor
(each at its stronger published setting), at W 20 (+-10 m), on 600 unseen test segments.

**Changes against standing text (needs a `decisions.md` entry by the director, and a line in PLAN_v5 C1):**
- `decisions.md` 2026-12-13 made the own bound (c = 1) the S8 primary and the equal-danger comparison a secondary. This draft
  swaps them (user 2026-12-14). Own bound stays as a secondary, same table.
- `S6_criteria.md` Section 1 scores the "stronger" version by the own-bound safe distance (c = 1). Replaced here by the safe
  distance at the calibrated c (Section 4). S6 itself is unaffected (logging only); the change is made before S7.
- RN revision 12's equal-danger scheme (half-split, c with danger <= 5 % on the training half) has no finite-sample margin; the
  conformal rule below replaces it for S7 / S8. RN's own gates stay as written.

**Definitions (SOURCE: `experiments/p3d/p3n_export_eval.m`, `stoprule`, lines 75-110; `experiments/ml/rn12_eval.py` `own`).**
- Grid CF = 0.5:0.1:4 (`ap_export.m:47`, `lh_eval.CF`); columns `ds20_i`, `dg20_i` (and `ds50_i`, `dg50_i`) for i = 1..36.
- Stop at the first sample with sqrt(chi2_95 c^2 lambda_max(P)) >= W/2. `ds` = distance flown at the stop; `dg` = 1 (LOST) if the true
  horizontal error exceeded W/2 at or before the stop, or the log ended first; else 0.
- **Safe distance** S(c) = ds * (1 - dg): a lost flight earns 0.
- **Required scale of a segment** c*_i = the smallest grid c with dg = 0. By construction a larger c stops no later, so `dg` is
  non-increasing in c and "lost at c" is exactly "c*_i > c". (To be verified on the S6 dev export by nv-thong-ke before S7: monotone in
  all rows; if a row violates it, STOP.) c*_i = +inf if lost at every c <= 4.
- **Non-entry or failed flight** (no export row): counted as LOST at every c with S = 0, for every flyer alike (c*_i = +inf). Rows are
  never dropped silently; a segment missing for any flyer is not removed for the others (paired set = all 600).
  Harness crashes (job died, as S6 C1a) are re-run, not counted. This is why S6 C1a / C1c must PASS before S7.

## 2. Flyers, families, seeds (fixed now)

| role | flyers (config names of `p3n_flyers.m`) |
|---|---|
| ours | `e2cm` |
| ablation | `e0cm` (same mission, calibration, claim form; E2's law not applied) |
| competitor families (5) | IAE-R {iaer, iaer100}; IAE-R(s) {iaert, iaert100}; VB {vb}; VB(s) {vbt}; PX4 {e0p, e0p_def} |

10 real flyers, as `S6_criteria.md` Section 1 (so 10 x 600 = 6000 flights at S7; 10 x 600 = 6000 plus the 1200 oracle flights at S8).
A family with two versions flies both at S7; one version per family goes to S8 judgement (Section 4). Whether the competitors fly
the same mission geometry as e2cm in 3D is **chưa kiểm** (`p3n_flyers.m` to be read by Vận hành); the comparison is "flyer as
configured", and `e0cm` isolates the law.

| use | seeds | days |
|---|---|---|
| dev (evaluator code, planted tests, dev-only numbers) | S6's 60 (92652..92799, `S6_criteria.md` Section 2) | calibration/dev |
| **S7 calibration of c and version choice** | 94001-94600 (`data/s7`) | calibration/dev days, cap 8 per source-day |
| **S8 test, once** | 93201-93800 | test days only |

Test-day wind is not read by this draft; nothing here depends on it. S7 and S8 have the same cell table (`S7_data_criteria.md`
Section 3.2): 200 light / 200 moderate / 200 strong, equal source shares inside a class where supply allows.

## 3. S7: one scale c per flyer-version, with a finite-sample margin

### 3.1 Decision: ONE GLOBAL c per flyer-version (per W)

Justification (and the alternative kept as a secondary, Section 7.4):
1. A per-class c needs the class at the loss, from flyer-side features only. No 3D wind-class map exists yet (PLAN_v5 S4 is 2D);
   the export has no own-wind-speed column common to all 10 flyers (`e0p_def` has no calibration, so no `cal_wal`; `law_*` exists only
   for E2): **chưa kiểm** which columns could define a common flyer-side class. Building and validating that map in 3D is a new stage.
2. A class-wise guarantee (Mondrian conformal) uses n = 200 per class, so its margin is larger (Section 3.4: n = 200 gives a lost
   target of 2.0 % under the same rule), which would cost distance in every class.
3. The claim is about honest uncertainty: a flyer whose bound is honest needs one c near 1 in every class. A competitor whose covariance is
   about 60 m at 60 s whatever the wind (`PLAN_v5.md` Section 2, OC) needs one large c, and that is the effect under test.
4. To make sure this is not a straw man for the competitors, the secondary of Section 7.4 gives EVERY flyer (E2 too) a c per TRUE class
   (analysis-side upper bound for the competitors, not deployable). If E2 with one global c still beats competitors with the true class
   known, the claim is much stronger; if not, it is reported.

### 3.2 Rule (fixed now)

For each flyer-version v and each W in {20, 50} separately (W 20 judged, W 50 logged, each with its own frozen c):
1. Compute c*_i(v) for the 600 S7 segments (non-entries = +inf).
2. n_eff, k_eff and the lost target f(v) from Section 3.4 (same for all flyer-versions).
3. **c(v) = the smallest grid value with S7 lost rate <= f**, i.e. the smallest grid c with #{i : c*_i > c} <= n - k (DEFF = 1: 20 of 600).
4. Floor and ceiling: if even c = 0.5 meets f, c = 0.5 and "floor" is logged (extending the grid below 0.5 is allowed only before
   S7, and only if the S6 dev export shows e2cm at the floor; dev shows c about 0.8, so not expected). If no c <= 4 meets f, the flyer
   flies c = 4, labelled INFEASIBLE, and its row is not "equal safety" (reported, never dropped).
5. **Tie rule.** The grid is discrete, so equal lost counts at neighbouring c are not ties: the smallest c is taken. Ties between two
   VERSIONS of a family in the Section 4 score (equal to 0.1 m) go to the shorter window, and to `e0p` over `e0p_def`.
6. Everything is computed from the S7 export only (`ds`, `dg` columns); c(v) is a scalar on the stop rule, not a change of the estimator.

c may shrink (c < 1) as well as inflate (c > 1); the same rule applies to E2 and to the competitors. E2's c is estimated, never set (lesson
2026-12-02: "a fixed level chosen so ours wins is not convincing").

### 3.3 Why this rule, and what it guarantees

Split-conformal: choosing c as the k-th smallest of n values c*_i gives, for a new exchangeable segment, P(c*_new <= c) >= k/(n+1).
The unconditional lost probability p of the frozen flyer is then Beta-distributed, p ~ Beta(n - k + 1, k) when c*_i has no ties (ties only
make p smaller). The S8 lost count X over m segments is Beta-Binomial(m; n - k + 1, k). Choosing k at the 95 % rank (k = 571 of 600) gives
E[p] about 5 % but P(X <= 30) only 55 % (computed): half the time S8 would show more than 5 % lost. Hence a margin: **k is the smallest
rank with P(X <= floor(0.05 m)) >= 1 - delta**.

### 3.4 Margin table (n = m = 600, alpha = 0.05; computation: scipy `betabinom.cdf`, scratchpad, 2026-12-14)

| delta (probability that S8 shows more than 5 % lost) | k of 600 | S7 lost target f | note |
|---|---|---|---|
| 0.50 (plain conformal, no margin) | 571 | 4.83 % | P(X <= 30) = 55 % |
| 0.20 | 577 | 3.83 % | P = 83.5 % |
| **0.10 (recommended)** | **580** | **3.33 % (20 of 600)** | P(X <= 30) = 92.4 % |
| 0.05 | 582 | 3.00 % | P = 96.0 % |

**Day clustering (GIẢ THUYẾT, and the reason for the DEFF step).** The guarantee needs exchangeable segments; segments of one wind day
share weather (RN revision 6), and cap 8 per source-day allows up to 8 per day. Design effect DEFF = 1 + (m_bar - 1) rho (m_bar =
sum m_j^2 / sum m_j over days, rho = intraclass correlation of the lost indicator). Treat n_eff = 600 / DEFF and m_eff = 600 / DEFF:

| DEFF | n_eff | k_eff | lost target f (delta 0.10) |
|---|---|---|---|
| 1 | 600 | 580 | 3.33 % |
| 1.5 | 400 | 388 | 3.00 % |
| 2 | 300 | 292 | 2.67 % |
| 3 | 200 | 196 | 2.00 % |
| 4 | 150 | 148 | 1.33 % |

DEFF is estimated once, on S7, before S8: for every flyer-version, at c_ref = the smallest grid c with S7 lost <= 5 %, the one-way ANOVA
(Smith) estimate of rho over (source, day) groups, floored at 0; **one common DEFF = max over the 10 flyer-versions, clipped to [1, 4]**
(same margin for E2 and the competitors, so the rule cannot favour a flyer with few lost events; the cap is a CHECK). The 4 is a
GIẢ THUYẾT; rho is an estimate from rare events and noisy. Written into the S7 freeze note with its inputs.

**Limit stated:** S7 (calibration/dev days) and S8 (test days) are different days. The guarantee assumes the S8 days are exchangeable with
the S7 days; both are drawn by the same cell table, but R4's split is by day, not randomised. No test wind feature may be compared
before S8; a shift diagnostic (source / class composition, `u_mean_20m`, `sigma_u`, S8 only after the run) is reported after S8 and
explains, never changes, a result. S7-internal check (descriptive): apply the rule on a random half of the S7 days, read the lost rate
on the other half, 200 repeats, per flyer-version.

## 4. Stronger version per family (chosen on S7, frozen at the S7 freeze)

- Score: mean S(c(v)) over the 600 S7 segments at W 20 (Section 1 definition), per version, at its own calibrated c(v).
  This replaces `S6_criteria.md` Section 1's own-bound score; the second score there (median `L20`, for C3 / C0) is unchanged.
- Winner per family: IAE-R: iaer vs iaer100; IAE-R(s): iaert vs iaert100; PX4: e0p vs e0p_def; VB and VB(s) have one version.
  Ties: Section 3.2 item 5. An INFEASIBLE version loses to a feasible one; if both are INFEASIBLE, the larger score wins and the family is
  labelled INFEASIBLE.
- Not weakened by a broken setting: a version with non-entries is not excluded (they count as lost, Section 1); if a version fails only
  by a port bug found later, the fix is made, tested and frozen before S7 (Section 5), never after.
- "Best competitor" for the headline = the family with the largest S7 score; the 5 families are all judged (Section 6).
- Freeze: `analysis/staged/env/S7_freeze.md` lists, per flyer-version, c20, c50, f, DEFF, k, S7 lost, S7 mean S, and the 5 chosen
  versions; tag `s7-freeze`; the `ci/s8_release.json` guard (`S7_data_criteria.md` Section 6) points at it.

## 5. Rule for any change to E2 (and any flyer) before S7

- Allowed reason: a DEFECT (bug, port error, logging fault, failed mechanics check), decided on dev data only (S6 re-run, RN dev,
  the 150 dev segments), with a unit test that fails before and passes after.
- Not an allowed reason: "E2's bound is too large" or "E2 would fly farther". The pre-registered remedy for a too-large bound is the
  calibration itself (c < 1). A code change that only rescales the bound would duplicate c, change nothing in the claim, and add a
  tuned-on-dev element only on our side (RN revision 4 "tuning effort unequal").
- Procedure: change + tests + dev numbers in `decisions.md` -> commit -> tag `e2-freeze-pre-s7` BEFORE the first S7 flight; the S7 request
  records that commit. A change to E2 or to any competitor after an S7 flight has started voids every S7 flight of the changed flyer
  (re-fly 600, recalibrate); a change after the S7 freeze voids S7 for that flyer and needs the user (PLAN_v5 Section 10). After S8
  starts: no change of any kind. Competitors get the same rule (a competitor defect fixed before S7 is a fix, not a tuning).
- S6 must PASS (re-run, `S6.md` hypotheses H1-H3 decided by the user) and the PX4 port diagnosis (L25) must be closed before S7.

## 6. S8: the one test (primary endpoint, success rule)

**Data.** 600 test segments, seeds 93201-93800; flyers: e2cm, e0cm, the 5 chosen competitor versions (plus the unchosen versions only if
the user wants them logged: not recommended, +1200 flights); c20, c50 and the versions exactly as frozen. Oracles of C0 are separate
(`C0_criteria.md`). The evaluator runs only after the S8 criteria commit and the release file (`S7_data_criteria.md` Section 6).

**Primary endpoint (W 20).** For each competitor family f: R_f = mean_i S_i(e2cm at c20) / mean_i S_i(f at its c20),
paired over the same 600 segments; S as in Section 1 (lost, non-entry, failed = 0). 95 % CI by a **day-block bootstrap** (resample
(source, day) groups, 2000 reps; `ap_predict.boot_ratio` / `rn12_eval` convention, percentile interval). The ratio of means is used
rather than the mean of per-segment log ratios, because S = 0 for lost flights makes the log undefined; the CI is read on log R_f.

**Success rule (fixed now; two parts, both required).**
- **P1 (farther):** for ALL five families, CI lower bound of R_f > 1. (An intersection-union rule: the claim is about the published
  competitors, plural, so no multiplicity correction is needed and none is applied. The headline number is R against the best competitor of the
  S7 freeze; a post-hoc best competitor on S8 is also printed and is the conservative one.) Labels per family: WIN (lower > 1), PAR (CI holds 1),
  LOSE (upper < 1). "Meaningful" (reported label, not a gate): lower >= 1.10 (Q4).
- **P2 (careful enough):** e2cm's S8 lost rate <= x_max / m, where x_max = the 95th percentile of Beta-Binomial(m_eff; n_eff - k_eff + 1, k_eff)
  at the frozen k (DEFF = 1: x_max = 32 of 600 = 5.33 %, computed; for other DEFF recomputed from the table in Section 3.4 and written into the freeze
  note). This is "5 % plus the margin": a correctly calibrated flyer fails P2 with probability about 5 %. Also printed: the observed lost
  rate with a Clopper-Pearson 95 % interval and the day-bootstrap interval; the exact count; the lost rate per true class and per source.

**Validity rows (reported with every R_f).** S8 lost rate of f and of e2cm; a row is flagged "unequal safety" if the two lost rates differ by
more than 2 percentage points or f is INFEASIBLE. A competitor that exceeds x_max is not excluded: its zeros already cost it.

**Verdict.**
| result | label | the paper claims |
|---|---|---|
| P1 and P2 | C1-EQ WIN | "at equal safety (lost <= 5 % with stated probability), E2 flies R (CI) times farther than each published competitor at +-10 m, 600 measured wind segments" |
| P2 and P1 only for some families | C1-EQ PARTIAL | the win only against the families with WIN; parity words for PAR; LOSE named |
| P2 and no WIN, none LOSE | C1-EQ PAR | no "farther" claim; C2 (honesty, NEES) and C4 carry the paper (PLAN_v5 Section 8: "C1 at parity or worse, C2 holds") |
| any family LOSE | C1-EQ LOSE | that family flies farther at equal safety; reported by name; paper = honest-uncertainty filter + measurement study |
| P2 fails | CAL-FAIL | E2's frozen c did not transfer: reported with the S8 numbers; NO re-calibration on S8; the distance ratios are shown but the "equal safety" claim is not made; hypotheses only (class / day shift, clustering), STOP, to the user |
| nothing holds except C4 | measurement paper | as PLAN_v5 Section 8, last row |

If E2 does not win, the paper concludes exactly the matching row of PLAN_v5 Section 8: C1 at parity or worse with C2 holding gives "an
honest-uncertainty filter and a measurement study (C2 + C4) on many real winds, no 'better' claim"; nothing but C4 gives "a measurement paper".
C0 (oracle-based bound) and C4 (one-step adaptive filters over-confident, NEES per horizon, per class and source) are reported whatever
the primary gives. No metric, threshold or stratum changes after a result.

## 7. Secondary, ablation, logged (non-confirmatory; no multiplicity claim)

1. **Own bound (c = 1) as published:** safe distance and lost rate per flyer at W 20 and W 50, the same table as `decisions.md` 2026-12-13 /
   RN own-bound; for ALL versions (both windows) so the "stronger" choice can be audited.
2. **W 50** with its own frozen c50, same R_f and CI, never a claim of its own. Version choice stays the W 20 one.
3. **NEES per horizon** (60 s, `nees60`; per horizon where exported), per class and source; **L\*_20 / L\*_50** (true distance from the entry until
   the error exceeds W/2, columns `L20`, `L50`): paired HL ratio with day-bootstrap CI, per class and overall (C3, parity expected).
4. **Class-wise c (oracle class):** every flyer, E2 included, gets one c per TRUE class (light / moderate / strong; 200 S7 segments per class,
   same conformal rule with n = 200, delta 0.10, f = 2.0 % at DEFF 1). Truth label used only to calibrate the analysis, so it is an
   upper bound for the competitors and NOT deployable; R_f is recomputed with e2cm global against competitor class-wise, and with both class-wise.
   Frozen at the S7 freeze together with the global c (no new flights).
5. **Ablation e2cm vs e0cm (the law, at equal safety):** R_law = mean S(e2cm, c) / mean S(e0cm, own c), day-bootstrap CI, W 20, and at the own
   bound; **LAW-EQ** = CI lower > 1. If LAW-EQ fails, the gain over competitors is not attributed to E2's law (mission, calibration and claim
   form carry it) and the paper says so. Also logged: e0cm's c against e2cm's c (how much inflation the law removes).
6. **Per class and per source** (light / moderate / strong; WFIP2 / ASIT / MoTUS): R_f and lost rates, descriptive; strata of 76-100 segments
   are not powered for claims.
7. **Dev-to-test shrinkage:** S7-calibrated R_f (in-sample, descriptive) next to S8's R_f.

## 8. Sample size and power (dev numbers used only to size; GIẢ THUYẾT unless stated)

Dev numbers (S6, 60 dev segments, own bound c = 1 and smallest c with <= 5 % lost; **descriptive, NOT pre-registered, selected on the same
60 segments**): E2 44.5 m lost 0 % at c = 1, c 0.8 -> 55.7 m (lost 1.7 %); e0cm c 0.9 -> 45.4 m; IAE / VB 43-47 m at c 1.0-1.1; L20 medians E2
117 m, others 81-91 m. They suggest R about 55.7 / 47 = 1.19 at best, but (a) c was chosen on the same 60 segments, so it is optimistic; (b) 1 lost
of 60 is 1.7 %, so a 5 % target from 60 segments is 3 events: very noisy; (c) the S6 dev run did not pass its checks (`S6.md` FAIL: PX4 port
faults), so the PX4 rows are not usable.

**Power of P1 (nv-thong-ke style; arithmetic, not a measurement).** SE of the mean paired difference of S per segment =
sd_diff * sqrt(DEFF / 600). Assumptions (none measured; the S7 flights will measure sd_diff and rho before S8):
- sd of a flyer's S about 20 m, correlation between flyers on the same segment 0.7 -> sd_diff = sqrt(2 * 20^2 * 0.3) = 15.5 m; rho 0.3, m_bar 8 ->
  DEFF 3.1: SE 1.1 m; MDE at 80 % power (one-sided 95 %: 1.645 + 0.84 = 2.49 SE) 2.8 m, about 6 % of 46 m.
- pessimistic: sd_diff 30 m, rho 0.5 -> DEFF 4.5: SE 2.6 m, MDE 6.5 m, about 14 % of 46 m.
- Dev effect about 9 m (1.19x): power about 100 % in the first case and about 97 % in the second; if the true effect is 1.10 x (4.6 m): about 99 % vs
  about 55 % (pessimistic). (power = Phi(effect / SE - 1.645).) So 600 segments (>= 75 days) are enough for a 1.2x win, marginal for 1.1x under strong clustering; the lost-rate side
  adds the noise of c itself (sd of p about 0.9 pp at n = 600, Section 3.3).
- Size is therefore kept at PLAN_v5's 600 / 600; it is not reduced. Before S8 the director recomputes MDE80 from S7's measured sd_diff and rho
  (S7 flights at the calibrated c, no S8 data); if MDE80 is above 10 %, the user is told before S8 (options: accept; more days, limited by
  strong-class supply 252 / 173, `S7_data_criteria.md` Section 3.2). The S8 size is not changed after S7 numbers on E2's win are seen.
- S7 size: 600 gives lost-rate resolution of 1 / 600 = 0.17 pp per event; the 3.33 % target is 20 events. S7 smaller than 400 would move the target
  to about 3 % at DEFF 1.5 (table in 3.4), so a cut of S7 (S6 Section 4 option b) costs distance for every flyer.

## 9. Order of work (all before S8; each step is a ticket, none started)

1. S6 PASS on the re-run; PX4 port closed (L25); decisions on H1-H3 by the user.
2. nv-lap-trinh: `s78_eval.py` = (a) c* and the margin rule, (b) DEFF estimate, (c) version choice, (d) S8 verdict and bootstrap, (e) secondary
   tables; **planted tests**: an over-confident competitor needing c = 2 and honest E2 -> c(E2) near 1 and WIN; equal flyers -> PAR; a lost-clustered
   fixture -> DEFF > 1 and smaller f; S7 -> S8 transfer on a synthetic exchangeable sample reproduces P(X <= 30) within Monte Carlo error; a non-entry
   counts lost; non-monotone `dg` row -> STOP; tied versions -> shorter window.
3. nv-thong-ke: monotonicity of `dg` in c on the S6 dev export (no new flight), then the power recomputation of Section 8 on S7.
4. Commit this file (final) + evaluator + tests, then tag `e2-freeze-pre-s7`; then S7 (T3 loader first, `S7_data.md`: S7 cannot fly until built).
5. S7 flights (6000) -> `s78_eval.py calibrate` -> `S7_freeze.md`, tag `s7-freeze`.
6. User go-ahead; `ci/s8_release.json`; S8 build blind (counts only); S8 flights; `s78_eval.py judge`; report by `gh-sim-report`.

## 10. Questions that are the user's call (recommendation first)

- **Q1 alpha and delta.** alpha = 5 % lost (the user's words). delta = probability that S8 shows more than 5 %: **recommend 0.10** (S7 target 3.33 %,
  P2 band 5.33 %); alternatives 0.05 (3.0 %, safer, shorter) or 0.5 (no margin, 4.83 %, a coin flip on 5 %). Trade-off: each pp of lost target costs distance.
- **Q2 per-class c.** **Recommend one global c** as primary, class-wise (true class) as the Section 7.4 secondary; per-class deployment needs a 3D
  wind-class map from flyer-side features, a new stage, and the user decides before S7 whether it should exist.
- **Q3 day-clustering margin (DEFF).** **Recommend yes** (Section 3.4); without it the guarantee is for exchangeable segments only. Cost: target 2-3 % instead of 3.33 %.
- **Q4 success rule.** **Recommend P1 = all five families WIN (lower > 1)**, headline vs the S7-best; minimum margin 1.00 as gate, 1.10 as reported label. Alternative: only vs the S7-best (weaker claim, one test).
- **Q5 P2 band.** **Recommend 95th percentile (32 of 600)**; the strict "<= 30" fails about 8 % of the time for a correctly calibrated flyer (delta 0.10).
- **Q6 supersede the 2026-12-13 decision** (own bound primary) and revise PLAN_v5 C1 text: needs the user's explicit yes (a plan change, `rk-gates`).
- **Q7 E2 changes.** **Recommend none**; the calibration handles a too-large bound (Section 5).
- **Q8 non-entry = lost for every flyer.** **Recommend yes.** Alternative (drop) is generous to a flyer that fails to re-enter.
- **Q9 grid floor 0.5 / ceiling 4.** Recommend keep; extend only before S7 if the S6 dev export shows e2cm at the floor.
- **Q10 five families judged separately** (IAE-R and IAE-R(s) kept apart, as "both readings") vs IAE collapsed to one best: **recommend five**
  (the harder test); the user may collapse to three.

## 11. Debate (short, `rk-debate`, hypothesis form)

- **Innovator:** the strongest form of the claim is "E2 needs c close to 1 in every class, competitors need c from 1.5 to 3 in strong wind", and the
  class-wise secondary can show exactly where competitors lose.
- **Pragmatist:** no new flights are needed beyond S7 / S8: every c is an index into columns already exported; cost is one evaluator and its tests.
- **Contrarian:** (1) the guarantee is for exchangeable segments and the days differ between S7 and S8; (2) E2 was developed on dev segments of the
  same wind source, competitors at their sources' settings (RN revision 4's "tuning effort unequal"); (3) a scalar c can hide a worse SHAPE of the
  bound: equal lost rate at a longer stop for E2 is the claim, but the two distributions of c* may differ in the tail (a competitor honest in light
  wind and badly over-confident in strong wind needs one big c, and that is a property of the competitor but also of the class mix we chose);
  (4) the MoTUS light cell is 48 of 600 and has no moderate or strong test days, so class and source are partly confounded.
Decision input: Proceed, after Q1-Q6. Main risks: day shift between S7 and S8; strong-class supply; PX4 port faults leaking into the competitor rows.
