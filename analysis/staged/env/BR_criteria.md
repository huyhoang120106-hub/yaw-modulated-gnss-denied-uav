# BR criteria: re-initialise the accelerometer bias at the drag calibration

Written 2026-12-02, before any BR flight beyond a mechanics pilot. The user: "làm đi". Follows `KC.md`.

## Why

Before the calibration, the filter flies the nominal drag model, which is off by about 15 % on purpose, and treats it as near exact. The drag misfit is absorbed into the bias state.

At the final entry, on 7 of 8 strong segments:
- the filter's bias is off by 0.25–1.55 m/s²;
- that is 5–60× its own claimed sd.

The calibration fits drag **and** offset on the same data. Its offset (`cal.b`) is off by only 0.04–0.27 m/s², but the calibration step discards it.

## Change (one change only)

At the calibration, the bias state is set from `cal.b`:
- its variance is the fit's two-half spread, `sig_b = |b_a − b_b| / 2` per axis, the same rule as `sig_rel` for the drag;
- that variance is never set below the variance the state already had, so no new certainty is claimed and no new constant is introduced;
- its cross-covariances are zeroed.

Code:
- `wpn_simulate`: the `cal_bias_reinit` branch;
- `e1g_dragfit_sm`: `cal.sig_b`;
- `e1g_params`: `cal_bias_reinit` (default false).

**Not changed here**, on purpose (one change at a time): a defect found while writing this. In `e1g_dragfit_sm` the first half's fit returns its residual RMS into `sa`, the variable that holds the per-axis noise weights. So the later fits (the second half, the other forms, the final fit) are weighted by that RMS instead of the filter's noise estimate. It gets its own stage after BR.

## Flyers

E2 YC (whole-series calibration, YC mission) + BR, at three claimed drag uncertainties:

| flyer | claim | compared with |
|---|---|---|
| e2b1 | 1 % | e2k1 (KS) |
| e2b2 | 2 % | e2cf (YD) |
| e2b8 | 8 % | e2k8 (KS) |

- `s3_cells('br')`, `br_jobs`; `env_matlab_run('br')`: 150 dev segments × 3 = **450 flights**, about 11 h.
- Then `env_matlab_run('summarybr')`.
- Evaluator: `python experiments/ml/br_eval.py`.

## Rules (fixed now)

| label | condition |
|---|---|
| **B-gain** | e2b1 / e2k1 (paired HL of L\*), at W 100 **and** 200, over all 150 segments **and** in strong wind: ≥ 1.10 with CI lower > 1 |
| **B-safe** | e2b1's fair-stop danger ≤ 8 % at every W (LH's "safe") |
| **B-all** | e2b1 beats every competitor at W 100 and 200 (LH: fair ratio CI lower > 1) |
| **B-honest** (reported, not required) | ρ(60) in [0.67, 1.5] in ≥ 2 of 3 classes |
| **B-shipped** (reported, not required) | own-bound danger ≤ 10 % and below every competitor's at every W |

**Logged:**
- e2b2 / e2cf and e2b8 / e2k8;
- the claim effect after BR: e2b1 / e2b8 and e2b2 / e2b8 in strong wind (KS's H-con gap, re-measured);
- the smallest-ratio competitor per W.

**Decision:**
1. **B-gain and B-safe** → BR becomes part of ours. The claim range is re-read on the BR flyers by KS's rules (admissible = SAFE and ALL), with the value still picked on calibration seeds at S7.
2. **B-gain not met** → BR is not adopted. Report the numbers, hypotheses only.
3. **B-safe not met** → STOP, to the user.

## Pilot

One Octave flight of e2b1 on seed 92758 (filter bias error 1.51 m/s² in KC), mechanics only:
- the bias at the calibration equals `cal.b`;
- its variance is ≥ the old one and equals the two-half spread where that is larger;
- the flight enters the final pass;
- the export works.

## Pilot result and revision before any judged flight (2026-12-02)

Pilot (Octave, seed 92758, e2b1; mechanics only):
- entered the final pass; form M;
- `cal.b` = [−0.687 −0.429] (truth [−0.633 −0.563]);
- bias at the entry [−0.759 −0.735], against [−1.0 −2.0] for e2k1 in KC (error 1.51);
- export: 327 columns, `nees60` present.

The pilot also showed `sig_b` = [0.097 0.003]: one split can give almost zero.

**Revision (code review of the estimator, commit 0f4612c, before any judged BR flight).** The BR flyers now carry these fixes. B-gain therefore judges the fixed bundle against KS's e2k1 (old code).
1. `sig_b` is floored at the final fit's own least-squares standard error. BR uses it directly, no longer floored at the old, over-confident variance.
2. `e1g_dragfit_sm` no longer overwrites its noise weights `sa` with the first fit's residual RMS.
3. The whole-series fit receives the fixes' real times. Before, it assumed even spacing.
4. E2's sample window restarts when a calibration is made. Samples made with the old drag model or the old bias no longer step against later ones.
5. The gust covariance transition equals the state's exact one.
6. `unique(..., 'first')` in E2_WIND_LAW.
7. Solver constants moved to `e1g_params` (NUMERIC).

Fixes 2–6 also change E2 YC itself. If KS's e2k / e2cf numbers are needed for the paper, they must be re-flown with this code.

## Pilot 2, with every review fix (Octave, seed 92758, 2026-12-02; mechanics only)

- Entered; L\*200 775 m; `nees60` 0.91.
- The calibration now picks form L. The fit weights are no longer overwritten.
- `cal.b` = [−0.691 −0.432]. `sig_b` = [0.167 0.047]: the least-squares floor now acts, no near-zero value.
- E2's window kept: 893 samples at the loss (re-made after the calibration). Law σ 1.12, T 2.2 s, q 0.178.
- **Observed (hypothesis, not a code defect):** between the calibration and the entry, the bias state drifts away from `cal.b` again:
  - at the entry [−0.82 −0.95] against truth [−0.63 −0.56];
  - y off by 0.38 with sd 0.039 (10σ).
  - With a small claimed drag uncertainty (1 %), the filter again routes the drag-form misfit (linear fit, quadratic truth) into the bias.
  - The full run measures how much of BR's gain survives. It is not changed before the run (one change at a time).

## Evaluator revision before any judged flight (code review of `experiments/ml`, 2026-12-02)

The rules' thresholds are unchanged. How they are computed:
- **B-all** uses LH's rule (the smallest point ratio's CI lower bound > 1). Before, it required every competitor's CI to be above 1, which differed from the rule this file cites.
- **B-gain** counts a segment where e2k1 entered and e2b1 did not as an e2b1 failure (L\* = 0). Each ratio prints its n, the dropped pairs and the censored pairs. Censored L\* still enters HL as its value (the declared rule).
- **B-safe** is checked on the segments common to all competitors **and** on all of e2b1's own segments.
- **Distance reference.** Every row of `lh_features.csv` must use the same one (AP_EXPORT `dref`, default 'p0' = from the first-loss point, which every log has). `summarybr` exports with 'p0', so e2b1 and the old flyers are comparable.
- **Tests.** `experiments/ml/test_evaluators.py` checks the labels on planted tables. The KS result is reproduced unchanged.
