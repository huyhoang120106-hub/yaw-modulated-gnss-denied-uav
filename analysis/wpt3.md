# WP-T3: hybrid estimator A1h, tail-robust overbound

> **Correction (WP-S, 2026-10-22).** In H1 the GNSS-phase yaw sweeps start at
> t_loss − 48 s, so the vehicle "knows" when GNSS will be lost. In practice t_loss is
> random and unknown. Every H1 result in this report is therefore a best-case upper
> bound, not a realistic result. Results without this assumption: `analysis/wps.md`.

The criterion and every definition were committed before any result
(`analysis/decision_criterion_wpt3.md`, de2cf48) and are not changed here.

- **Part 1:** A1h (A1 whose tilt noise is switched on only after t_loss) against E0
  and A1. Scenario H1, σ_u = 1.5 m/s, 200 paired seeds 10101–10300.
- **Part 2:** k(t) calibrated as the rank-298-of-300 order statistic (one-sided 95 %
  bound of the 97.5 % quantile) on the 300 development seeds 10001–10300.
  - It is validated on 200 new fresh seeds 60001–60200, used for nothing else and
    looked at only after k(t) was fixed.
  - Same 9-cell grid and pass rule as WP-T2.
- **Runs:** GNU Octave 8.4. 400 new runs for Part 1 (G1, G2 with A1 and A1h) and
  1800 for Part 2.
- **Not changed:** earlier results and reports, including `analysis/wpt2.md`. A
  correction to its Part 3 reading is recorded below.

## Answer

1. **A1h does not win, so Part 2 uses A1 (H1).**
   - **G1:** A1h ≥ best holds at both times. It equals A1 within a few per cent and
     is 19 % better than E0 at 120 s.
   - **G2:** it fails at both times. A1h is practically A1 (85 / 213 m against
     84 / 214 m) and stays 29 % / 22 % worse than E0.
   - The expectation "A1h ≥ best of E0 and A1 at 60 and 120 s" is therefore not met
     in G2.
2. **Correction to WP-T2 Part 3.**
   - WP-T2 read the G2 gap as A1's tilt noise acting *during the GNSS-phase sweeps*.
     A1h has no tilt noise before t_loss and keeps the whole gap, so that reading is
     wrong.
   - The cost is the tilt noise *after* t_loss. It shows only when the GNSS phase
     had sweeps: with a fixed heading (WP-T2 Part 2), the same post-loss tilt noise
     makes A1 52 % better than E0.
3. **Tail-robust overbound: 9 of 9 cells pass**, against 5 of 9 in WP-T2.
   - Fresh coverage is 198–200/200 at 60 s and 195–199/200 at 120 s.
   - The lowest CP lower bound is 94.3 % (G2 at 120 s).
4. **The price is a larger k(t) and a shorter T_safe.**
   - k is 9–42 % larger than WP-T2's, depending on cell and knot.
   - T_safe(50 m) is 2–14 s shorter: G0 50/40/39/39 s, G1 37/23/18/11 s, G2 18 s.
   - T_safe(5 m) is now 0 s in every cell.
   - False confidence falls to at most 1.5 % of seeds (WP-T2: 3.5 %).

## Part 1: A1h against E0 and A1

Median current horizontal error [m] at 60 / 120 s. The reductions are
1 − med(A1h)/med(X), with the paired bootstrap 95 % CI (2000 resamples, seed 1).

| level | E0 | A1 | A1h | A1h vs E0, 60 s | 120 s | A1h vs A1, 60 s | 120 s | A1h ≥ best 60 / 120 s |
|---|---|---|---|---|---|---|---|---|
| G0 | 39.7 / 94.3 | 39.7 / 94.3 | 39.7 / 94.3 | 0 (identical) | 0 | 0 | 0 | tie (q_c = 0) |
| G1 | 86.2 / 268.0 | 84.5 / 211.3 | 84.3 / 215.9 | +2 % [−9, +20] | **+19 % [+7, +32]** | +0 % [−8, +9] | −2 % [−7, +4] | **YES / YES** |
| G2 | 66.3 / 173.7 | 84.3 / 213.7 | 85.2 / 212.7 | **−29 % [−51, −15]** | **−22 % [−38, −4]** | −1 % [−6, +4] | +0 % [−7, +5] | no / no |

- **Data.**
  - G0 comes from the WP-T2 runs on these seeds. A1h = A1 = E0 there by
    construction, which `tests/test_wpt3.m` checks.
  - G1 and G2 were rerun with A1 and A1h. A1 and E0 reproduce WP-T2 Part 2/3
    exactly (same medians).
- **Rule.** A1h "wins" only if A1h ≥ best holds at 60 and 120 s in G1 and in G2. It
  fails in G2, so Part 2 uses A1.

### What this says about the G2 gap (correction to WP-T2 Part 3)

WP-T2 Part 3 found that two single switches remove the G2 gap between A1 and E0:
- tilt noise off (H4a);
- a fixed heading in the GNSS phase (F).

Because the tilt noise q_c·r² is nonzero only while the vehicle turns, it concluded
that the noise hurts *while the vehicle sweeps in the GNSS phase*. Part 1 tests this
directly. Combining WP-T3 Part 1 with WP-T2 Parts 2 and 3 (all on the same 200 paired
seeds):

| estimator | tilt noise before t_loss | tilt noise after t_loss | G2, H1: 60 / 120 s | G2, F: 60 / 120 s |
|---|---|---|---|---|
| E0 (c estimated) | off | off | 66.3 / 173.7 | 102.5 / 392.2 |
| H4a (c held) | off | off | 66.2 / 175.0 | 101.1 / 354.7 |
| A1h (c held) | off | on | 85.2 / 212.7 | — |
| A1 (c held) | on | on | 84.3 / 213.7 | 90.9 / 258.5 |

- **A1h ≈ A1.** Removing the tilt noise before t_loss changes nothing (paired:
  −1 % [−6, +4], +0 % [−7, +5]). The tilt noise during the GNSS-phase sweeps
  therefore does not cause the gap.
- **A1h ≠ H4a.** The two differ only after t_loss, and A1h is 22–29 % worse than E0
  while H4a ≈ E0. So the gap is caused by the tilt noise *after* t_loss.
- **It needs the GNSS-phase sweeps.** With a fixed heading in the GNSS phase, the
  same post-loss tilt noise helps: A1 is 52 % better than E0 at 120 s (WP-T2 Part 3).
- **Reading (interpretation, not a separate test).**
  - After the sweeps, the G2 filters (with the Phase 2 gyro-bias random walk) start
    the outage with a well-calibrated gyro and attitude.
  - The added post-loss tilt noise then mainly lets the attitude wander, which costs
    more than it buys.
  - Without the sweeps, the attitude and gyro bias are poorly calibrated at t_loss,
    and the same noise lets the filter absorb the resulting tilt errors.
- **What is unaffected.**
  - Every WP-T2 number stands, including its Part 3 table and the "two switches
    remove the gap" result.
  - Only the sentence attributing the cause to the GNSS-phase sweeps
    (`analysis/wpt2.md`, Answer item 3 and Part 3 "Reading") is wrong. It is left as
    committed, per "do not change earlier results".

## Part 2: rank-298 overbound on 300 development seeds, 200 new fresh seeds

Estimator A1 (H1), as in WP-T2. Only the quantile changes: rank 298 instead of 292.

### Coverage of the inflated 95 % ellipse

A pass needs ≥ 190/200 and a lower CP bound ≥ 90 % at both 60 s and 120 s. There is
no recalibration.

| cell | k(t) at 0 / 30 / 60 / 90 / 120 s | dev 60 / 120 s | fresh 60 s [CP 95 %] | fresh 120 s [CP 95 %] | result |
|---|---|---|---|---|---|
| G1, 0.5 | 1.508 / 1.452 / 1.572 / 1.584 / 1.574 | 99.3 / 100.0 % | 198 [96.4, 99.9] | 196 [95.0, 99.5] | **PASS** |
| G1, 1.0 | 1.455 / 1.308 / 1.661 / 1.662 / 1.606 | 99.7 / 99.3 % | 200 [98.2, 100.0] | 198 [96.4, 99.9] | **PASS** |
| G1, 1.5 | 1.398 / 1.121 / 1.532 / 1.533 / 1.499 | 99.7 / 99.3 % | 200 [98.2, 100.0] | 196 [95.0, 99.5] | **PASS** |
| G1, 2.5 | 1.719 / 1.714 / 1.095 / 1.409 / 1.360 | 99.3 / 99.3 % | 200 [98.2, 100.0] | 198 [96.4, 99.9] | **PASS** |
| G0, 0.5 | 1.411 / 1.483 / 1.491 / 1.294 / 1.174 | 99.3 / 99.3 % | 199 [97.2, 100.0] | 197 [95.7, 99.7] | **PASS** |
| G0, 1.0 | 1.406 / 1.410 / 1.414 / 1.414 / 1.371 | 99.7 / 100.0 % | 199 [97.2, 100.0] | 198 [96.4, 99.9] | **PASS** |
| G0, 1.5 | 1.400 / 1.362 / 1.352 / 1.524 / 1.519 | 99.7 / 100.0 % | 200 [98.2, 100.0] | 198 [96.4, 99.9] | **PASS** |
| G0, 2.5 | 1.395 / 1.277 / 1.269 / 1.497 / 1.493 | 99.3 / 100.0 % | 200 [98.2, 100.0] | 199 [97.2, 100.0] | **PASS** |
| G2, 1.5 | 1.397 / 1.127 / 1.288 / 1.441 / 1.446 | 99.3 / 99.3 % | 198 [96.4, 99.9] | 195 [94.3, 99.2] | **PASS** |

- **The cells that failed in WP-T2 now pass with margin.**
  - G1 at 0.5, 1.5 and 2.5 m/s needed 190 at 120 s and had 188–189. Here they have
    196–198, on other fresh seeds.
  - G2 had 187 at 60 s and now has 198.
- **k(t) is larger than WP-T2's at every knot.**
  - At 120 s the ratio to WP-T2's k is 1.10–1.29; at 0 s it is 1.14–1.42.
  - Development and k(t) data are the same seeds as in WP-T2. Only the rank differs,
    so the change in k is a property of the tail between ranks 292 and 298.
- **Shape of k(t).** k(t) is not monotone in some cells, e.g. G1 at 2.5 m/s:
  1.71 at 0–30 s, 1.10 at 60 s. The knots are the minimum-sum piecewise-linear
  envelope of the pointwise k_req(τ) (`wpc3_knots`), and k_req follows the third-
  largest development value at each τ.

### T_safe [s] on the fresh seeds: median [25th, 75th percentile]

No seed is censored (> 120 s) in any cell. WP-T2's medians are in parentheses; they
come from other fresh seeds (50001–50200), so the comparison is not paired.

| cell | w = 5 m | w = 15 m | w = 30 m | w = 50 m |
|---|---|---|---|---|
| G1, 0.5 | 0 [0, 0] (2) | 11 [10, 12] (13) | 23 [21, 25] (26) | 37 [34, 40] (41) |
| G1, 1.0 | 0 [0, 0] (2) | 8 [7, 8] (9) | 14 [13, 15] (17) | 23 [21, 25] (26) |
| G1, 1.5 | 0 [0, 0] (2) | 7 [6, 7] (7) | 12 [11, 13] (13) | 18 [17, 20] (20) |
| G1, 2.5 | 0 [0, 0] (1) | 4 [4, 4] (6) | 7 [7, 8] (10) | 11 [10, 11] (14) |
| G0, 0.5 | 0 [0, 0] (4) | 18 [18, 19] (22) | 32 [31, 34] (39) | 50 [47, 53] (64) |
| G0, 1.0 | 0 [0, 0] (3) | 17 [17, 17] (20) | 29 [28, 29] (33) | 40 [40, 41] (46) |
| G0, 1.5 | 0 [0, 0] (3) | 17 [17, 17] (19) | 28 [28, 28] (32) | 39 [38, 39] (43) |
| G0, 2.5 | 0 [0, 0] (3) | 17 [17, 17] (19) | 29 [29, 29] (31) | 39 [39, 39] (42) |
| G2, 1.5 | 0 [0, 0] (2) | 7 [6, 7] (7) | 12 [11, 13] (13) | 18 [17, 20] (20) |

- **Figure.** `results/fig_wpt3_tsafe.png` (`figures/fig_wpt_tsafe.m` on
  `results/wpt3_summary.mat`) shows T_safe(50 m) against σ_u.
  - G1 falls from 37 to 11 s.
  - G0 falls from 50 s and levels off at 39–40 s for σ_u ≥ 1 m/s.
  - G2 equals G1 at 1.5 m/s.
- **w = 5 m.** With k(0) ≈ 1.4–1.7, the inflated ellipse already exceeds the 5 m
  corridor at t_loss, so T_safe = 0 in every seed.
- **Cost of the robust rank.** It is 2–14 s at 50 m. The largest cost is for G0 at
  0.5 m/s (64 → 50 s), where k at 60 s rises by 36 % (1.096 → 1.491).

### False confidence

This is the share of seeds whose true error leaves the corridor while the rule says
continue, with its CP 95 % interval. The share of continue points follows it.

| cell | w = 5 m | w = 15 m | w = 30 m | w = 50 m |
|---|---|---|---|---|
| G1, 0.5 | 0.0 % [0.0, 1.8]; 0 % | 1.0 % [0.1, 3.6]; 0.27 % | 1.0 % [0.1, 3.6]; 0.31 % | 0.5 % [0.0, 2.8]; 0.05 % |
| G1, 1.0 | 0.0 % [0.0, 1.8]; 0 % | 0.5 % [0.0, 2.8]; 0.20 % | 1.0 % [0.1, 3.6]; 0.28 % | 1.0 % [0.1, 3.6]; 0.18 % |
| G1, 1.5 | 0.0 % [0.0, 1.8]; 0 % | 0.5 % [0.0, 2.8]; 0.23 % | 1.5 % [0.3, 4.3]; 0.34 % | 1.0 % [0.1, 3.6]; 0.19 % |
| G1, 2.5 | 0.0 % [0.0, 1.8]; 0 % | 0.5 % [0.0, 2.8]; 0.12 % | 0.5 % [0.0, 2.8]; 0.13 % | 0.0 % [0.0, 1.8]; 0 % |
| G0, 0.5 | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.5 % [0.0, 2.8]; 0.01 % |
| G0, 1.0 | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % |
| G0, 1.5 | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % |
| G0, 2.5 | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % | 0.0 % [0.0, 1.8]; 0 % |
| G2, 1.5 | 0.0 % [0.0, 1.8]; 0 % | 0.5 % [0.0, 2.8]; 0.23 % | 1.0 % [0.1, 3.6]; 0.30 % | 1.0 % [0.1, 3.6]; 0.19 % |

- **Per seed:** at most 1.5 % (3 of 200), against up to 3.5 % in WP-T2.
- **Per continue point:** at most 0.34 %.
- **G0:** no false confidence below 50 m, and one seed at 50 m.
- **w = 5 m:** zero trivially, since T_safe = 0.
- The error is A1's with FTE = 0 (ASSUMPTION), as in WP-C3, WP-T and WP-T2.

### A1 (H1) against E0 on the fresh seeds

Median error [m] with the 95 % bootstrap CI, and the paired reduction 1 − A1/E0.

| cell | A1 60 s | E0 60 s | 60 s | A1 120 s | E0 120 s | 120 s |
|---|---|---|---|---|---|---|
| G1, 0.5 | 36.1 [33.4, 38.4] | 60.9 [53.5, 66.4] | **+41 % [+33, +46]** | 74.7 [66.7, 77.9] | 114.7 [103.3, 124.0] | **+35 % [+28, +44]** |
| G1, 1.0 | 62.1 [58.3, 69.3] | 88.1 [82.7, 95.5] | **+29 % [+20, +35]** | 149.8 [137.7, 156.2] | 218.8 [197.8, 238.2] | **+32 % [+24, +39]** |
| G1, 1.5 | 80.5 [75.7, 85.1] | 101.2 [90.8, 113.4] | **+20 % [+11, +29]** | 204.3 [182.7, 217.4] | 314.0 [266.3, 341.2] | **+35 % [+24, +43]** |
| G1, 2.5 | 104.7 [96.5, 113.6] | 121.3 [109.3, 137.4] | **+14 % [+1, +24]** | 252.0 [230.8, 267.7] | 397.1 [362.6, 446.7] | **+37 % [+30, +45]** |
| G0, all σ_u | = E0 | | 0 (A1 = E0) | = E0 | | 0 |
| G2, 1.5 | 82.3 [75.4, 89.6] | 74.5 [66.4, 81.7] | −11 % [−27, +4] | 206.1 [191.5, 223.7] | 188.2 [164.3, 216.9] | −10 % [−29, +4] |

- **G1:** A1 is better than E0 at both times in every cell, by 14–41 % at 60 s and
  32–37 % at 120 s. This is close to WP-T2 and slightly larger.
- **G2:** A1 is again worse than E0, by 10–11 %. On these seeds the CI includes 0;
  on the WP-T2 fresh seeds it was −18 % with the CI excluding 0. The direction
  agrees with Part 1.

## Choices and caveats

- **Part 1 G0 is not rerun** (criterion). A1h = A1 = E0 is exact for q_c = 0, and is
  tested.
- **The estimator in Part 2 is A1, not A1h** (criterion: A1h did not win). In G1 the
  two are equivalent (Part 1), so a Part 2 with A1h would very likely give the same
  G1 result. This was not run.
- **The overbound is checked only at 60 and 120 s** (criterion, as in WP-T2). T_safe
  uses k(t) over the whole outage.
- **Seed sets.**
  - All cells share the development and fresh seed sets (common random numbers), so
    the cells are not independent.
  - The WP-T2 and WP-T3 fresh sets differ, so the T_safe comparison with WP-T2 is
    not paired.
- **Order statistic.** With rank 298 of 300, k(t) follows the third-largest
  development value. It is sensitive to a few extreme seeds, which is what makes
  k(t) non-monotone in some cells.
- **Platform.** Octave numbers; MATLAB draws other random numbers.
- **Interruptions.** Part 2 ran without interruption on 4 processes (about 13 h,
  about 97 s per run).

## Reproduce

From the repository root (MATLAB R2022b). This needs:
- the WP-T and WP-T2 development runs (`results/wpt_<cell>_dev.mat`,
  `results/wpc2_H1.mat`, `results/wpt2_<cell>_dev.mat`);
- `results/wpt2_G0_su150_dev.mat`, for the Part 1 G0 row.

```
addpath('checks'); add_project_paths; addpath('experiments/wpt3');
t3 = wpt3_params(params_default(), wpr_params(params_default()));
jobs = wpt3_jobs(t3, 'p1');           % then wpt3_jobs(t3, 'p2', 'A1')
for j = 1:numel(jobs), wpt3_run(jobs(j), 1, 1); end   % resumes from per-seed files
wpt3_run_all('p1')                    % Part 1 table and the win decision
wpt3_run_all('summary', 'A1')         % results/wpt3_summary.md, .mat, results/fig_wpt3_tsafe.png
results = runtests('tests/test_wpt3.m')
```

- **Parallel workers.** They call `wpt3_run(job, part, 4)`.
- **Tests (Octave 8.4).** `test_wpt3` passes.
