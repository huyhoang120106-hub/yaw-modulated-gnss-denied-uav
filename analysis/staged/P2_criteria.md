# Stage P2 criteria: pre-entry recalibration (C), safe zone length L*

Committed **before any P2 code or simulation** (user, 2026-11-01, option 1 of
`P2_feasibility.md`). **Revision 1** (user review, same day, before any code): tilt limit
and v_max (Section 5), main T_cal (Section 4), test seeds (Section 1), L*_return
monotonicity check (Section 3), run order (Section 6). Plan: `analysis/PLAN_v3.md` P2, amended here as instructed by the user:
the zone length (200–1500 m) was only an example; the outcome is the safe zone length **L***
per seed, not a crossing count.

## 1. Setup (unchanged unless stated)

| item | value |
|---|---|
| simulator | 2D `wpn_simulate` + a mission option (to be written after this commit; off = flight unchanged, test) |
| estimator | **E0-std, frozen at 87b4e69** (`wpn_e0_std`, 33 states, consider states, take-off sweeps); estimator wind/gust settings never read the truth wind (MoTUS and WFIP2 runs use the same E0 settings) |
| platform | SK8 (CB) + Pixhawk 4 sensors, G1 drift WORST, main drag case (drawn per seed) |
| seeds (development) | **dev 92101–92150** (N = 50), with the calibration days below; all criteria checks, the timing, the monotonicity check and the speed sweep use dev seeds only |
| seeds (TEST) | **95001–95200 (N = 200)**, a new range (not dev 92101–92200, not calibration 94001–94200, not the escape-v2 / P6 test range 93201–93400); wind: the **test days** (MoTUS 6 frozen days of 069bf6c; WFIP2 50 moderate test days of `data/wfip2_days.csv`). Run **only after the pipeline is locked** (code and this file frozen at a recorded commit after the dev run) and after the user's OK on the runtime. **Paper numbers come from the test run**; dev numbers are development only |
| W | {20, 50} m; violation = navigation error \|x_true − x_hat\| > W/2 while GNSS is denied (as T_true, stages 2–5), checked at 1 Hz |
| path | straight, course North, heading held at psi0 = 0 except during the S2 sweep; ground speed v |
| main speed | **v = 5 m/s** (DESIGN, the WP-R/WP-S path speed; equals the PX4 default cruise speed MPC_XY_CRUISE = 5 m/s [PX4 parameter reference]) |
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
  **Monotonicity check first** (before the main run): on 3 dev seeds (92101–92103), light
  wind, both W, T_cal = 40 s, strategies S1 and S2, every depth d = 10, 20, … m up to
  L*_cross is flown. If the violation-free depths form an interval [0, d*] in every case,
  L*_return is found by **bisection** on d in [0, L*_cross] to 2 m (the found d is re-flown).
  If any case is not monotone, **L*_return = the smallest violated depth on the 10 m grid**
  (scan d = 10, 20, … m until the first violation), for every seed and strategy. The check
  result and the chosen definition are written to `P2.md` before the main run.
- Resolution and censoring: a violation at the first 1 Hz sample gives L* = v × 1 s (floor);
  each branch is cut at **300 s** after the entry (L* censored, counted and reported).
- Also logged: wind error, tilt / b_a error (as stage 5b) at the entry; T_true.

## 4. Comparison and pass rule

Cells: wind class {light, moderate} × W {20, 50} × T_cal {20, 40}; per cell, both L* types.

- **Main:** ratio r_i = L*(S2)_i / L*(S1)_i, paired by seed. **Wilcoxon signed-rank test** on
  log r_i, two-sided, **α = 0.05** (ties log r = 0 dropped, Pratt not used). Reported: median
  ratio, Hodges–Lehmann estimate and its 95 % CI (exact or normal approximation), p.
- **PASS(C)** is decided on **T_cal = 40 s (main)**: in **every** cell (2 wind classes × 2 W)
  and for **both L*_cross and L*_return**: median r > 1 and p < 0.05. Anything else: FAIL
  (cause hypotheses only). **T_cal = 20 s is secondary**: reported with the same statistics,
  it cannot make P2 pass (chosen instead of α = 0.025 per T_cal).
- **Secondary:** L*(S2)/L*(O3) per seed (fraction of the oracle gain reached), median and
  95 % bootstrap CI (2000 resamples, `rand_stream`); same for O1, O2; L*(S1)/L*(S0).
- **Main figure:** survival curves P(L* ≥ L) versus L for S1, S2, O3 (and S0), one panel
  per cell, both L* types, from `results/` only.

## 5. Speed sensitivity

- **Tilt limit: PX4 MPC_TILTMAX_AIR, default 45°** ("Maximum tilt angle in air. Absolute
  maximum for all velocity or acceleration controlled modes", [PX4 parameter reference],
  docs.px4.io/main/en/advanced_config/parameter_reference, read 2026-11-01). The full-thrust
  tilt 68.4° is not used (no control margin). At 45° the level-flight thrust is
  m g / cos 45° = 109.7 N, 52 % of the [TM] maximum 210.7 N.
- **Drag units:** CB Sec. IV-B fit two models separately; the quadratic-only fit
  f = −D2 |v_r| v_r, **D2 in N s²/m²**, D2 = diag(0.36, 0.28, 0.35), had the lower wind RMSE
  (CB Tables VI vs VIII) and is the truth model (`config/params_default.m`); the linear-only
  fit is D1 = diag(2.74, 1.44, 2.67) N s/m.
- **v_max = sqrt(m g tan 45° / D2_x) = sqrt(77.57 / 0.36) = 14.7 m/s airspeed**, rounded down
  to **14 m/s** (m = 7.91 kg [CB]). With the linear fit it would be 77.57 / 2.74 = 28.3 m/s:
  the bound depends on the drag model, reported as a caveat.
- **Sweep v ∈ {5, 10, 14} m/s** (ground speed), **20 dev seeds (92101–92120), T_cal = 40 s**,
  same cells and strategies. Controller tilt limit **45°** for all P2 runs (Section 8). A seed is **infeasible** at v if its mean
  airspeed |v u − w̄| exceeds v_max = 14.7 m/s (counted, not flown).
- Caveat: CB's drag fit comes from flights in 6–8.5 m/s winds; at 14 m/s D2 is extrapolated.
- The pass rule (Section 4) applies to v = 5 m/s; the sweep is reported only.

## 6. Run order and runtime

1. **Timing:** 2 dev seeds, one per wind class, full strategy set; the measured time per seed
   is written to `P2.md`.
2. **Monotonicity check** (Section 3), 3 dev seeds; definition of L*_return fixed in `P2.md`.
3. **Main run, v = 5 m/s:** dev seeds 92101–92150, both wind classes, all strategies, both
   T_cal, both W; `check_p2` gives PASS / FAIL.
4. **Speed sweep only if the main run PASSES:** v ∈ {5, 10, 14}, 20 dev seeds, T_cal = 40 s.
5. **Pipeline lock** (recorded commit), then the **TEST run** (95001–95200, test days) after
   the user's OK on the runtime.

Estimate before timing: Stage 5 needed ~190 s per flight in Octave on 4 cores; per seed and
class one shared prefix (t_loss ≤ 600 s) plus the branches (S0, return/hover, S1, S2, O1–O3
per T_cal and W, with ~6 bisection trials of ≤ 2 L*_cross / v each): ~10–15 min, i.e. ~5–6 h
for the main run.

## 7. Files

`analysis/staged/P2.md` (report), `checks/check_p2.m` (statistics from `results/p2_*.mat`),
`experiments/p2/` (runner), figure script in `figures/`. Results not committed.

## 8. Revision 2 (during coding, before any P2 simulation)

- The controller limit `tilt_max = 0.6` is **tan(theta)** (horizontal thrust acceleration / g,
  `p2d_truth_step`), i.e. **31°**, not 0.6 rad as written in Section 5. At 31° the vehicle
  holds at most sqrt(m g 0.6 / D2_x) = 11.4 m/s airspeed, below the moderate-wind airspeeds of
  a 5 m/s path in an 8–12 m/s headwind. **All P2 runs (main and sweep) therefore use the PX4
  limit 45°, tilt_max = tan 45° = 1**, and the **infeasibility rule** (mean airspeed
  |v u − w̄| > 14.7 m/s: counted, not flown) applies to the main run too.
- Moderate wind record per seed: day = floor(u_3 · 51) + 1, record = floor(u_2 · n_valid) + 1
  with u_2, u_3 the simulator's existing wind uniforms (`u_wind(2:3)`, unused in test mode
  with Dryden); `wind_dir` is EddyPro's from-direction (true North), the mean wind blows
  toward wind_dir + 180°.
- Mission flights are longer than the stage 5 flights, so the noise series are drawn for
  t_loss_max + 450 s: a mission seed's IMU noise differs from the same seed's stage 5 flight
  (strategies stay paired within P2).
- The return at the first loss and the re-entry ramp: velocity reversal +v to −v by a
  minimum-jerk profile over 2 T_ramp = 10 s, constant −v, minimum-jerk stop over T_ramp at the
  hover point; the turn of L*_return trials uses the same reversal, triggered when the **true**
  depth reaches d.

## 9. Revision 3 (after a code smoke test, before any P2 dev run)

A 70 s smoke flight (seed 92101, Dryden, W = 20 m, T_cal = 5 s; not a P2 result) showed
that the reversal alone (+v to −v over 10 s) keeps the vehicle about 10 s in the zone, so
with T_true of 9–15 s many out-and-back trials fail even at d ≈ 0. Rules added:
- The bisection first flies **d = 0** (turn when the vehicle reaches the edge). If it is
  violated, **L*_return = 0**; otherwise the bisection runs on [0, L*_cross] as before.
- **Floors for the ratio:** L*_cross >= v × 1 s (as before); **L*_return is floored at the
  bisection resolution 2 m** in log r. The number of seeds with L* = 0 is reported per
  strategy and cell; ties (both at the floor) give log r = 0 and are dropped by the test.
- The reversal profile stays as in revision 2 (2 T_ramp, DESIGN); the turn depth d is the
  true depth at the turn trigger, the overshoot (about 0.34 v · 2 T_ramp = 17 m at 5 m/s) is
  reported.
