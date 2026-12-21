# L31 diagnosis (Engineering, 2026-12-21): why E2's own bound gives no more safe distance at W 20 than PX4-without-drag

DIAGNOSIS ONLY. No estimator / mission / export / evaluator code, no criterion, no `S7_calib.json` changed; no GitHub flight; no 93xxx or S8 data read.
Tags: **ĐÃ KIỂM CHỨNG** = computed from the files named, command in the last section; **GIẢ THUYẾT** = not tested, method given.
Every "S7" number is **IN-SAMPLE** (600 calibration segments 94001-94600, scales c frozen on the same flights, `S7_calib.json` sha256 f7614391...).
Sources: run 50616642830 tables `s7_features.csv` / `s7_flights.csv` (artifact, not in the repo), `data/s7/s7_segments.csv`, `S7_calib.json` (c W20: e2cm3 1.2, e0cm3 0.9, e0p_def 0.8), `S8_predebate.md` Section 1.

## 0. Short answer (ranked)

The premise "E2's bound is too wide for its error" is mostly **not** what the data show. At the horizon that decides the stop (about 12 s, 60 m) E2's own bound is calibrated on average. What costs distance is that **the true exit distance L20 of E2 is much more spread out, with a lower tail no better than PX4's, and the bound can follow only part of that spread.** Ranking by effect on the PAR (S e2cm3 67.7 m vs e0p_def 67.1 m):

| # | cause | verdict | numbers (Section) |
|---|---|---|---|
| 1 | **H6** true-error spread / lower tail (accuracy, not bound): the 97.5 % safety is set by the shortest L20, and E2's lower tail is shorter than PX4's, worst in strong wind | ĐÃ KIỂM CHỨNG, **dominant** | sd(log L20) 0.53 vs 0.23; q2.5 L20 64 vs 80 m (strong 59 vs 81); blind constant stop S0 61.5 vs 72.0 m (Section 1) |
| 2 | the bound can follow only part of the spread: it already extracts all that the flyer's entry features hold | ĐÃ KIỂM CHỨNG, **information limit** | Spearman(ds, L20) 0.59 / 0.48 / 0.40; CV R^2 of log L20: sig only 0.37, all entry features 0.37 (strong 0.19 vs 0.26); own bound S 66.4 vs best sig-law 69.4 (Section 2) |
| 3 | **H2** the bound is a one-parameter function of the identified gust sigma, with a weaker sigma slope than the true error | ĐÃ KIỂM CHỨNG, small fixable part (<= +4.5 %) | ds ~ sig^-0.40 vs L20 ~ sig^-0.59; gust process noise = 45-50 % of lambda_max at 10-30 s (Section 3) |
| 4 | **H3** larger initial position covariance (r95_0 2.09 vs 0.94 m) | ĐÃ KIỂM CHỨNG, **negligible** for S | zeroing P_pos: lambda -12 % at 10 s, -2 % at 20 s (Section 4) |
| 5 | **H1** identified mean-wind random walk q | ĐÃ KIỂM CHỨNG, **refuted at the stop horizon** (matters from 20-30 s on, i.e. for W 50) | Shapley share 0.00-0.03; q to 0: lambda -2 / -8 / -13 / -25 % at 10 / 20 / 30 / 60 s (Section 3) |
| 6 | **H4** v3 known-noise term carried into propagation | ĐÃ KIỂM CHỨNG, **refuted** (not in propagation; fit only) | refit without it: lambda x1.00-1.01 on 4 flights (Section 4) |
| 7 | **H5** stop-rule geometry | ĐÃ KIỂM CHỨNG, **no defect, no flyer difference in the rule**; the P shapes differ | PX4 ellipse lam1/lam2 2.3-7.6, E2 1.3-1.8 (Section 4) |

Fixable vs physical: **mostly a limit** (rows 1-2, GIẢ THUYẾT for the part not testable with the logged features), **a small fixable modelling mismatch** (row 3, ceiling about +3 m = +4.5 % S, not enough alone to turn a PAR safely into a WIN), **one open accuracy question** (why E2's lower tail in strong wind is shorter than PX4's: Section 6, ticket proposal). **No bug found; L31 is not opened.**

## 1. Where the safe distance is lost (S7, W 20, frozen c, IN-SAMPLE; `d02`, `d07`)

- Median stop distance over true limit, ds / L20: e2cm3 0.461, e0cm3 0.553, e0p_def 0.545 (as `S8_predebate.md`). The median is the wrong target: the lost count (about 2.5 %) is decided at the **lower tail** of L20.
- True exit distance L20 [m] (all classes): e2cm3 mean 177, q2.5 64, q10 85, median 138, q90 314; e0p_def mean 128, q2.5 80, q10 92, median 128, q90 165. By class q2.5 (E2 / PX4): light 74 / 75, moderate 67 / 85, **strong 59 / 81**; strong mean 125 / 125, median 114 / 122. e0cm3 (law not applied): q2.5 61, median 115, q90 170. **The law raises E2's median by 20 % and q90 by 85 % but the lower tail by only 5 % (61 -> 64 m).**
- Spread: sd(log L20) e2cm3 0.53 (light 0.56, moderate 0.50, strong 0.39), e0cm3 0.33, e0p_def 0.23. The own stop distance varies much less (sd(log ds) e2cm3 0.25, e0p_def 0.04): PX4's bound is nearly a constant distance (ds ~ 69 m in every class) and its L20 is narrow, so a constant works.
- Information value of the own bound = S_actual - S0, S0 = best segment-blind constant stop distance with the same lost budget a: **e2cm3 S 67.7, S0 61.5 (d0 63 m), gain +6.2 m (+10 %); e0p_def S 67.1, S0 72.0 (d0 74 m), gain -4.9 m (-7 %); e0cm3 61.9 / 58.4 (+3.5 m); vb2 63.1 / 66.3; iaer1002 63.1 / 66.2.** E2 loses 10.5 m to PX4 on the blind baseline (the lower tail) and wins 11.1 m back with its bound: net PAR.
- Strong wind: pooled frozen c, lost / mean S per class (light, moderate, strong): e2cm3 6 / 3 / 6 and 80.4 / 68.1 / 54.6 m; e0p_def 3 / 2 / 11 and 67.6 / 68.4 / 65.3 m. 7 of e0p_def's 11 strong losses and 3 of e2cm3's 6 are non-entries (entered 193 / 200 and 197 / 200), counted lost at every c; a per-class equal-safety comparison is therefore not clean (PX4 cannot reach 5 lost in strong at any c <= 4) and is not reported.

## 2. How informative the bound is, and the ceiling (`d09`, `d10`, `d11`)

- Spearman(ds at frozen c, L20): e2cm3 0.59 all (light 0.59, moderate 0.48, strong 0.40); e0cm3 0.25; e0p_def 0.06; vb2 / iaer1002 0.07.
- Day-grouped 5-fold CV R^2 of log L20 from features the flyer knows at the entry (ridge; light / moderate / strong / all): law sigma only 0.30 / 0.27 / 0.19 / 0.37; law (sig, T, q, sn) 0.28 / 0.26 / 0.21 / 0.37; + wind (wh_h, cal_wal, cal_wcr) 0.29 / 0.24 / 0.22 / 0.36; + calibration and gust-statistic columns (cal_sg, cal_rm, gq, gtau) 0.27 / 0.23 / 0.26 / 0.37. **Adding every logged entry feature adds nothing; 70-81 % of the in-class variance of log L20 is not predicted by any of them.**
- Cross-fitted safe distance (day-grouped 5-fold x 20 partitions, c or k chosen on 4/5 of the days at a 2.5 % lost budget, judged on the rest; W 20): **own bound 66.4 m; best log-linear stop from sigma alone 69.4 m (+3.0 m, +4.5 %); from sigma, T, wh_h 68.9 m; constant 60.6 m.** So a better *mapping* of the same features is worth at most about +4.5 % S (GIẢ THUYẾT as a ceiling for any bound built on these features; unlogged states are not covered).
- Time-resolved (Octave, 4 E2 flights; Section 5): at the same own r95 the true error differs by up to 8x (strong 92754 vs 92756 at 20 s: r95 15.0 vs 19.2 m, error 1.0 vs 8.3 m). The error is quiet for 20-25 s and then shows excursions of 5-10 m within a few seconds (92754: 2.1 -> 8.2 -> 1.5 m at 25 / 30 / 35 s); a Gaussian bound that must cover the excursions is wide during the quiet period. I tested the obvious cause, wind lulls (low tilt): Spearman(error, -tilt) 0.13 (92754) and -0.01 (92756) over 10-90 s: **not supported**; the cause of the excursions is unknown (chưa kiểm).

## 3. What drives the bound (H1, H2) (`d05`, `d06`, `d13`)

- Median own r95 [m] at true distance flown d since the entry (interpolated from ds20_c / ds50_c, floor 2.5 m): d = 30 / 60 / 90 / 120 m: E2 light 2.7 / 5.7 / 9.6 / 13.9, moderate 2.9 / 7.0 / 12.3 / 18.1, strong 3.4 / 9.2 / 17.2 / 26.9; e0p_def 2.8 / 9.2 / 22.1 / 41.9 in every class; e0cm3 3.2-3.5 / 9.3-10.0 / 19.4-20.1 / 30-31. E2's bound is the tighter one beyond 45 m and follows the wind class; PX4's does not.
- Population regression of log r95(d) on log(law_sig, law_T, law_q), R^2 and Shapley share (all classes): r95(60 m) R^2 0.79 (sig 0.73, T 0.04, q 0.01); r95(90 m) 0.84 (0.76, 0.07, 0.01); strong class r95(60) 0.40 (0.30, 0.09, 0.01). Spearman(ds, law_sig) -0.91 (light -0.90, moderate -0.87, strong -0.62). **The bound is essentially a function of sigma (H2 confirmed as the driver); q is irrelevant at 60-90 m (H1 refuted at the stop horizon).**
- Slopes of log ds and log L20 on log sigma (OLS, per class light / moderate / strong / all): ds -0.39 / -0.38 / -0.38 / -0.40 (R^2 0.77 / 0.73 / 0.43 / 0.80); true L20 -0.63 / -0.61 / -0.61 / -0.59 (R^2 0.31 / 0.29 / 0.20 / 0.38). **The own stop distance reacts to sigma with about 0.65 of the true sensitivity** (the cross-fit gain of Section 2 is exactly this mismatch). In strong wind sigma explains little of the true error (R^2 0.20) but still half of the bound (0.43).
- Replay (Octave, 4 flights; the flyer's own recorded sensor stream of the final outage through the unchanged `e3x_step_v2`, one term changed; base replay reproduces the logged P to 4 digits on the test flight). lambda_max(variant) / lambda_max(base), mean over flights [min..max] at 10 / 20 / 30 / 60 s after the entry:

| term set to 0 | 10 s | 20 s | 30 s | 60 s |
|---|---|---|---|---|
| all initial P (`i_all`) | 0.41 [0.37..0.46] | 0.51 [0.44..0.64] | 0.58 [0.51..0.67] | 0.60 [0.57..0.65] |
| all process noise (`q_all`) | 0.50 [0.39..0.60] | 0.39 [0.30..0.46] | 0.38 [0.31..0.46] | 0.35 [0.29..0.42] |
| gust process noise sigma_h, sigma_v (`q_sig`) | 0.55 [0.44..0.70] | 0.50 [0.36..0.70] | 0.54 [0.38..0.77] | 0.64 [0.47..0.87] |
| mean-wind random walk q (`q_q`) | 0.98 | 0.92 | 0.87 | 0.75 [0.46..0.93] |
| q_v, acc noise, gyro noise, q_ba, q_beta | >= 0.98 each | >= 0.98 | >= 0.98 | >= 0.98 |
| initial P of wbar (`i_wbar`) | 1.06 | 0.93 | 0.87 | 0.79 |

  `i_all + q_all` = 0.91 / 0.90 / 0.95 / 0.96, so initial P and process noise add up about linearly: at 10 s lambda is about 59 % initial P, 41 % noise; at 60 s 40 % / 60 %. Inside the noise the **gust process noise is the one term that matters** (45-50 % of lambda at 10-30 s). No single initial block explains the initial part (p, v, ba, bg each <= 12 %; th, wg, kd raise lambda when zeroed because of their correlations): it is a joint wind / attitude / bias / drag-scale structure (GIẢ THUYẾT; not decomposed further).
- `nom` (law not applied: build sigma 1.5, T 16.5, q 0.01 in the same outage) makes lambda x1.8 / 3.1 / 4.1 / 4.6 (min 1.3, max 13 at 60 s): this is what applying the law does to the bound, and why e2cm3 has more safe distance than e0cm3 (S 67.7 vs 61.9).

## 4. H3, H4, H5 and calibration

- **H3** (`d07`, replay): first-sample r95_0 median e2cm3 2.09 m, e0cm3 2.10, e0p_def 0.94 (P_pos sigma 0.86 vs about 0.38 m at the loss): E2 does start wider. But at 10 m flown E2 and PX4 have the same bound (2.6 vs 2.8 m) and zeroing the initial P_pos changes lambda by -12 % at 10 s, -2 % at 20 s, 0 later: <= 3 % of the stop distance. ĐÃ KIỂM CHỨNG, negligible.
- **H4** (code + replay): `e3g_post.m` lines 163-171 use `e2_v3_noise` only to build `E.v3_rw` for `e2_wind_law_v3`; nothing of it enters `em` or the propagation, and the law is frozen from the flyer's own loss on (`if k >= k_loss ... return`). Refitting the final law without the known noise (rw = 0) changes lambda by x1.00-1.01 at every time on 4 flights. Population: e2cm3 and e0cm3 identify the same law (medians sig 0.64 / 0.65, T 7.0 / 7.4, q 0.035 / 0.034). **Refuted.**
- **H5** (`p3n_export_eval.m` lines 18 and 90): the same rule for every flyer, r95 = sqrt(5.991 lambda_max(P_pos)), stop when c r95 >= W/2. The shapes differ: PX4's P_pos ellipse is elongated (lam1 / lam2 2.3 / 4.7 / 7.3 at 10 / 20 / 30 s on 92653; 2.6 / 5.1 / 7.6 on 92754), E2's is round (1.8 / 1.3 / 1.3). The chi2_2 circle on lambda_max over-covers an elongated ellipse by up to sqrt(5.99 / 3.84) = 1.25 in radius, which is of the size of PX4's c = 0.8; no defect, but PX4's raw "own bound" is not comparable to E2's without c. ĐÃ KIỂM CHỨNG (geometry); the c comparison is by design.
- **Calibration** (`d01`, `d04`): continuous c* = (W/2) / r95 at the true exit, quantiles (median / q90 / q97.5, W 20, all): e2cm3 0.43 / 0.80 / 1.10, e0cm3 0.34 / 0.60 / 0.80, e0p_def 0.22 / 0.45 / 0.60, vb2 0.48 / 0.80 / 1.20. A calibrated round Gaussian gives 0.48 / 0.88 / 1.11. NEES at 60 s after the entry (2 DoF): e2cm3 median 1.30 (chi2 1.39), q95 7.9 (5.99), 8.4 % above 5.99 (light 7.5, moderate 5.5, **strong 12.2 %**, q97.5 13.9 vs 7.4); e0p_def median 1.49 but 18.3 % above. E2's bound is therefore calibrated to slightly optimistic in the tail at 60 s, not wide; "wide" appears only in the quiet period before an excursion (Section 2) and in the conditional ratio ds / L20.

## 5. Flights (descriptive, n = 4 + 4; Octave, dev segments)

Segments: no 3D-unflown dev segment is left (S6 / DG / RN_PRE flew 76, DG2 the other 64; `DG2_criteria.md` Section 3), so the DG2 dev segments were used, chosen by the rule "first three light and first three strong by seed in `DG2_dev_segments.csv`" fixed before the first flight (not committed before): purpose **L31 diagnosis**, seeds 92653, 92655 (light), 92754, 92756 (strong); 92657 and 92758 were started and stopped (not finished; Octave wall for one e2cm3 flight 80-105 min on 4 cores, e0p_def 13 min). e0cm3 not flown (its role is played by the `nom` replay and by the S7 table). Final pass shortened for the e0p_def flights only (150 s; no effect before the entry). Truth read only after the flight (error from the flight log).

e2cm3 (law sig / T / q at the entry; r95 / true error [m] at 10 / 20 / 30 / 60 s after the entry; NEES 2 DoF):

| seed (class) | law | r95 | error | NEES |
|---|---|---|---|---|
| 92653 (light) | 0.92 / 14.2 / 0.041 | 7.6 / 19.2 / 32.9 / 76.8 | 4.6 / 6.5 / 4.8 / 7.5 | 2.37 / 0.76 / 0.14 / 0.06 |
| 92655 (light) | 0.27 / 3.7 / 0.024 | 4.5 / 9.3 / 13.7 / 28.6 | 0.7 / 3.4 / 7.7 / 28.6 | 0.16 / 0.90 / 2.01 / 6.26 |
| 92754 (strong) | 0.67 / 1.9 / 0.077 | 6.2 / 15.0 / 24.3 / 60.5 | 0.8 / 1.0 / 8.2 / 9.8 | 0.13 / 0.03 / 0.87 / 0.16 |
| 92756 (strong) | 0.75 / 13.7 / 0.043 | 7.6 / 19.2 / 31.5 / 71.5 | 4.0 / 8.3 / 7.8 / 41.1 | 1.72 / 1.20 / 0.44 / 2.35 |

e0p_def, same times: 92653 r95 7.7 / 30.8 / 75.3 / 186 error 6.0 / 24.3 / 72.6 / 98; 92655 r95 7.6 / 30.5 / 74.3 / 241 error 1.8 / 7.0 / 20.0 / 147; 92754 r95 8.7 / 32.8 / 76.9 / 174 error 6.0 / 10.1 / 58.0 / 80; 92756 r95 7.9 / 31.3 / 76.0 / 261 error 8.9 / 13.4 / 16.1 / 78 (92756 starts with an error of 7.9 m at 5 s against r95 2.7 m, NEES 68: not explained). PX4's r95 is the same 30-33 m at 20 s in all four flights; E2's changes (9-19 m) but with little relation to its error. In all four flights E2's error at 20 s is smaller than PX4's (6.5 vs 24.3, 3.4 vs 7.0, 1.0 vs 10.1, 8.3 vs 13.4 m). Four flights are an illustration, not evidence for any rate.

## 6. Fixable or physical, and the E2 v4 proposal (no implementation)

Physical / information limit (rows 1-2): the lower tail of the true error and the unpredictable 70-81 % of its variance are properties of the wind after the entry and of what the entry features carry. Not removable by any bound built on the logged features (ceiling +4.5 % S, Section 2).
Fixable, small (row 3): the sigma sensitivity of the bound (0.40 vs 0.59). Open, possibly fixable and larger: the **accuracy** of E2 in the lower tail (strong q2.5 59 m vs PX4 81 m): the cause is unknown.

Proposal, three independent tickets, each behind a new flag whose absence leaves every existing flyer bit-identical (test REF as `test_e3g_v3`):
1. **v4a sigma exponent (modelling, expected +2 to +4 % S, GIẢ THUYẾT: the cross-fit ceiling +4.5 % assumes the stop law, a filter change also moves the error).** `estimator/e3g_post.m` at the law application (lines 184-186): `em.sig_h = g.v4_sigref * (law.sig / g.v4_sigref)^g.v4_sigexp`, flag `g.e2_v4a` (default absent = false), `v4_sigexp` fixed BEFORE any flight from the sigma slopes of Section 3 on dev data only (target: ds slope -0.59 from -0.40 means lambda ~ sig^1.5 instead of ^1.0; with the gust-Q share of about 0.5 at 10-30 s, Q ~ sig^3: `v4_sigexp` about 1.5; GIẢ THUYẾT, to be checked offline by replay, which needs truth logging added to the shadow, see 3). `v4_sigref` = the build value. Needs: planted test, offline replay on the recorded outages (the `diag_l31_replay` tool), then a dev flight set, then S7 re-flight (c changes). Risk: E2's accuracy may fall (the filter's gust model is also its wind estimator): judge by L20 mean and lost count, not by S alone.
2. **v4b stop-side regime scale (not an E2 change)**: c as a function of law sigma. DG2 already found that a learned regime scale adds nothing on 64 segments (placebo equal); Section 2's cross-fit says the most it could add is +4.5 %. Not recommended before v4a is judged.
3. **v4c accuracy diagnosis of the lower tail (diagnosis ticket, no estimator change)**: extend the recording shadow (`analysis/diag_l31/shadow/p3n_flyer_step.m`) to also store the truth state at each step of the final outage, replay the shortest-L20 decile of S7-like dev segments (E2 strong q2.5 59 m) and split the true position error into the contributions of the state errors (attitude, accelerometer bias, drag scale, mean wind, gust) with the linearised error model; decides whether the lower tail is a filter inconsistency (fixable) or the wind (limit). Expected effect: none on S by itself; it is the only route to the large gain (a lower tail like PX4's, q2.5 80 m, would give a blind constant 72 m and, with E2's +10 % bound gain, about 79 m: GIẢ THUYẾT, S0 arithmetic of Section 1).
4. **W 50**: q matters there (lambda -25 % at 60 s without it, Section 3); any change of the q mapping belongs to a separate W 50 ticket.

Decision for the director (not taken here): whether to pursue v4a before S8 (it needs new S7-class flights, the frozen S7 stays frozen) or to take the PAR at W 20 as the honest answer (`S8_predebate.md` A1).

## 7. Bugs, limits, ledger

- **Bugs: none found** (no L31). The e0p_def 92756 start error (7.9 m at 5 s, NEES 68) is an observation to follow up, not a defect established.
- Limits: 4 + 4 flights; the replay variants change one term at a time (interactions exist: the sum of single-block knockouts is not the joint effect); true error in the replay columns is the recorded flight's, not recomputed for the variant; CV R^2 is for log-linear ridge models on the exported features only; the first e2cm3 flight ran with a recording shadow of `p3n_flyer_step` (verified bit-identical in outputs: base replay equals the logged P to 4 digits on the test flight; the flight outputs themselves were not compared with an unshadowed Octave flight: chưa kiểm).
- Seed ledger: dev seeds 92653, 92655, 92754, 92756 flown in 3D by e2cm3 and e0p_def for L31 (they are also DG2 segments); 92657 and 92758 started, not finished. No 93xxx, 94xxx flight, no S8 file.
- Reproduce (scripts in `analysis/diag_l31/`; Python needs `L31_REPO`, `L31_FEATURES_DIR`; Octave from the repo root after `sh analysis/diag_l31/shadow/make_orig.sh`): tables `python3 analysis/diag_l31/py/d01_cstar.py` then `d03`, `d02`, `d04`-`d11`; flights `octave-cli --eval "diag_l31_run(92754,'e2cm3',outdir)"` (e0p_def: add `,150`), replay `diag_l31_replay(file, 90, csv)`, then `d12_flight_series.py`, `d13_replay_agg.py`. The scripts were run from the scratchpad; the committed copies differ only in path handling.
