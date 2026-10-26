# WP-C2: the remaining b_a bias, and covariance overbounding

> **Correction (WP-S, 2026-10-22).** In H1 the GNSS-phase yaw sweeps start at
> t_loss − 48 s, so the vehicle "knows" when GNSS will be lost. In practice t_loss is
> random and unknown. Every H1 result in this report is therefore a best-case upper
> bound, not a realistic result. Results without this assumption: `analysis/wps.md`.

The criterion and every definition were committed before any result
(`analysis/decision_criterion_wpc2.md`, 0b1d554) and are not changed here.

- Base estimator: A1 of WP-C.
- Seeds: development 10001–10050 (N = 50); fresh seeds 20001–20050 for Part 2.
- Runs: GNU Octave 8.4.
- Not changed: Gate 2 and earlier WPs.

## Answer

- **Part 1: the remaining b_a bias.**
  - **H1 removes it.** Sweeping the heading during the GNSS phase too
    (±180°, 30 °/s, from 12 s) brings b_a at t_loss from 0.268 m/s² (3.9σ, A1) to
    0.053 m/s² (1.1σ). The median position error drops to 68.3 / 173.1 m
    (A1: 78.4 / 190.1 m).
  - **This supports the hypothesis.** At a fixed heading, the slow gust and the
    body-fixed bias cannot be separated; turning the vehicle separates them.
  - **H3 is the converse test.** A GNSS phase twice as long, with the extra time
    flown straight at a fixed heading, makes b_a worse: 0.421 m/s², 8.1σ.
  - **H1 alone does not make the filter consistent.** The NEES share is 52 %
    (A1 60 %), and mean NEES is 1.78 at 60 s (in band) and 2.95 at 120 s (above).
    The bias is gone, but the position covariance after t_loss is still too small
    late in the outage.
- **No case meets the three conditions** (NEES share ≥ 90 %, gap ≤ 30 %, error
  ≥ 20 % below E0 at both times).
  - H1 is the only helpful change, so the combination HC is H1 itself; it is not run
    separately (criterion rule).
- **Part 2: overbounding.**
  - The best configuration by NEES share is H2 (66 %).
  - Calibration on the development seeds gives k = 1.27 (covariance × 1.61), with
    development coverage 100 % / 96 % at 60 / 120 s.
  - **Validation on the 50 fresh seeds, k fixed:** coverage 96 % (48/50) at 60 s
    and 94 % (47/50) at 120 s. **Not validated:** the 120 s value is one seed short
    of ≥ 95 %.
  - The Clopper–Pearson intervals ([86, 100] % and [83, 99] %) contain 95 %. With
    50 seeds, a true 95 % coverage shows ≥ 48/50 only about half the time.

## Part 1 results (N = 50, times after t_loss)

| case | change | b_a at t_loss [m/s²] | b_a [σ] | NEES in band | NEES 60 / 120 s | error median [m] | vs own E0 | gap to truth-model PCRB | helpful |
|---|---|---|---|---|---|---|---|---|---|
| A1 | (reference) | 0.268 | 3.9 | 60 % | 2.11 / 3.76 | 78.4 / 190.1 | +16 % / +17 % | +62 % / +83 % | — |
| **H1** | sweeps also in the GNSS phase | **0.053** | **1.1** | 52 % | 1.78 / 2.95 | **68.3 / 173.1** | +16 % / +28 % | +97 % / +94 % | **yes** |
| H2 | gust τ = L_u/max(V_air, V_min) | 0.311 | 4.7 | 66 % | 2.13 / 4.00 | 71.2 / 211.6 | +24 % / +7 % | +57 % / +84 % | no |
| H3 | GNSS phase 2× longer | 0.421 | 8.1 | 61 % | 1.36 / 2.77 | 61.7 / 144.0 | −36 % / +25 % | +54 % / +66 % | no |
| H4a | no added tilt noise | 0.132 | 7.0 | 2 % | 16.2 / 18.4 | 106.4 / 244.9 | −14 % / −7 % | +131 % / +169 % | no |
| H4b | A1 as a UKF | 0.280 | 4.0 | 42 % | 2.71 / 4.98 | 87.6 / 220.1 | +6 % / +4 % | +81 % / +103 % | no |
| H5 | s, c, kd held | 0.263 | 3.8 | 18 % | 3.71 / 5.55 | 112.2 / 263.3 | −20 % / −15 % | +111 % / +120 % | no |

None of the cases meets any of the three conditions.

**Scenario references.** E0 and the truth-model PCRB come from each case's own
scenario:

| scenario | E0 median [m] | truth-model PCRB [m] |
|---|---|---|
| base (A1, H2, H4, H5) | 93.2 / 228.5 | 54.3 / 124.9 |
| H1 | 81.6 / 239.9 | 42.4 / 106.7 |
| H3 | 45.5 / 191.0 | 42.1 / 103.6 |

**Reading the cases.**
- **H1.** With sweeps in the GNSS phase the bound falls more than the error, so H1's
  gap grows (+97 % / +94 %) even though its error is lower than A1's.
- **H2.** Best NEES share (66 %) and the best 60 s error of the base scenario (71.2 m).
  It is not helpful: b_a is worse (0.311), and the 120 s error is 11 % worse than
  A1's, over the 10 % limit.
  - The truth gust has a fixed τ = 16.6 s. On the straight path H2 sets the filter's
    τ near 31 s, so it moves the filter away from the truth (as noted in the
    criterion).
- **H3.** E0 itself is much better here (45.5 m at 60 s): 70 s more GNSS on the
  straight line. A1's −36 % at 60 s is relative to that better E0; A1's own error
  (61.7 m) is lower than in the base scenario.
- **H4a.** The added tilt noise is needed: without it the filter is badly
  overconfident (NEES 16–18).
- **H4b (UKF).** No gain over the EKF.
- **H5.** Holding s and kd as consider parameters makes everything worse, as A2 did
  in WP-C.

**Removal chain.** H1 alone removes the b_a bias (0.268 → 0.053 m/s²). No
combination is needed, since no other change helps. What H1 does not remove is the
under-estimated position covariance late in the outage (NEES 2.95 at 120 s).

## Part 2 results

**Development seeds** (best configuration H2):
- calibration over the two times: k_raw = 1.270;
- k = max(1, k_raw) = 1.270;
- coverage 100 % at 60 s and 96 % at 120 s.

**Fresh seeds** (20001–20050, k fixed):

| | 60 s | 120 s |
|---|---|---|
| coverage of the 95 % ellipse | 96 % (48/50) | 94 % (47/50) |
| Clopper–Pearson 95 % interval | [86, 100] % | [83, 99] % |
| meets ≥ 95 % | yes | no |

- On the fresh seeds, H2 without inflation has a NEES share of 61 %, mean NEES
  2.31 / 3.88, and median error 79.7 / 201.9 m. That is close to its development
  values (66 %, 2.13 / 4.00, 71.2 / 211.6 m), so the configuration transfers.
- The k = 1.27 inflation covers the fresh errors to within one seed of the target
  at 120 s.

**Note on the choice.** By the rule fixed in the criterion, the best configuration
is H2 (highest NEES share), not H1, even though H1 is the one that removes the
b_a bias. An H1-based overbound was not run.

## Caveats

- **Scenario scope.** H1 and H3 change the truth path, so their errors and bounds
  belong to their own scenarios. The "helpful" test compares them with A1 on the
  base scenario, as fixed in the criterion.
- **H4b numerics.** The UKF holds c at 0 to rounding only (|c| ≤ 2e-14, std
  ≤ 3e-9), because its sigma points come from an eigendecomposition when c has zero
  variance.
- **Run interruption.** The container restarted during the stage-1 runs, after 24
  of the base scenario's seeds. The runs resumed from the saved per-seed files, so
  no seed was lost or repeated.
- **Platform and sample.** Octave numbers; MATLAB draws other random numbers. One
  path, one wind, IMU level G1.

## Reproduce

From the repository root (MATLAB R2022b):

```
addpath('checks'); root = add_project_paths;
for d = {'wpr', 'wpc', 'wpc2'}, addpath(fullfile(root, 'experiments', d{1})); end
wpc2_run_all              % stage 1, HC if needed, fresh seeds; results/wpc2_summary.md
wpc2_run_all('summary')   % tables from results/wpc2_{base,H1,H3,fresh}.mat
results = runtests('tests/test_wpc2.m')
```

- **Octave run time.** About 3.5 h on 4 processes: stage 1 about 3 h, fresh seeds
  about 30 min.
- **Tests (Octave 8.4).** `test_wpc2` passes.
