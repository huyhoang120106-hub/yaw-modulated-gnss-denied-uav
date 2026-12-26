# CF criteria: a drag calibration that is right, and that knows when it is not

Written 2026-12-02, before any CF data exist. The user: "kiểu đặt 1 mức cố định để thuật toán của mình thắng thì nó chưa có tính thuyết phục, so với tất cả đều ước lượng và bay thắng ổn hơn chứ"; "mô phỏng ko cần rút gọn làm đầy đủ mà triển khai".

## Why (full simulation only)

- **RN pilot, new base (`RN_criteria.md`), 4 strong segments.**
  - e2c (its own claim) and e2k1 (a set 1 %) tie on 3; e2c is ahead on 92758 (1130 vs 835 m).
  - On 92757 the whole-series calibration lands at 0.6–0.7× the true drag. e2c claims 37–68 % and flies 91 m (NEES60 5.25); e2k1 flies 991 m.
  - Time series: e2k1's wind estimate is 5.7 m/s off, and that offset compensates the wrong drag, so its velocity stays right. e2c, with its large claim, does not absorb it; its velocity drifts 2 → 4.6 m/s in 10–40 s while it claims 1–2.4 m/s.
- **YC, 150 dev segments (old base, `dc_drag_e2c.csv`).**
  - In strong wind, 32 % of the calibrations are off by more than 15 % and 14 % by more than 30 %.
  - The claim does not track the error (correlation −0.10 in strong wind). The 11 calibrations off by more than 30 % claim a median 4.6 %, some 2 %.
- **Which path carries the damage** (full simulation, 92757, e2c with the diagnosis switch `dbg_kdpath`; Octave, 2026-12-02):

  | run | L\*100 / L\*200 [m] | NEES60 | wind error at entry [m/s] |
  |---|---|---|---|
  | e2k1 (set 1 %) | 589 / 991 | 0.50 | −1.27 / 5.66 |
  | e2c (own 37–68 %) | 73 / 91 | 5.25 | −0.88 / 1.61 |
  | e2c, drag-scale path cut in the dynamics (`nodyn`) | 107 / 253 | 2.79 | 1.01 / 1.13 |
  | e2c, drag-scale path cut in the accelerometer measurement (`nomeas`) | 314 / 622 | 0.71 | −1.06 / 4.69 |

  - Cutting the measurement path recovers most of the loss, and the wind again absorbs the drag error (4.7 m/s, as e2k1).
  - Hypothesis (not tested): with a large claim, the accelerometer residuals during the GNSS phase are explained as drag-scale noise instead of moving the wind, so the wind does not take up the calibration's error; after the entry the velocity, still driven by the wrong drag, drifts.
  - This is a diagnosis switch, not a method: cutting the path ignores a real uncertainty. Making the calibration right (this stage) removes the cause; how the filter should carry a large drag uncertainty is a separate question if CF leaves large claims.
- So "ours estimates everything" can only win if the calibration is right more often AND its claim covers its error.

## Data (step 1, the user's MATLAB)

- `env_matlab_run('cf')`: RN's cells for e2c and e2k1 (the YC mission, PX4's drag noise, the current code), on S3's 150 dev segments. 300 flights, about 4.5 h.
- Prefix `rn_`: these are RN's own flights, so RN does not fly them again.
- Each e2c file now logs the calibration's full input (`S.env.e1cal.dat`: U, P, A, W, Tc, sa, law).
- `env_matlab_run('summarycf')` → `results/env/cf_dump.mat` (`cf_export`).

## Variants (step 2: re-fits of the same function on that data, `cf_refit`)

All are options of `e1g_dragfit_sm`, off by default (`e1g_params`); `tests/test_e1g_dragfit_sm_cf.m`.

| id | option | what it changes |
|---|---|---|
| V0 | none | the fit as flown |
| V1 | `sm_starts = [0.5 1 2]` | three drag starts, the lowest cost kept |
| V2 | `sm_sig_ls = true` | the claim floored at the fit's least-squares standard error |
| V3 | `sm_prof` = 0.4 … 2.5 (13 points) | profile likelihood over a common drag scale: restart at its minimum; the claim floored at the 95 % interval's half-width / 1.96; an interval reaching the grid's end gives an infinite claim |
| V4 | V1 + V2 | |
| V5 | V1 + V3 | |

Logged only: V0 with 100 iterations (whether the off fits are unconverged rather than degenerate).

## Measures, per class (light / moderate / strong)

- error e = the larger axis |calibrated / true − 1| of the effective drag at 5 m/s (as DC); also 8 m/s, logged;
- claim s = the larger axis sig_rel;
- coverage = share of segments with e ≤ 2 s.

## Rules (fixed now)

A variant **PASSES** if all hold:

| rule | condition |
|---|---|
| **C-acc** | strong wind: share with e > 15 % ≤ half of V0's, and ≤ 0.15 |
| **C-keep** | no class's median e worse than V0's by more than 0.02 |
| **C-honest** | coverage ≥ 0.90 in every class |
| **C-useful** | strong wind: median s ≤ 0.10 |

- **Choice:** among the passing variants, the smallest strong-wind median e; on a tie within 0.01, the simpler (V2 < V1 < V3 < V4 < V5).
- **None passes:** STOP, hypotheses only, to the user.
- **The claim alone passes** (a variant passes C-honest and C-useful but not C-acc): reported; it does not go on. It would make the filter honest without making it farther.

## Then (step 3, its own pilot before RN)

- The chosen variant becomes flyer `e2cx` (and `e2bcx` with BR).
- Full-simulation pilot in Octave on the four RN pilot segments.
- Then RN with e2cx / e2bcx as the candidates, under RN's rules (revision 3 of `RN_criteria.md`, written before that run).

## Revision 1 (2026-12-02, after the two-segment test of the tools, before the MATLAB data)

**What the test showed (full simulation, the real function on the flights' own calibration data):**
- `cf_refit` reproduces the flown calibration exactly (92757: 0.683 / 0.605).
- **No variant changes 92757:** V1–V5 and 100 iterations all give 0.683 / 0.605. The fit is converged at a real minimum; the optimizer is not the cause.
- **Oracle diagnosis** (truth from the pilot's debug log, never in the method): the same data fitted by plain least squares with the **true wind** give 0.991 / 0.992 at 5 m/s and the true offset (−0.69 / 0.22 against −0.71 / 0.17). The fit's own mean wind is 17.9 m/s against a true 13.1. **The accelerometer data and the drag model are right; the wind is wrong.**
- **Cause (physics):** during the figure-eight the drone's own ground speed is small (median 2.8 m/s, 95 % 7.2) against the wind (13 m/s), so the air velocity is nearly the wind. "Stronger wind, weaker drag" (w → αw, drag → drag / α²) then fits as well as the truth. Heading changes do not break this; only the drone's own speed does.

**So:** V1–V5 cannot meet C-acc in strong wind. The calibration needs data where the drone's own speed is comparable to the wind.

**Added before any flight: F1, the figure-eight's half width as a series** (the user: a series of values, not one).
- Half width 20 m (as flown), 40 m, 60 m; e2c on 92757 (strong) and 92651 (light); Octave, full simulation; set `cfamp<width>`. Diagnosis on 2 segments.
- Logged: the calibration's ground-speed median / 95 %, calibrated / true drag, the claim, L\*100 / L\*200, NEES60, whether the controller stays feasible (`infeasible`).
- No decision from 2 segments. If a wider figure-eight fixes 92757 without hurting 92651, it becomes a mission variant in the MATLAB CF data run, written into this file as revision 2 before that run.

**F1 result (Octave, full simulation, e2c; 2 segments):**

| segment | half width | ground speed median / 95 % [m/s] | calibrated / true drag (5 m/s) | claim | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|
| 92757 strong | 20 | 2.8 / 7.2 | 0.68 / 0.61 | 0.37 / 0.68 | 73 / 91 | 5.25 |
| 92757 strong | 40 | 5.2 / 13.7 | 0.94 / 0.92 | 0.07 / 0.07 | 115 / 241 | 5.69 |
| 92757 strong | 60 | 6.5 / 19.3 | 0.99 / 0.88 | 0.04 / 0.08 | 128 / 297 | 4.11 |
| 92651 light | 20 | 2.7 / 7.8 | 0.88 / 0.87 | 0.06 / 0.07 | 563 / 812 | 0.68 |
| 92651 light | 40 | 5.1 / 14.2 | 0.93 / 0.95 | 0.03 / 0.03 | 794 / 1125 | 0.30 |
| 92651 light | 60 | 7.4 / 15.4 | 0.97 / 1.01 | 0.05 / 0.02 | 755 / 953 | 0.11 |

- The controller stayed feasible in all six.
- A faster figure-eight fixes the calibration on 92757 (35 % → 1–12 %) and shrinks the claim (≤ 8 %), and helps 92651.
- But 92757's L\*200 only rises 91 → 297 m, against e2k1's 991 m at width 20, and NEES60 stays 4–5.7: **a second defect, in how the filter uses the claim.**

**F2, before flying (diagnosis, Octave, width 60):**
- e2k1 on 92757: does a 1 % claim fly far once the drag is right?
- e2c with `dbg_kdpath` 'nomeas' on 92757: is it still the measurement path?
- e2c on 92754 and 92758: does the wider figure-eight hurt the segments that were fine?

## Revision 2 (2026-12-02, before any flight of it): method 2, the flyer sizes its own figure-eight

The user chose "cách 2": the drone estimates and chooses the loop size itself.

- **Rule** (`f8_adapt` in `wpn_simulate`; cells `s3_cells('cfa')`):
  - The first loop is YC's (half width 20 m).
  - After each loop the flyer runs its own drag calibration on its data so far (`e1g_dragfit_sm`, its own estimates only) and reads its claim s_n (the larger axis sig_rel).
  - **It widens the next loop (× 1.5, at most 60 m) only while the wider loop adds more than data:** s_n < s_(n−1) · √(N_(n−1) / N_n), the fall that more samples alone would give. No threshold of ours.
  - It stops widening at a claim at the floor, a failed fit or 60 m. The loops end when it stops widening and the settling rule holds, or at 5 loops.
- **Limits that are set:** 1.5 (NUMERIC, the step), 60 m (CHECK, the widest flown feasible in F1), 5 loops (NUMERIC). Each is reported; 60 m is a safety cap, not a tuned value.
- Logged per flight: `e1cal.dat.f8` = [half width; claim; samples] per loop.
- **Test before the MATLAB run:** e2c with method 2 on 92757, 92651, 92754, 92758 (Octave, full simulation). Logged: the loop sizes chosen, calibrated / true drag, claim, L\*, NEES60, feasibility. Mechanics and a first look only; the judged comparison is the MATLAB CF run (revision 3, written after F2's diagnosis).

## F2 result (Octave, full simulation; diagnosis, 2026-12-02)

| segment | flyer | half width | calibrated / true drag (5 m/s) | claim | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|
| 92757 | e2c | 20 | 0.68 / 0.61 | 0.37 / 0.68 | 73 / 91 | 5.25 |
| 92757 | e2c | 60 | 0.99 / 0.88 | 0.04 / 0.08 | 128 / 297 | 4.11 |
| 92757 | e2c, `nomeas` | 60 | 0.99 / 0.92 | 0.04 / 0.05 | 366 / 600 | 1.06 |
| 92757 | e2k1 (set 1 %) | 20 | 0.68 / 0.61 | 0.01 | 589 / 991 | 0.50 |
| 92757 | e2k1 (set 1 %) | 60 | 0.99 / 0.88 | 0.01 | 574 / 916 | 0.55 |
| 92754 | e2c | 20 | 1.08 / 1.32 | 0.02 / 0.02 | 321 / 674 | 2.03 |
| 92754 | e2c | 60 | 1.07 / 1.10 | 0.07 / 0.10 | 207 / 334 | 9.17 |
| 92754 | e2k1 | 20 | 1.08 / 1.32 | 0.01 | 348 / 708 | 1.77 |
| 92758 | e2c | 20 | 0.90 / 1.02 | 0.03 / 0.02 | 595 / 1130 | 0.18 |
| 92758 | e2c | 60 | 1.01 / 1.02 | 0.02 / 0.02 | 472 / 1152 | 0.28 |
| 92758 | e2k1 | 20 | 0.90 / 1.02 | 0.01 | 456 / 835 | 0.22 |

- **The claim itself hurts, whatever the drag error.** Where e2c claims ≥ about 4 % it flies short and is over-confident (92754 at width 60: drag better than at 20, claim 7–10 %, L\*200 674 → 334, NEES60 9.2), although its drag error is inside the claim. Where it claims about 2 % it ties or beats the set 1 % (92758: 1152 vs 835).
- Cutting the drag scale's measurement path restores honesty (NEES60 1.06) and much of the distance (600 m) at the same calibration.
- So the second defect is in the filter's formulation of the drag-scale uncertainty, not in the calibration. A right calibration is necessary (F1) but not enough.
- Hypotheses (not tested):
  - **H-form:** the drag force enters twice, in the dynamics (v̇ = g·tilt + kd·D(v_air)/m) and in the accelerometer measurement (acc = kd·D(v_air)/m + b), as two uses of one quantity. A consider uncertainty on kd then adds velocity uncertainty through the dynamics that the filter can only cancel through a cross-covariance built at 200 Hz, and a small mismatch is amplified. The strapdown form (accelerometer as the dynamics input, drag only as the air-velocity measurement) uses the measured force once.
  - **H-lin:** linearisation at large air speed (13–20 m/s in strong wind) with the kd product.

## Method 2 test result (Octave, full simulation, e2c, set `cfa`, 2026-12-02)

| segment | half widths chosen [m] | claim after each loop | calibrated / true drag (5 m/s) | final claim | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|---|
| 92757 strong | 20 30 30 45 45 | 0.28 0.24 0.11 0.13 0.057 | 1.00 / 1.20 | 0.06 / 0.02 | 147 / 277 | 3.12 |
| 92651 light | 20 30 30 30 30 | 0.026 0.026 0.020 0.051 0.038 | 0.92 / 0.93 | 0.02 / 0.04 | 671 / 1074 | 0.84 |
| 92754 strong | 20 20 20 20 20 | 0.02 0.11 0.02 0.11 0.052 | 1.06 / 1.31 | 0.02 / 0.02 | 573 / 725 | 0.05 |
| 92758 strong | 20 30 30 30 | 0.049 0.050 0.051 0.046 | 0.95 / 0.91 | 0.03 / 0.04 | 702 / 1012 | 0.21 |

- **The mechanics work:** loops resized, flights complete, per-loop log.
- **The decision signal does not.** The two-half claim jumps between loops (92754: 0.02 → 0.11 → 0.02 → 0.11), so 92754 never widens and ends 31 % off claiming 2 %, and 92757 stops at 45 m with y 20 % off.
- **Next (the user's proposal, `decisions.md` 2026-12-02):** drive the loop size by the fit's Fisher information (the least-squares covariance of the drag coefficients, `sm_sig_ls`), predicted for the candidate widths from the current estimate. Written as revision 3 before it flies.

## Fisher check on the method-2 flights (re-fits of the real data after each loop, 2026-12-02)

Fisher (least-squares) relative standard error `sig_ls` against the true error, loop by loop:

| segment, loop (half width) | calibrated / true drag (5 m/s) | two-half claim | Fisher sig_ls |
|---|---|---|---|
| 92757, 5 (45 m) | 1.01 / 1.20 | 0.06 / 0.02 | 0.018 / 0.022 |
| 92754, 1 (20 m) | 1.02 / 1.33 | 0.11 / 0.15 | 0.066 / 0.071 |
| 92754, 5 (20 m) | 1.07 / 1.31 | 0.02 / 0.02 | 0.034 / 0.037 |
| 92758, 4 (30 m) | 0.95 / 0.91 | 0.04 / 0.04 | 0.041 / 0.062 |
| 92651, 5 (30 m) | 0.92 / 0.93 | 0.02 / 0.04 | 0.014 / 0.017 |

- Fisher is smoother than the two-half claim (it falls loop by loop), but it **also misses the large errors**: 92754 ends 31 % off at 3.7 %, 92757 20 % off at 2.2 %.
- So the calibration error is a **bias**, not a lack of information: no variance (two-half, Fisher, profile) can see it.
- With the true wind the same data give 0.99× (revision 1), so the bias enters through how the fit models the time-varying wind (blocks of 2 s held by E2's law).
- **Fisher alone cannot size the loops** on these segments. Next, offline on the dumps, before any rule:
  - a fit with fewer wind degrees of freedom (one mean wind per loop, gusts as noise);
  - a wind smoothness taken from the law at the fit's own time scale.

## Wind-block series (re-fits of the real data, 2026-12-02) and revision 3 (before the MATLAB data)

Calibrated / true drag at 5 m/s (x / y), the same fit with the wind held in blocks of the given length:

| flight | 2 s (as flown) | 5 s | 15 s | 45 s | one wind for the window |
|---|---|---|---|---|---|
| 92757 strong, 20 m loops | 0.68 / 0.61 | 0.73 / 0.48 | 0.73 / 0.56 | 0.98 / 1.07 | 0.99 / 1.13 |
| 92757 strong, method 2 | 1.00 / 1.20 | 0.93 / 0.72 | 1.02 / 1.15 | 1.00 / 0.88 | 0.98 / 0.89 |
| 92754 strong, method 2 (20 m) | 1.06 / 1.31 | 0.98 / 0.90 | 1.03 / 1.00 | 1.23 / 1.52 | 0.99 / 1.06 |
| 92758 strong, method 2 | 0.95 / 0.91 | 0.96 / 0.96 | 1.01 / 1.15 | 0.98 / 0.99 | 1.00 / 0.99 |
| 92651 light, method 2 | 0.92 / 0.93 | 0.91 / 0.92 | 0.91 / 0.93 | 0.93 / 0.95 | 0.89 / 0.94 |
| 92651 light, 20 m loops | 0.88 / 0.87 | 0.89 / 0.89 | 0.92 / 0.92 | 0.92 / 0.91 | 0.90 / 0.88 |

- One wind for the window (the usual flight-test assumption; the user's choice "coi gió giật làm nhiễu"): largest axis error 1–13 %, against 8–39 % with 2 s blocks. It even fixes the 20 m loops in strong wind (92757: 0.68 / 0.61 → 0.99 / 1.13).
- **So the calibration's large errors came mostly from the wind's freedom in the fit**, not from the loop size.
- Left: a steady ≈ 10 % low drag in light wind (92651) under every wind model (a separate bias, open); intermediate block lengths are erratic (45 s on 92754: 1.23 / 1.52).

**Revision 3 (written before the MATLAB CF data):**
- Variants added:
  - **V7**: one wind for the window, claim as before.
  - **V6**: one wind, and the claim floored at the Fisher (least-squares) error inflated for the residuals' autocorrelation. The gusts held as noise last several fixes; per axis × √((1 + r1) / (1 − r1)), r1 the residuals' lag-1 autocorrelation, capped at 0.99. Options `sm_sig_ls`, `sm_sig_ac` (off by default).
- Choice order (simpler first): V7, V6, V2, V1, V3, V4, V5. The rules C-acc, C-keep, C-honest and C-useful are unchanged.
- Method 2 (loop sizing) is kept out of the MATLAB CF data run. With one wind the loop size matters less; it returns, with a Fisher rule on V6's claim, only if V6 / V7 fail C-acc in strong wind.

## The light-wind bias (92651; oracle from the debug log, diagnosis, 2026-12-02)

Calibrated / true drag at 5 m/s (x / y), the same data:

| fit | wind used | result |
|---|---|---|
| least squares, form M | the true wind, time-varying | 0.997 / 0.999 |
| least squares, form M | the true MEAN wind, held constant | 0.995 / 0.961 |
| V7 (one wind, estimated) | its own estimate −1.30 / −6.88 m/s (true mean −1.13 / −6.36) | 0.90 / 0.88 |

- **The constant-wind assumption is fine:** with the true mean wind held constant the drag comes out right.
- The ≈ 10 % low drag comes from **the estimated mean wind, ≈ 0.5 m/s too strong**. This is the same wind–drag trade-off as in strong wind, smaller.
- **Errors-in-variables (gust noise in the regressor) is rejected:** it predicts only 1–3 % attenuation on these flights (`var(v_obs)` against the law's σ²).
- V6's claim covers it (6.2 / 6.6 % against 11 / 6 %). Reducing it needs more speed diversity in the figure-eight. With V6's claim honest, a Fisher-information loop-size rule is now meaningful (method 2, revision 4 when it is written).

## Result (2026-12-03; the user's MATLAB, 300 flights at 65098f2 / bdf7a2d, `cf_refit.csv`; `experiments/ml/cf_eval.py`)

150 segments (50 per class), every fit converged (`ok` = 1 for all 1350 rows). The calibration is the 20 m figure-eight's.

| variant | class | median e | share e > 15 % | e > 30 % | median claim | coverage (e ≤ 2 s) |
|---|---|---|---|---|---|---|
| V0 (as flown) | light / moderate / strong | 0.036 / 0.118 / 0.214 | 0.00 / 0.34 / 0.58 | 0.00 / 0.10 / 0.30 | 0.020 / 0.054 / 0.078 | 0.72 / 0.52 / 0.60 |
| V7 (one wind) | light / moderate / strong | 0.031 / 0.103 / 0.119 | 0.00 / 0.32 / 0.40 | 0.00 / 0.06 / 0.16 | 0.021 / 0.046 / 0.066 | 0.84 / 0.48 / 0.58 |
| V6 (one wind + Fisher·AC claim) | light / moderate / strong | 0.031 / 0.103 / 0.119 | 0.00 / 0.32 / 0.40 | 0.00 / 0.06 / 0.16 | 0.041 / 0.111 / 0.135 | 0.96 / 0.86 / 0.90 |

V1–V5 and V0 with 100 iterations equal V0 to within 0.004 in every column (`cf_eval.py` output).

| rule | V7 | V6 | V1–V5 |
|---|---|---|---|
| C-acc (strong e > 15 % ≤ 0.15 and ≤ V0's / 2 = 0.29) | FAIL (0.40) | FAIL (0.40) | FAIL (0.58) |
| C-keep | PASS | PASS | PASS |
| C-honest (coverage ≥ 0.90 every class) | FAIL (0.48 moderate) | FAIL (0.86 moderate) | FAIL |
| C-useful (strong median claim ≤ 0.10) | PASS (0.066) | FAIL (0.135) | PASS |

**CF: FAIL — no variant passes. STOPPED, to the user.** No `e2cx`.

- What one wind did: strong-wind median error 0.214 → 0.119 and the share off by more than 30 % 0.30 → 0.16 (the wind-block series' finding holds on 150 segments), but 40 % of strong segments stay more than 15 % off.
- V6's claim nearly covers (0.86 / 0.90 in moderate / strong) but at a median 13.5 % in strong wind, too large to be useful.

Hypotheses (not tested):
- **H-speed:** the remaining error is the wind–drag trade-off of revision 1 (the drone's own speed small against the wind in a 20 m figure-eight); one wind removes the block freedom but not the trade-off of the mean. F1 (2 segments) showed a 60 m figure-eight cutting it; the CF data are all 20 m. Revision 3 kept method 2 / wider loops for exactly this case.
- **H-ac:** V6's autocorrelation inflation under-covers in moderate wind (gust correlation longer than one lag).
- RN's candidates e2cm / e2c60 already fly 60 m loops (V0 calibration); their drag error is not measured by CF. RN's files carry each flight's calibration and the truth drag, so the drag error can be computed from them as
  `cw_eval.m` does, without a new run (corrected 2026-12-03: the RN export itself has no truth-drag column).

## Revision 4 (2026-12-03, after the CF result, before any flight of it): 60 m figure-eight + one wind (`e2cmw`)

The user (2026-12-03): "chọn vòng 60 m … và gió là hằng số", after the literature check (one steady wind over the
calibration manoeuvre is the standard flight-test assumption: Taylor, AIAA AFM 2012, doi 10.2514/6.2012-4410; Cho et
al., IEEE TAES 47(1) 2011, doi 10.1109/TAES.2011.5705663; Hattenberger et al., IMAV 2022, who also report its limit:
gusts during a one-minute square).

- **Flyer `e2cmw`** = e2cm (KM claim, 60 m figure-eight, RN revision 3) with the calibration's wind held as one
  unknown for the window (CF V7; `g.sm_blk = g.sm_blk_one`, NUMERIC 1e4 s, longer than any window). The flight filter
  is unchanged (it still tracks the wind after the loss). Test: `tests/test_e1g_dragfit_sm_onewind.m`.
- **Pilot:** Octave, full simulation, e2cmw on PV's 8 segments (92754 92757 92790 92769 92758 92761 92768 92777), set
  `cw`; 8 flights. Paired with e2cm on the same segments (PV's honest files, identical to e2cm: RN pilot, 92754).
- **Logged** (`experiments/p2/cw_eval.m`): calibrated / true drag at 5 m/s, error e, claim, the calibration's ground
  speed median / 95 %, its duration, the figure-eight footprint (120 m × 60 m for both), the feasibility flag,
  L\*100 / L\*200, NEES60.
- **Rules (fixed now):**
  - **STOP-mechanics** if any e2cmw flight does not complete, does not enter, or is infeasible.
  - **TO-RN** if e2cmw's median e ≤ e2cm's AND its count with e > 0.15 ≤ e2cm's (8 segments). Then e2cmw joins RN
    as a candidate (cells, export, `rn_eval.py`), written as RN revision 4 before the MATLAB run.
  - **STOP-drag** otherwise: hypotheses only, to the user.
  - L\* and NEES60 are logged only (8 segments, one seed each); RN on 150 segments judges distance and honesty.
- e2cm's own numbers at 60 m (dry run of `cw_eval.m` before any e2cmw flight): median e 0.062, e > 0.15 on 1/8
  (92769: 1.19 / 1.33), so the 60 m loop alone already brings most of the gain over the 20 m loops of the CF data.

## Revision 4 result (2026-12-03; Octave, 8 e2cmw flights, set `cw`; `cw_eval.m`)

| seg | drag cal / true 5 m/s, e2cm → e2cmw | e, e2cm → e2cmw | claim | L\*200 [m] | NEES60 |
|---|---|---|---|---|---|
| 92754 | 1.05 / 1.06 → 1.11 / 1.03 | 0.060 → 0.111 | 0.099 → 0.096 | 360 → 357 | 1.42 → 1.63 |
| 92757 | 0.99 / 0.91 → 1.01 / 1.00 | 0.086 → 0.012 | 0.047 → 0.026 | 599 → 921 | 1.05 → 0.76 |
| 92790 | 1.05 / 1.11 → 1.00 / 1.07 | 0.107 → 0.073 | 0.079 → 0.046 | 1509 → 1511 | 0.06 → 0.05 |
| 92769 | 1.19 / 1.33 → 1.21 / 1.38 | 0.331 → 0.377 | 0.066 → 0.029 | 379 → 392 | 6.47 → 6.58 |
| 92758 | 1.03 / 1.00 → 1.02 / 0.99 | 0.026 → 0.019 | 0.066 → 0.042 | 583 → 526 | 0.36 → 0.44 |
| 92761 | 0.99 / 0.99 → 1.09 / 1.02 | 0.008 → 0.089 | 0.020 → 0.020 | 755 → 758 | 1.35 → 1.37 |
| 92768 | 1.03 / 0.94 → 1.06 / 1.00 | 0.064 → 0.055 | 0.020 → 0.021 | 910 → 908 | 0.19 → 0.18 |
| 92777 | 1.05 / 1.03 → 1.20 / 0.85 | 0.048 → 0.197 | 0.059 → 0.020 | 477 → 475 | 2.62 → 2.78 |

- All 8 flown, entered and feasible (calibration 195 s, 105 s on 92754; ground speed median 5.7–7.5 m/s, 95 % 14–20).
- Median e: e2cm 0.062, e2cmw 0.081; e > 0.15: 1/8 vs 2/8. **Label STOP-drag** (rule: e2cmw not worse on both).
- Logged: L\* e2cmw / e2cm median 1.00 at W100 and W200 (> 1 on 4/8); NEES60 ≤ 2.1 on 6/8 for both. e2cmw's claim is
  smaller where it is worse (92777: e 0.197, claim 0.020).
- **STOPPED, to the user.** e2cmw does not join RN.

Hypotheses (not tested):
- **H-window:** at 60 m the drone's own speed already separates wind from drag (median e 0.062 with 2 s blocks, against
  0.214 for the 20 m loops of the CF data); one wind then forces the mean wind's real change over the 195 s window
  (3.3 min, longer than the "1–2 min" of the literature's manoeuvres) into the drag. One wind helped at 20 m, where the
  2 s blocks' freedom was the larger error.
- 92769 is off under both (1.2 / 1.35): its error is not the wind model; open.
