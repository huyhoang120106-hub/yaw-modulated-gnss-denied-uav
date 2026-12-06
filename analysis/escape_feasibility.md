# Escape-time feasibility (2D, N2, measured wind, N = 50)

The criterion is `analysis/criterion_escape.md` (7481a83), committed before any
escape-time result. Step 0's diagnosis came before it and is disclosed there.

- Runs: GNU Octave 8.4. 600 flights:
  - 3 IMU grades × (50 Dryden calibration + 3 drag cases × 50 MoTUS test seeds).
- Results: `results/esc_summary.md`, `results/esc_*.mat` (not in git).
- **N = 50 is a development result.** The MATLAB run is the user's.

**Erratum (2026-10-29):** the Dryden scale length was evaluated in metres (143.6 m
instead of 116.1 m at 20 m). The Dryden calibration was rerun with the fix
(`analysis/platform_consolidation.md`, Section 4):
- the G1 and G0 margins are unchanged;
- the tactical margin moves from −7 / −6 to −5 s;
- **the verdict is unchanged.**

The numbers below are the original ones.

## Answer

**FAIL.**
- **First condition: yes.** χ² coverage is below 90 % in at least one cell of the
  current IMU (G1): 88 % at W = 50 m, main and D− cases.
- **Second condition: no.** Split-conformal coverage is not ≥ 90 % in every G1 cell:
  88 % at W = 50 m, in every drag case.
- **Conformal calibrated on Dryden makes the estimate less safe, not more.**
  - χ² already over-covers on the Dryden calibration seeds (96–100 %), so the conformal
    margin q comes out negative: −1 to −2 s for G1, −2 for G0, −6 to −7 for T.
  - T_conf = T_chi2 − q therefore *lengthens* the estimated safe time.
  - On measured wind that lowers coverage: G1 88–96 %, G0 74–84 %, T 80–86 %.
  - The conformal guarantee needs calibration and test to be exchangeable. Dryden →
    MoTUS is a distribution shift, and the margin does not transfer.
- The 95 % Clopper–Pearson intervals are wide at N = 50. The 88 % χ² coverage, [76, 95],
  is **not** significantly below 90 %.

## Step 0: E0 GNSS-phase wind convergence

**Cause** (details in the criterion):
- At fixed heading, accelerometer bias vs tilt and drag scale vs wind are not separately
  observable.
- E0 initializes tilt and wind from an accelerometer sample that contains the bias, and
  then estimates the unobservable states without process noise.
- In headwind the controller saturates the estimated tilt, and the vehicle crawls.

**Fix:**
- two take-off heading sweep cycles (±180°, 30°/s, 5–53 s, before any loss, independent
  of t_loss);
- the drag scale k_d held as a consider state.

**Check** (|ŵ − w_true| at t_loss, instantaneous true wind, G1 main):

| seed | error | result |
|---|---|---|
| 92121 | 0.52 m/s | pass |
| 92148 | 1.08 m/s | **fail** |
| 92149 | 0.87 m/s | pass |
| all 50 | median 0.40, 90th pct 0.96, max 1.88 m/s; **90 % < 1 m/s** (before the fix: 32 %, median 1.73, max 12.4) | |

- Against the 10 s mean wind, the three seeds give 1.4 m/s. The first-order gust state
  partly follows the 20 Hz turbulence, so the instantaneous comparison is the closer one.
- 92148's residual crosswind error comes from a 0.17 m/s² accelerometer-bias error that
  remains after the sweeps. Four cycles give the same result.

## Escape times (medians; coverage P(T_true ≥ T_est) [CP 95 %])

| grade | W | case | T_true | T_chi2 | T_conf | q | cov χ² | cov conformal |
|---|---|---|---|---|---|---|---|---|
| **G1** current | 20 m | main | 31 s | 18 s | 19 s | −1 | 98 % [89, 100] | 96 % [86, 100] |
| | | D− | 30 | 18 | 19 | | 98 % | 94 % |
| | | D+ | 31 | 18 | 19 | | 100 % | 94 % |
| | 50 m | main | 48 | 34 | 36 | −2 | **88 % [76, 95]** | **88 % [76, 95]** |
| | | D− | 46 | 34 | 36 | | **88 %** | **88 %** |
| | | D+ | 50 | 34 | 36 | | 92 % | **88 %** |
| G0 industrial | 20 m | main | 18 | 12 | 14 | −2 | 94 % | 76 % |
| | 50 m | main | 32 (1 censored) | 22 | 24 | −2 | 84 % | 74 % |
| T tactical | 20 m | main | 48 | 27 | 34 | −7 | 90 % | 80 % |
| | 50 m | main | 81 (5 censored) | 54 | 60 | −6 | 90 % | 82 % |

The G0 and T rows for D− and D+ are in `results/esc_summary.md`. They are within ±2
points of main for χ² and within ±8 for conformal.

**Observations:**
1. **χ² from E0's covariance is roughly calibrated on measured wind.** It is slightly
   conservative at 20 m and slightly optimistic at 50 m (84–100 % over all cells). It is
   conservative in time: T_chi2 is 55–70 % of the median T_true.
2. **The drag-model error (±15 %) hardly matters** (±2 points). k_d is a consider state,
   so its uncertainty is in the covariance.
3. **The IMU grade sets the scale.**
   - The tactical STIM300 roughly doubles the escape time of G1 (W = 50 m: 81 against
     48 s true, 54 against 34 s χ²).
   - The "industrial" G0 (ADIS16448 defaults of RotorS / PX4 SITL) is *worse* than G1:
     32 against 48 s. Its in-run bias random walk (RotorS defaults) is larger than G1's
     Gauss–Markov bias, although its turn-on gyro bias is smaller.
4. **Dryden calibration is optimistic for measured wind.** T_true is about the same
   (G1: 29 / 48 s Dryden against 31 / 48 s MoTUS), but the coverage of χ² falls from 98
   to 88 % at 50 m.

## Limits

- **N = 50 per cell.** With 46 of 50 needed for 90 %, the pass rule turns on one or two
  seeds.
- **One measured-wind site** (urban, light wind), as in `analysis/wpn_diagnostic.md`.
- **The tactical grade** borrows the ADIS16448 bias correlation times; its turn-on biases
  are filter states with the G1 prior.
- **The fix changes the pre-loss path** (take-off sweeps) relative to WP-N.

## Next steps (the user's decision)

- **Calibrate the conformal margin on measured wind:** other MoTUS days or anemometers,
  disjoint from the test days. Or use a shift-aware variant (weighted or worst-case
  conformal).
- **N = 200 per cell** before any reported coverage claim (CLAUDE.md).
- **Fix 92148-type residuals:** longer or periodic sweeps (WP-S P2), or a better
  accelerometer-bias prior. Only if the 1 m/s check must hold for every seed.
