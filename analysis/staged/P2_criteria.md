# Stage P2 criteria: pre-entry recalibration (C), safe zone length L*

Committed **before any P2 code or simulation** (user, 2026-11-01, option 1 of
`P2_feasibility.md`). Plan: `analysis/PLAN_v3.md` P2, amended here as instructed by the user:
the zone length (200–1500 m) was only an example; the outcome is the safe zone length **L***
per seed, not a crossing count.

## 1. Setup (unchanged unless stated)

| item | value |
|---|---|
| simulator | 2D `wpn_simulate` + a mission option (to be written after this commit; off = flight unchanged, test) |
| estimator | **E0-std, frozen at 87b4e69** (`wpn_e0_std`, 33 states, consider states, take-off sweeps); estimator wind/gust settings never read the truth wind (MoTUS and WFIP2 runs use the same E0 settings) |
| platform | SK8 (CB) + Pixhawk 4 sensors, G1 drift WORST, main drag case (drawn per seed) |
| seeds | **dev 92101–92150** (N = 50); no calibration or test seed |
| W | {20, 50} m; violation = navigation error \|x_true − x_hat\| > W/2 while GNSS is denied (as T_true, stages 2–5), checked at 1 Hz |
| path | straight, course North, heading held at psi0 = 0 except during the S2 sweep; ground speed v |
| main speed | **v = 5 m/s** (DESIGN, the WP-R/WP-S path speed) |
| t_loss | first zone entry, U[120, 600] s as before, unknown to the vehicle |
| light wind | MoTUS 20 Hz measured, **calibration/dev days** of `data/motus_days.csv` (56 days: 3 v1 + 53), random start as `wpn_wind_data` |
| moderate wind | **Dryden driven by WFIP2 b0 measurements** of the **51 calibration moderate days** (`data/wfip2_days.csv`): one valid 15-min record drawn per seed (day uniform, record uniform among valid ones); truth mean wind = that record's `wind_speed` and `wind_dir` (from-direction, true North), sigma_u = sqrt((u_var + v_var)/2), held for the flight; L_u from MIL-F-8785C at 20 m as before. Labelled "Dryden calibrated to measured statistics", not "measured wind" (`analysis/decisions.md`). Re-run on WFIP2 20 Hz before P4a |
| strong wind | not run in P2 (5 calibration days; reported later) |

## 2. Zone and strategies

The zone has no fixed length: GNSS is denied while the true along-track position s is at or
beyond the entry edge s_e (true position at t_loss) and is back when s < s_e. **L* is a
property of each flight**, so no zone length is drawn.

| strategy | what happens |
|---|---|
| **S0** | no recalibration: L* measured from the first entry (t_loss) with the take-off-calibrated E0-std state |
| **S1** | at the first loss (detected at the first missing fix) the vehicle turns back at once, regains GNSS, hovers with GNSS for **T_cal**, heading held, then re-enters at speed v |
| **S2** | as S1, but during T_cal the heading follows the alternating yaw sweep **±180° at p.yaw.rate (30°/s)**, the take-off sweep rate; at the end of T_cal the heading command returns to psi0 |
| **O1 / O2 / O3** | oracle at re-entry (truth injection, not flyable): the S1 state at the re-entry crossing with E0's wind (O1), tilt + b_a (O2), or wind + tilt + b_a + velocity (O3) set to truth, P unchanged (`loss_reset`, as stage 3); same T_cal |

- **T_cal ∈ {20, 40} s.**
- Edge learned at the first loss: s_e^hat = E0's along-track estimate at detection.
- Hover point = s_e^hat − (v T_ramp/2 + W/2); after T_cal a minimum-jerk speed-up (T_ramp = 5 s,
  as the path) brings the vehicle to v before the edge. The **re-entry** is the true crossing
  of s_e. If GNSS is not regained during the hover, the seed is reported as "no regain"
  (counted, L* = 0 for S1, S2, O*).

## 3. Outcome: L* per seed (m)

Measured from the entry used by the strategy (S0: t_loss; S1, S2, O*: the re-entry):

- **L*_cross:** true along-track distance flown straight at v from the entry to the first
  violation (the longest zone the vehicle crosses straight without violation).
- **L*_return:** the largest turn depth d such that going in to true depth d, turning back
  (minimum-jerk reversal, T_ramp each way) and flying back to s < s_e has no violation.
  Found by bisection on d in [0, L*_cross] to 2 m, each trial a branch from the entry state,
  assuming the violation-free depths form an interval (checked: the found d is re-flown).
- Resolution and censoring: a violation at the first 1 Hz sample gives L* = v × 1 s (floor);
  each branch is cut at **300 s** after the entry (L* censored, counted and reported).
- Also logged: wind error, tilt / b_a error (as stage 5b) at the entry; T_true.

## 4. Comparison and pass rule

Cells: wind class {light, moderate} × W {20, 50} × T_cal {20, 40}; per cell, both L* types.

- **Main:** ratio r_i = L*(S2)_i / L*(S1)_i, paired by seed. **Wilcoxon signed-rank test** on
  log r_i, two-sided, **α = 0.05** (ties log r = 0 dropped, Pratt not used). Reported: median
  ratio, Hodges–Lehmann estimate and its 95 % CI (exact or normal approximation), p.
- **PASS(C):** for at least one T_cal, in **every** cell (2 wind classes × 2 W) and for
  **both L*_cross and L*_return**: median r > 1 and p < 0.05. Anything else: FAIL (cause
  hypotheses only).
- **Secondary:** L*(S2)/L*(O3) per seed (fraction of the oracle gain reached), median and
  95 % bootstrap CI (2000 resamples, `rand_stream`); same for O1, O2; L*(S1)/L*(S0).
- **Main figure:** survival curves P(L* ≥ L) versus L for S1, S2, O3 (and S0), one panel
  per cell, both L* types, from `results/` only.

## 5. Speed sensitivity

- **v_max = 23.3 m/s airspeed** (datasheet-based, `analysis/decisions.md`): full thrust
  4 × 5.372 kgf ([TM] MN505-S KV320, P20*6, 24 V, 100 % throttle) against m = 7.91 kg and
  D2_x = 0.36 ([CB]): tilt acos(m g / T_max) = 68.4°, level-flight airspeed
  sqrt(m g tan 68.4° / D2_x).
- **Sweep v ∈ {5, 10, 15, 20} m/s** (ground speed), same seeds, cells and strategies. A
  seed is **infeasible** at v if its mean airspeed |v u − w̄| exceeds v_max (counted, not
  flown). For v > 5 m/s the controller tilt limit (0.6 rad, DESIGN) is raised to the
  thrust limit 68.4° (otherwise the vehicle cannot hold v); v = 5 m/s keeps 0.6 rad.
- Caveat: CB's drag fit comes from their flights; above that speed range D2 is extrapolated.
- The pass rule (Section 4) applies to **v = 5 m/s**; the sweep is reported (ratios, p,
  survival curves).

## 6. Runtime estimate (before running)

Stage 5: ~190 s per flight in Octave (4 cores). Per seed and wind class: 1 shared prefix
(t_loss ≤ 600 s) + S0 + return/hover branches + re-entry branches (S1, S2, O1–O3 per T_cal,
W) with bisection (~6 trials of ≤ 2 L*_cross / v each). Estimate at v = 5 m/s: ~10–15 min
per seed and class, ~5–6 h for the main runs on 4 cores; the sweep about 3 × more. The exact
figure is measured on 2 seeds before the full run and reported.

## 7. Files

`analysis/staged/P2.md` (report), `checks/check_p2.m` (statistics from `results/p2_*.mat`),
`experiments/p2/` (runner), figure script in `figures/`. Results not committed.
