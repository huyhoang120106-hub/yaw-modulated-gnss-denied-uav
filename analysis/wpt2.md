# WP-T2: robust calibration, yaw contribution, G2 diagnosis

> **Correction (WP-S, 2026-10-22).** In H1 the GNSS-phase yaw sweeps start at
> t_loss − 48 s, so the vehicle "knows" when GNSS will be lost. In practice t_loss is
> random and unknown. Every H1 result in this report is therefore a best-case upper
> bound, not a realistic result. Results without this assumption: `analysis/wps.md`.

The criterion and every definition were committed before any result
(`analysis/decision_criterion_wpt2.md`, b5ba35f) and are not changed here.

- **Method:** H1 + k(t) on the 9-cell WP-T grid. The configuration and the IMU levels
  are unchanged.
- **Seeds:**
  - development seeds 10001–10300;
  - 200 new fresh seeds 50001–50200, used for nothing else and looked at only after
    k(t) was fixed;
  - Parts 2 and 3 use 200 seeds, 10101–10300.
- **Runs:** GNU Octave 8.4, about 4650 new runs.
- **Not changed:** earlier results and reports.

## Answer

1. **Robust calibration: 5 of 9 cells pass.**
   - **All four G0 cells pass**, by a wide margin: 194–197 of 200 covered.
   - **G1 passes only at σ_u = 1.0 m/s**, with exactly 190/200 at 120 s.
   - **G1 at 0.5, 1.5 and 2.5 m/s fails at 120 s**, with 189, 189 and 188 of 200; 190
     are needed.
   - **G2 fails at 60 s** (187/200).
   - The calibration is the rank-292-of-300 order statistic. On the development seeds
     it covers 97.3–98.3 % at both times in every cell. On the fresh seeds, G1 and
     G2 lose 2–5 points of coverage near the end of the outage (details below).
2. **Yaw sweeps in the GNSS phase help in every level by 120 s.**
   - With the same estimator (A1), sweeping the heading during the GNSS phase lowers
     the 120 s error by 17–19 % compared with a fixed heading, at every IMU level.
     All intervals exclude 0.
   - At 60 s the gain is significant only for G0.
   - E0 gains more, 32–56 % at 120 s in G1 and G2.
3. **G2 diagnosis.**
   - H1 is worse than E0 because of A1's tilt noise. Switching it off (H4a) removes
     the gap; estimating c (Ct) does not.
   - The gap needs the GNSS-phase sweeps. With a fixed heading in the GNSS phase, A1
     is 52 % better than E0 at 120 s.
   - The tilt noise q_c·r² is nonzero only while the vehicle turns. So it is the tilt
     noise acting during the GNSS-phase sweeps that hurts (interpretation; see
     Part 3).

## Part 1: calibration on 300 development seeds, validation on 200 fresh seeds

### Coverage of the inflated 95 % ellipse

Pass requires ≥ 190/200 at both 60 s and 120 s.

| cell | k(t) at 0 / 30 / 60 / 90 / 120 s | dev 60 / 120 s | fresh 60 s [CP 95 %] | fresh 120 s [CP 95 %] | result |
|---|---|---|---|---|---|
| G1, 0.5 | 1.225 / 1.237 / 1.411 / 1.418 / 1.339 | 98.0 / 97.7 % | 193 [92.9, 98.6] | **189** [90.4, 97.2] | FAIL |
| G1, 1.0 | 1.158 / 1.113 / 1.340 / 1.416 / 1.407 | 98.3 / 97.7 % | 194 [93.6, 98.9] | 190 [91.0, 97.6] | **PASS** |
| G1, 1.5 | 1.167 / 1.003 / 1.144 / 1.278 / 1.341 | 97.7 / 97.3 % | 191 [91.6, 97.9] | **189** [90.4, 97.2] | FAIL |
| G1, 2.5 | 1.213 / 1.207 / 1.001 / 1.045 / 1.052 | 98.3 / 97.3 % | 194 [93.6, 98.9] | **188** [89.8, 96.9] | FAIL |
| G0, 0.5 | 1.203 / 1.186 / 1.096 / 1.093 / 1.046 | 97.3 / 97.3 % | 194 [93.6, 98.9] | 196 [95.0, 99.5] | **PASS** |
| G0, 1.0 | 1.208 / 1.135 / 1.188 / 1.209 / 1.127 | 98.0 / 97.3 % | 195 [94.3, 99.2] | 197 [95.7, 99.7] | **PASS** |
| G0, 1.5 | 1.216 / 1.128 / 1.173 / 1.217 / 1.182 | 98.0 / 98.3 % | 195 [94.3, 99.2] | 197 [95.7, 99.7] | **PASS** |
| G0, 2.5 | 1.224 / 1.148 / 1.114 / 1.198 / 1.166 | 97.3 / 98.3 % | 196 [95.0, 99.5] | 196 [95.0, 99.5] | **PASS** |
| G2, 1.5 | 1.166 / 1.001 / 1.125 / 1.213 / 1.319 | 97.3 / 97.3 % | **187** [89.1, 96.5] | 190 [91.0, 97.6] | FAIL |

- **What 300 development seeds changed.** In WP-T, 50 seeds set k(120 s) ≈ 1.00 for
  G0 and every G0 cell failed. With 300 seeds, k(120 s) = 1.05–1.18 and all G0 cells
  pass.
- **G1 and G2 fail narrowly.**
  - The G1 failures are 1–2 seeds short of 190 at 120 s; G2 is 3 seeds short at
    60 s.
  - In every failing cell the lower CP bound is about 90 % (89.1–90.4 %), so these
    are borderline results, not gross under-coverage.
  - Still, rank 292 should give ≥ 95 % with probability ≥ 0.95 per cell. Three G1
    cells at 94.0–94.5 % at 120 s, with common random numbers, mean the fresh G1 tail
    at 120 s is heavier than the development tail.
  - Out of the inflated ellipse at 120 s: about 2.3–2.7 % of the development seeds,
    against 5–6 % of the fresh seeds.
  - No code or seed-handling difference was found. G0, run on the same fresh seeds,
    shows no such shift.
  - **Reading:** for G1/G2, 300 development seeds still underestimate the tail at the
    end of the outage. A pass would need a larger k(120 s) than the rank-292 rule
    gives.

### T_safe [s] on the fresh seeds: median [25th, 75th percentile]

No seed is censored (> 120 s) in any cell.

| cell | w = 5 m | w = 15 m | w = 30 m | w = 50 m |
|---|---|---|---|---|
| G1, 0.5 | 2 [2, 2] | 13 [12, 14] | 26 [24, 28] | 41 [38, 44] |
| G1, 1.0 | 2 [2, 2] | 9 [9, 10] | 17 [15, 18] | 26 [24, 28] |
| G1, 1.5 | 2 [2, 2] | 7 [7, 8] | 13 [12, 14] | 20 [19, 22] |
| G1, 2.5 | 1 [1, 1] | 6 [6, 6] | 10 [9, 10] | 14 [13, 14] |
| G0, 0.5 | 4 [4, 4] | 22 [21, 22] | 39 [38, 42] | 64 [61, 69] |
| G0, 1.0 | 3 [3, 3] | 20 [20, 20] | 33 [32, 33] | 46 [45, 47] |
| G0, 1.5 | 3 [3, 3] | 19 [19, 19] | 32 [31, 32] | 43 [42, 43] |
| G0, 2.5 | 3 [3, 3] | 19 [19, 19] | 31 [31, 31] | 42 [41, 42] |
| G2, 1.5 | 2 [2, 2] | 7 [7, 8] | 13 [12, 14] | 20 [19, 22] |

- **Figure.** `results/fig_wpt2_tsafe.png` (`figures/fig_wpt_tsafe.m` on
  `results/wpt2_summary.mat`) shows T_safe(50 m) against σ_u.
  - G1 falls from 41 to 14 s.
  - G0 falls from 64 s and then levels off at about 42 s for σ_u ≥ 1 m/s.
  - G2 equals G1 at 1.5 m/s.
- **Comparison with WP-T.** The values are within a few seconds of WP-T's.

### False confidence

This is the share of seeds whose true error leaves the corridor while the rule says
continue, with its CP 95 % interval.

| cell | w = 5 m | w = 15 m | w = 30 m | w = 50 m |
|---|---|---|---|---|
| G1, 0.5 | 1.0 % [0.1, 3.6] | 1.0 % [0.1, 3.6] | 3.0 % [1.1, 6.4] | 3.5 % [1.4, 7.1] |
| G1, 1.0 | 1.5 % [0.3, 4.3] | 1.0 % [0.1, 3.6] | 0.5 % [0.0, 2.8] | 3.5 % [1.4, 7.1] |
| G1, 1.5 | 1.0 % [0.1, 3.6] | 1.0 % [0.1, 3.6] | 0.5 % [0.0, 2.8] | 1.5 % [0.3, 4.3] |
| G1, 2.5 | 1.0 % [0.1, 3.6] | 1.0 % [0.1, 3.6] | 0.5 % [0.0, 2.8] | 0.0 % [0.0, 1.8] |
| G0, 0.5 | 1.5 % [0.3, 4.3] | 0.5 % [0.0, 2.8] | 2.0 % [0.5, 5.0] | 2.5 % [0.8, 5.7] |
| G0, 1.0 | 1.5 % [0.3, 4.3] | 0.0 % [0.0, 1.8] | 0.5 % [0.0, 2.8] | 3.0 % [1.1, 6.4] |
| G0, 1.5 | 1.5 % [0.3, 4.3] | 0.0 % [0.0, 1.8] | 1.0 % [0.1, 3.6] | 2.0 % [0.5, 5.0] |
| G0, 2.5 | 1.5 % [0.3, 4.3] | 0.0 % [0.0, 1.8] | 0.5 % [0.0, 2.8] | 1.0 % [0.1, 3.6] |
| G2, 1.5 | 1.5 % [0.3, 4.3] | 1.0 % [0.1, 3.6] | 0.5 % [0.0, 2.8] | 1.5 % [0.3, 4.3] |

- At most 3.5 % of seeds in every cell and width.
- At most 1.25 % of continue points (`results/wpt2_summary.md`).
- The error is H1's with FTE = 0 (ASSUMPTION), as in WP-C3 and WP-T.

### H1 against E0 on the fresh seeds

Median error [m] with the 95 % bootstrap CI, and the paired reduction 1 − H1/E0.

| cell | H1 60 s | E0 60 s | 60 s | H1 120 s | E0 120 s | 120 s |
|---|---|---|---|---|---|---|
| G1, 0.5 | 35.2 | 57.0 | +38 % [+29, +46] | 74.8 | 104.6 | +28 % [+22, +38] |
| G1, 1.0 | 65.5 | 86.7 | +24 % [+16, +34] | 149.4 | 203.2 | +26 % [+21, +34] |
| G1, 1.5 | 83.3 | 95.8 | +13 % [+3, +22] | 203.9 | 276.6 | +26 % [+21, +34] |
| G1, 2.5 | 111.2 | 110.5 | −1 % [−15, +8] | 253.5 | 379.9 | +33 % [+23, +41] |
| G0, all σ_u | = E0 | | 0 (A1 = E0) | = E0 | | 0 |
| G2, 1.5 | 84.2 | 71.6 | **−18 % [−31, −4]** | 203.5 | 172.7 | **−18 % [−34, −4]** |

- The G2 result reproduces WP-T's (H1 worse than E0) on new seeds. Part 3 finds the
  cause.

## Part 2: yaw sweeps (H1) against a fixed heading (F) in the GNSS phase

- **Scenarios.** σ_u = 1.5 m/s, 200 paired seeds (10101–10300). The same truth draws
  and the same path; only the heading before t_loss differs.
  - H1: ±180° sweeps at 30 °/s from t_loss − 48 s.
  - F: heading held at ψ₀ through the whole GNSS phase.
  - After t_loss both fly the same alternating sweeps.
- **What E0 includes.**
  - E0 is the in-loop 23-state EKF: it estimates s, c (S_xz, S_yz) and kd, with no
    added tilt noise.
  - It flies the vehicle, so in each scenario it has the same heading profile as A1.
  - WP-T's "H1 against E0" is therefore an estimator comparison on sweep data. It
    contains no yaw effect.

The table gives median error [m] with 95 % CI, the paired med(F) − med(H1) and the
paired 1 − H1/F.

| level | estimator | τ | sweeps (H1) | fixed (F) | F − H1 [m] | 1 − H1/F |
|---|---|---|---|---|---|---|
| G0 | A1 = E0 | 60 s | 39.7 [33.8, 42.8] | 55.8 [49.3, 64.7] | +16.1 [+8.9, +25.7] | **+29 % [+18, +42]** |
| G0 | A1 = E0 | 120 s | 94.3 [86.6, 103.1] | 115.9 [102.0, 128.1] | +21.6 [+8.8, +30.8] | **+19 % [+9, +25]** |
| G1 | A1 | 60 s | 84.5 [76.0, 94.2] | 88.7 [82.6, 96.6] | +4.1 [−4.7, +12.7] | +5 % [−5, +14] |
| G1 | A1 | 120 s | 211.3 [197.8, 231.4] | 254.3 [233.4, 279.6] | +43.0 [+19.5, +66.1] | **+17 % [+8, +24]** |
| G1 | E0 | 60 s | 86.2 [81.1, 104.5] | 105.1 [91.2, 113.9] | +18.9 [−3.4, +28.6] | +18 % [−4, +26] |
| G1 | E0 | 120 s | 268.0 [233.1, 318.9] | 396.5 [374.4, 461.6] | +128.4 [+79.5, +200.6] | **+32 % [+21, +45]** |
| G2 | A1 | 60 s | 84.3 [78.7, 90.0] | 90.9 [81.3, 99.9] | +6.6 [−0.9, +14.7] | +7 % [−1, +15] |
| G2 | A1 | 120 s | 213.7 [189.1, 225.1] | 258.5 [236.7, 283.6] | +44.8 [+25.9, +74.0] | **+17 % [+11, +27]** |
| G2 | E0 | 60 s | 66.3 [56.7, 73.9] | 102.5 [89.3, 113.8] | +36.2 [+21.2, +53.0] | **+35 % [+23, +47]** |
| G2 | E0 | 120 s | 173.7 [154.3, 196.2] | 392.2 [363.8, 421.5] | +218.5 [+186.0, +249.8] | **+56 % [+49, +61]** |

- **Same estimator (A1).** The GNSS-phase sweeps help at 120 s in every level, by
  17–19 % (22–45 m), and help at 60 s only for G0.
- **E0 gains more from the sweeps** than A1 (G1 32 %, G2 56 % at 120 s). With a fixed
  heading E0 is poor (392–397 m at 120 s); with sweeps it improves the most.
- **Same scenario.** The H1–E0 comparisons in Part 1 and WP-T compare estimators on
  sweep data.

## Part 3: why H1 is worse than E0 with thermal gyro drift (G2)

All 8 combinations are at σ_u = 1.5 m/s on the 200 paired seeds. Median error [m] at
60 / 120 s:

| estimator | c states | tilt noise | sweeps in GNSS phase (H1) | fixed heading (F) |
|---|---|---|---|---|
| E0 | on | off | 66.3 / 173.7 | 102.5 / 392.2 |
| A1 | off | on | 84.3 / 213.7 | 90.9 / 258.5 |
| H4a | off | off | 66.2 / 175.0 | 101.1 / 354.7 |
| Ct | on | on | 85.4 / 211.7 | 92.0 / 255.0 |

The comparisons below are against E0 in the same scenario: 1 − med(E0)/med(X), with
the paired 95 % CI.

| comparison | 60 s | 120 s |
|---|---|---|
| gap: A1 in H1 | **+21 % [+12, +33]** | **+19 % [+3, +28]** |
| tilt noise off: H4a in H1 | −0 % [−4, +6] | +1 % [−4, +6] |
| c states on: Ct in H1 | +22 % [+11, +33] | +18 % [+4, +28] |
| sweeps off: A1 in F | −13 % [−32, +2] | −52 % [−67, −38] |

- **By the fixed rule, two single switches remove the gap:**
  - tilt noise off;
  - yaw in the GNSS phase off.
  - Estimating c does not remove it: Ct ≈ A1.
- **Reading: the cause is A1's tilt noise during the GNSS-phase sweeps.**
  - The H1 estimators split by tilt noise, not by c. E0 ≈ H4a (no tilt noise), and
    A1 ≈ Ct (tilt noise).
  - The tilt noise q_c·r² grows with the yaw rate r, so it acts in the GNSS phase only
    when the vehicle sweeps. With a fixed heading it acts only after t_loss, and
    there it helps: A1 is 52 % better than E0 at 120 s.
  - This is an interpretation of the factorial, not a separate test of the mechanism.
- **G1 as context.**
  - In G1 the gap is not significant at 60 s, and at 120 s A1 is better than E0
    (−27 % [−53, −8]). So by the rule there is nothing to attribute.
  - A1 is about the same in G1 and G2 (211 / 214 m at 120 s in H1). What differs is
    E0 and H4a, which are much better in G2 (174 / 175 m) than in G1 (268 / 273 m).
    The G2 estimator's larger gyro-bias random walk (the Phase 2 value) lets the
    no-tilt-noise filters adapt.
  - So "H1 worse than E0 in G2" is mainly E0 improving. The tilt noise then costs A1
    that improvement.

## Choices and caveats

- **No recalibration** (criterion). The four failing cells stay failed.
- **Seed sets.** All cells share the development and fresh seed sets (common random
  numbers), so the cells are not independent. Parts 2 and 3 use development seeds;
  they involve no calibration.
- **Platform.** Octave numbers; MATLAB draws other random numbers.
- **Interruptions.** The container restarted twice during the runs. The runs resumed
  from the saved per-seed files, so no seed was lost or repeated.

## Reproduce

From the repository root (MATLAB R2022b). This needs the WP-T development runs
(`results/wpt_<cell>_dev.mat`, `results/wpc2_H1.mat`).

```
addpath('checks'); add_project_paths; addpath('experiments/wpt2');
wpt2_run_all              % all jobs (resumes), summary, figure
wpt2_run_all('summary')   % results/wpt2_summary.md, .mat, results/fig_wpt2_tsafe.png
results = runtests('tests/test_wpt2.m')
```

- **Octave run time.** About 40 h on 4 processes: about 105 s per run, and 180 s for
  the runs with the diagnosis estimators.
  - Parallel workers call `wpt2_run(job, part, 4)` over `wpt2_jobs`.
- **Tests (Octave 8.4).** `test_wpt2` passes.
