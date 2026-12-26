> **SUPERSEDED 2026-12-20 by `S78_criteria.md` (final, pre-registered).** Kept as history; where they differ, the final file wins.

> **User decisions 2026-12-14** (`analysis/decisions.md`): main claim = equal-safety distance with c calibrated on S7
> (Q6 yes); delta 0.10, S7 lost <= 20/600 (Q1); safety map per flight = pre-registered secondary (design still to be
> written here); no drag-calibrated IAE / VB variants; PX4 EKF2_ABL_LIM 0.8. Q2-Q5, Q8-Q10 as recommended below.
> The map design is Section 12 (written 2026-12-14). Still a draft until `s78_eval.py` and its planted tests exist.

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
- Grid CF = 0.5:0.1:4 today (`config/p3n_export_params.m:5`, `ap_export.m:47`, `lh_eval.CF`); columns `ds20_i`, `dg20_i` (and `ds50_i`,
  `dg50_i`) for i = 1..36. **Section 12.5 proposes CF = 0.1:0.1:4 (40 columns) BEFORE S7; where this draft says 0.5 / 36 / index 6 read the new grid.**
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
- **Q9 grid floor 0.5 / ceiling 4.** SUPERSEDED by Section 12.5 / Q11: extend the floor to 0.1 before S7 (the map, not the global c, needs it).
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

## 12. SECONDARY result: per-flight safety map (pre-registered, non-confirmatory; user 2026-12-14, `decisions.md`)

Reads: PLAN_v5 ("bản đồ loại gió -> bản đồ an toàn -> điểm dừng"; this is the flyer-side, per-flight version: no class label at flight time);
AP.md / LH.md (2D safe-distance predictor: +9 % / +12 % for E2 v2 at best, "no feature known at the loss carries the tail", H2); `RN_criteria.md` revision 12.
Nothing run; no test-day data read.

### 12.1 Why a map, and what dev says (descriptive, S6 run 49204927524, 60 dev segments, from the director's brief; not re-read here)
One global c per flyer gives E2 about 25 % over its own bound (c 0.8: 55.7 m) while the median L20 is 117 m: the per-segment required scale c*_i varies about 2x
(p5 / p50 / p95 of c*: 0.08 / 0.37 / 0.75); the tail is segments that exceed 10 m early (7-11 s) with high gust sigma. A map is worth testing only if flyer-side
features at the entry predict c*_i. **Prior from AP (GIẢ THUYẾT, not a result):** in 2D the same kind of features bought at most +12 % on L*; a first-passage
quantity is harder than the median, so a modest gain (< 1.15) is the expected case and "no gain" a live outcome. Note: c* values 0.08 / 0.37 are below
today's grid floor 0.5, so the 36-column export cannot produce them; **how they were computed is chưa kiểm** (director to confirm; if from a finer re-stop,
that code is the template for 12.5).

### 12.2 Definition (fixed now). One procedure, every flyer-version, W 20 only (W 50 logged with the same code)
Label: c*_i of Section 1 (smallest grid c with `dg` = 0; +inf if lost at all c; non-entry = +inf). Lost at c = {c*_i > c}, exactly as the global rule.
Map: **c(x) = q * g(x)**, with g a 1-2 feature log-linear shape fitted on S7 part A, and ONE level q calibrated on S7 part B by the Section 3.2 conformal rule
(normalised split conformal: score s_i = c*_i / g(x_i), q = the k-th smallest of the n_B scores, k from the Beta-Binomial rule of 3.3-3.4 with n = n_B,
m = 600). Then P(lost) has the same distribution as in 3.3 with n_B instead of n, whatever g is (g is fixed before B is seen).
1. **Split (frozen before S7 flights):** S7 days (source, day) are sorted by SHA-256 of "<source>|<day>|s7map"; the first half of the days = A, the rest = B
   (about 300 segments each; the segment count of A and B is logged). Same split for every flyer.
2. **Feature pool.** `MAP-COMMON` (primary): export columns from this list that are non-constant and non-NaN on A for EVERY one of the 10 flyer-versions:
   `r95_0, kd1, kd2, dn1, dn2, ram1, ram2, gq, gtau` (the flyer-side columns of `p3n_export.m:38-40`, all estimates the flyer holds at the final entry).
   Which of them exist for all 10 is **chưa kiểm** (`e0p_def` has no calibration; `cal_*`, `akf_*`, `law_*` are excluded from COMMON for that reason); the
   evaluator prints the surviving list at the S7 freeze. `MAP-OWN` (secondary): every flyer's own non-constant flyer-side columns, E2 including `law_sig,
   law_T, law_q, law_sn` and `cal_*`; competitors get all they have (so the test is not rigged against them). Never inputs: `cls`, `vib`, `L*`, `cen*`,
   `ds*`, `dg*`, `nees*`, `alt_err`, `frac_*`, `dref`, any truth-side or post-flight column, and the wind class (check in the evaluator: a column
   whitelist, not a blacklist; a new column is refused).
3. **Shape g (A only).** Features are rank-normalised (normal scores of A's empirical ranks, clipped to [-2.5, 2.5]; frozen constants). log c*_i (c* = +inf set to the
   ceiling 4; c* at the grid floor kept as is, left-censored: logged) is regressed on at most TWO features by ridge least squares (lambda = 1, a CHECK).
   Subset choice: forward selection, day-grouped 5-fold CV on A, accepting a feature only if it raises CV R^2 of log c* by >= 0.05 (CHECK; between 1 and 2 features,
   or 0). With 0 features g = 1 and the map IS the global rule on part B ("map = null"), reported as such. Parameters: at most 3 (intercept absorbed in q).
4. **Level q (B only).** Scores s_i; k from 3.4 with (n_B, m = 600) and the common DEFF of 3.4 (n_eff = n_B / DEFF, m_eff = 600 / DEFF; DEFF is the one frozen
   max over flyer-versions). Reference numbers (scipy `betabinom`, scratchpad 2026-12-14, delta 0.10, alpha 0.05, n_B = 300): DEFF 1: k 291, target lost
   3.00 % (global rule, n = 600: 3.33 %); DEFF 1.5: 2.50 % (n_eff 200); DEFF 2: 2.00 % (n_eff 150); DEFF 3: 1.00 % (n_eff 100). The map therefore pays
   0.3-0.7 pp of lost target for halving the calibration set; that cost is in the endpoint, not hidden.
5. **Deployed c.** c(x) = q * g(x), rounded UP to the next grid value (rounding up can only lower the lost rate), clipped to [0.1, 4]. Frozen at the S7 freeze
   (`S7_freeze.md`: features, ranks, coefficients, q, k, A/B counts) before any S8 data exist. One map per flyer-version and W.
6. **Version choice stays that of Section 4** (global-c score); a map never chooses a version (no second selection on S7).

### 12.3 Endpoint, success and what the paper says (fixed now)
All on the S8 600 segments, same day-block bootstrap (2000 reps, percentile CI) and non-entry-as-lost rule as Section 6; S as in Section 1.
- **M1 (does the map help E2?)** R_map = mean S(e2cm, map-COMMON) / mean S(e2cm, global c20). MAP-WIN if lower CI > 1.00; reported label "useful" if lower >= 1.05 (CHECK;
  the map is more machinery, so a gain under 5 % is not worth claiming). Same ratio for MAP-OWN and for every competitor (descriptive: does the map help others more).
- **M2 (E2 still farther when everyone has a map?)** For each of the 5 competitor families (S7-chosen version): R_f,map = mean S(e2cm, map) / mean S(f, map).
  M2 holds if lower CI > 1 for ALL five (intersection-union, as P1). Also reported: E2-map / competitor-map in MAP-OWN, and E2-GLOBAL / competitor-map
  (if a competitor-map beats E2-global, Section 6's claim must carry the sentence "a competitor with a flight-wise c closes / reverses the gap").
- **M3 (careful enough):** the lost rate of every map at S8 <= x_max from the Beta-Binomial 95th percentile at (n_eff, k) (DEFF 1: 34 of 600 = 5.67 % for
  n_B = 300; recomputed for other DEFF at the freeze); Clopper-Pearson interval printed. A map failing M3 is reported with its numbers and not used in M1 / M2 conclusions
  (its distances are not at equal safety); no re-calibration on S8.
- **M4 (descriptive, never a gate):** Spearman correlation of g(x) with c*_i on S8 per flyer; lost rate and mean S by tercile of g; the share of segments where
  c(x) < the global c (map shortens) vs >.
- **Reading.** SUCCESS = M3 holds for e2cm AND MAP-WIN (M1). M2 only decides whether the sentence "also when every flyer has a map" is allowed.
  Paper if success: "a flight-wise stop scale from flyer-side features adds R_map (CI) at the same lost-rate guarantee; E2 stays / does not stay ahead (M2)".
  Paper if M1 is PAR (CI holds 1) or the shape selects 0 features: "a single stop scale per flyer is enough; flyer-side features at the loss do not predict the
  per-flight need (consistent with AP H2); safety map stays future work (needs wind-class information)", and the C1-EQ claim is unaffected (it is global-c).
  Paper if M1 LOSE (map worse than global, upper < 1): reported as is (halved calibration set costs more than the features give). The map NEVER replaces the Section 6
  primary, and no metric, feature list, threshold or split changes after S7 or S8 numbers.
- **What this cannot show:** no causal reading (features predict need, nothing is intervened); the oracle-class map (7.4) stays the analysis-side upper bound;
  the A/B split halves power: the MDE of M1 is larger than that of P1 (SE of the paired difference unchanged in order of magnitude, GIẢ THUYẾT; recomputed on S7
  before S8 together with Section 8).

### 12.4 Code needed (tickets; all before S7; none started)
1. `experiments/ml/s78_eval.py`, added functions (Python, pandas/numpy/scipy only; ridge by `numpy.linalg.solve`; no new dependency):
   `day_split(days, tag)` (hash split); `feature_pool(df, flyers, whitelist)` (COMMON / OWN; refuses a non-whitelisted column);
   `rank_normal(a_train, x)`; `fit_shape(Xa, cstar_a, groups)` (forward selection, CV R^2, ridge; returns feature list, coefficients, "null" flag);
   `level_q(scores_b, n_eff, m_eff, alpha, delta)` (shared with 3.2: ONE function for global and map); `deploy(x, shape, q, grid)` (round-up, clip);
   `map_endpoint(df_s8, maps, globals_)` (M1-M4 with the day bootstrap of Section 6). Reuse `level_q` and the bootstrap of Sections 3 / 6, not a copy.
2. **Planted tests** (`experiments/ml/test_s78_map.py`): (a) c* = 0.5 exp(0.8 z) with z a feature: shape selects z, Spearman near 1, MAP-WIN, lost rate within x_max
   on a synthetic exchangeable S8; (b) c* independent of every feature: shape selects 0 features, map == global on B, M1 PAR; (c) a leak column (a copy of c*, or `cls`)
   in the table: refused by the whitelist; (d) a feature pooled with a constant: dropped; (e) normalised-conformal coverage: 2000 synthetic S7/S8 draws reproduce
   P(X <= 30) within Monte Carlo error for n_B = 300; (f) rounding up never raises lost; (g) non-entry = lost, +inf c* handled; (h) day split is deterministic and
   disjoint, A and B each hold whole days; (i) a competitor-map built with the same code on its own features (MAP-OWN) works when it lacks `law_*`.
3. Export (MATLAB, Section 12.5): `config/p3n_export_params.m` CF; `tests/test_p3n_log.m:60`; the 36 -> 40 column count wherever documented.

### 12.5 Grid change BEFORE S7 (explicit code change)
Today CF = 0.5:0.1:4 (36 values). E2's median need on dev (0.37) lies below the floor, so a flight-wise map cannot shrink an easy flight below c = 0.5 and
the map's upside is truncated (c* at the floor is censored). Proposal: **CF = 0.1:0.1:4 (40 values)**, index of c = 1 becomes 10 (was 6). Needed edits:
`config/p3n_export_params.m:5`; `tests/test_p3n_log.m:60` (CF(1) = 0.1, CF(10) = 1, CF(20) = 2, numel 40); `lh_eval.CF` / `I_C1` (I_C1 is computed from CF, check
`test_evaluators.py:161` and `rn12_eval.py:41` still pass); doc strings naming "0.5:0.1:4" (`S5_criteria.md:164` index `dg20_6` -> `dg20_10`). `p3n_export.m`
and `p3n_export_eval.m` take CF from the params (no hard-coded index; checked by grep). Cost: +4 stop evaluations per (flight, W) and 8 columns per row. The
global rule (Section 3) is unaffected for flyers whose c is above 0.5; the step 0.1 is coarse (25 % at c = 0.4): a finer low end (e.g. 0.05 steps below 0.5)
is possible but not recommended (simplicity). If the S6 3D re-run (request commit 7e77d74) already started on the old grid, the dev export must be redone on the new
grid before any map number is read; the S6 PASS checks do not depend on the grid.

### 12.6 Questions for the user (recommendation first)
- **Q11 Extend the grid floor to 0.1 before S7** (12.5). Recommend yes: a one-line parameter, otherwise the map cannot be tested fairly for E2. Alternative: keep 0.5 and
  report the map as "not testable below 0.5" (weaker, saves one S6 re-run if it is already flying).
- **Q12 Map model class.** Recommend the normalised-conformal ridge shape on <= 2 rank-normalised features, one level q (simple, <= 3 parameters, exact finite-sample
  guarantee). Alternative: Mondrian terciles of one feature (3 levels, n about 100 per bin, lost target about 1 % at DEFF 3: too costly). Not recommended: LightGBM
  quantile as in AP (hundreds of parameters, no evidence it helps).
- **Q13 Feature pool.** Recommend MAP-COMMON primary, MAP-OWN secondary (E2 with `law_*`, competitors with everything). Alternative: only own as primary (more
  favourable to E2 and less fair; the COMMON map isolates the filter, OWN the whole flyer).
- **Q14 Success bar.** Recommend M1 lower CI > 1.00 with "useful" label at 1.05; alternative 1.10 as the gate (stricter, matches Q4's label).
- **Q15 A/B halving of S7.** Recommend yes (exact guarantee). Alternative: cross-conformal (CV+) uses all 600 for q but the guarantee is only 1 - 2 delta-type;
  weaker statement, not recommended.
