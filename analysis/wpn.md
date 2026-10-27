# WP-N: learned wind-induced control after GNSS loss (2D prototype, N = 50)

The criterion is `analysis/decision_criterion_wpn.md` (71d0b24), committed before any
result. It has two amendments, each made before the result it governs:
1. **Feasibility** (30380f3), from a smoke test with no network:
   - test wind direction 30°;
   - fresh test seeds 92101–92150;
   - training wind ≤ 8 m/s and path airspeed ≤ 10 m/s.
2. **Divergence rule** (during the test run, after one seed): a diverged branch counts as
   infinite error. **No branch diverged** in the final runs.

- Runs: GNU Octave 8.4.
- Results: `results/wpn_summary.md`, `results/wpn_net.mat`, `results/wpn_test_*.mat` (not
  in git).
- **N = 50 is a development result** (CLAUDE.md). The MATLAB run is the user's.

## Answer

**The NN is not useful, and not robust to the drag-model error.**
- **Main case:** its median TSE is 1.5–6 × worse than every other method at 30, 60 and
  120 s. All paired CIs lie below 0.
- **D− and D+:** the same holds, except at 30 s in D−, where it ties N0–N2.

| TSE median [m] (95 % CI), main case | 30 s | 60 s | 120 s |
|---|---|---|---|
| N0 no compensation | 9.7 [8.4, 14.8] | 38.4 [31.5, 53.5] | **120.2** [109.4, 137.8] |
| N1 DOB | 11.8 [8.2, 14.4] | 37.1 [33.9, 45.5] | 185.5 [147.5, 228.9] |
| N2 EKF + drag model | 11.4 [8.4, 14.4] | **32.5** [26.6, 39.7] | 130.8 [112.4, 153.7] |
| N3 Dryden–Kalman predictor | 11.6 [9.3, 12.8] | 63.2 [48.6, 72.0] | 163.5 [116.9, 198.6] |
| N4 NN | 18.2 [15.9, 22.1] | 145.7 [125.3, 166.8] | 760.9 [704.9, 815.4] |

**Best method** (lowest median TSE; ties: paired CI includes 0):
- 30 s: N0, tied with N1–N3;
- 60 s: N2, tied with N0 and N1;
- 120 s: N0, tied with N2 and N3.

**No wind compensation significantly beats "no compensation" on TSE.**

## Where the error is: NSE dominates TSE

Medians [m] at 30 / 60 / 120 s, main case:

| method | NSE | FTE |
|---|---|---|
| N0 | 11.2 / 40.3 / 127.5 | 4.8 / 31.9 / 99.2 |
| N1 DOB | 12.1 / 38.4 / 181.5 | **0.4 / 1.0 / 1.4** |
| N2 | 11.3 / 41.8 / 147.5 | 0.5 / 25.6 / 96.2 |
| N3 | 11.9 / 70.0 / 272.6 | 0.3 / 17.7 / 207.2 |
| N4 NN | 17.8 / 144.1 / 802.4 | 0.9 / 21.0 / 35.4 |

**N1's small FTE (1.4 m at 120 s) comes from fusing the DOB wind into E0, not from the
DOB control.** The control-only ablation below has FTE 96 m, like N2.
- With the fusion, E0's wind and velocity estimates are pulled to agree with the
  disturbance the controller rejects, so the estimate stays on the path. The true
  position does not (NSE 182 m).
- The NN's control term with fusion (N4) also has a low FTE (35 m against 96–99 m).
- **But TSE is navigation error.** NSE is 120–270 m for N0–N3 at 120 s whatever the
  controller does.
- **Feeding a wind estimate to E0 makes NSE worse, not better.**
  - N1 adds the DOB wind: NSE 182 m against 128–148 m for N0 and N2.
  - N4 adds the NN wind: NSE 802 m.
  - The test wind-estimate errors after t_det are N1 2.3, N2 2.2 and N4 6.1 m/s
    (median RMS). The validation values were DOB 1.9 and NN 3.7 m/s.
  - The pseudo-measurement noise R came from validation samples treated as independent
    at 1 Hz. The errors are strongly correlated in time, so the filter trusts a biased
    wind.
- **N2's FTE is large at 60–120 s** (26 / 96 m). Its feed-forward uses E0's wind, which
  drifts after the loss (it is not observable without GNSS). N0's feed-forward has no
  wind and does no worse.

## Drag-model error (estimator D2 −15 % / +15 %; the network is unchanged)

| TSE median [m] at 120 s | main | D− | D+ |
|---|---|---|---|
| N0 | 120.2 | 127.8 | 131.6 |
| N1 | 185.5 | 179.9 | 159.6 |
| N2 | 130.8 | 132.8 | 118.8 |
| N3 | 163.5 | 186.2 | 168.3 |
| N4 | 760.9 | 701.2 | 784.2 |

- **Best at 120 s:** N0 (D−, tie N2) and N2 (D+, ties N0, N1, N3).
- A ±15 % drag error moves N0–N3 by at most 5–20 %. E0 estimates the drag scale k_d in
  the GNSS phase.

## Why the network fails (diagnosis, not a criterion result)

1. **The target is noisy after the loss.**
   - y = θ_cmd − θ_cmd⁰ from the paired zero-wind flight (user definition).
   - After GNSS loss the two flights' estimates and paths drift apart, so y also contains
     feedback on different estimation errors.
   - Target RMS is 0.35 rad after the loss against 0.16 before. Max |y| is 1.2 rad,
     twice the tilt limit.
   - So the 99.9th-percentile **bound came out at 1.10 rad, above the 0.6 rad tilt
     limit: it never bounds**.
2. **The network reads its own output.** On validation, replacing an input group by its
   mean raises the RMS from 0.077 to:
   - estimated tilt **0.379**;
   - commanded tilt 0.117;
   - gyro 0.091, velocity 0.088, accelerometer 0.085.

   It mostly maps the estimated tilt, which contains the wind compensation already flown.
   In closed loop after t_det, that tilt contains the network's own output, so the loop
   behaves like an integrator and drifts. The accelerometer, the direct drag measurement
   the DOB uses, matters least.
3. **The wind estimate fed to E0 is biased and over-trusted** (above). This is the main
   cause of the NSE.

Offline the network looks good: validation R² 0.915, and 0.909 after the loss. The
closed-loop result does not follow from the offline fit.

## Exploratory ablation (not in the criterion): control only

N1c and N4c are the control of N1 and N4 without feeding their wind to E0. They use the
same 50 test seeds, main case (`results/wpn_abl_main_*.mat`). This was run after the
criterion decision and decides nothing.

| median [m] at 30 / 60 / 120 s | TSE | NSE | FTE |
|---|---|---|---|
| N0 | 9.7 / 38.4 / 120.2 | 11.2 / 40.3 / 127.5 | 4.8 / 31.9 / 99.2 |
| N1 (DOB + fusion) | 11.8 / 37.1 / 185.5 | 12.1 / 38.4 / 181.5 | 0.4 / 1.0 / 1.4 |
| N1c (DOB control only) | 11.4 / 33.4 / 137.7 | 11.3 / 40.3 / 144.0 | 0.5 / 25.9 / 95.7 |
| N4 (NN + fusion) | 18.2 / 145.7 / 760.9 | 17.8 / 144.1 / 802.4 | 0.9 / 21.0 / 35.4 |
| N4c (NN control only) | 12.5 / 45.4 / 146.1 | 13.0 / 48.5 / 146.2 | 1.5 / 27.1 / 106.6 |

**Without the fusion:**
- **The NN no longer fails catastrophically:** TSE 146 m against 761 m at 120 s.
- **It does not help either.** Paired 1 − TSE(N4c)/TSE(N0): −28 % [−51, +8], −18 %
  [−60, +8] and −21 % [−38, +1] at 30 / 60 / 120 s.
- **The DOB control alone ties N0:** −17 % [−37, +18], +13 % [−7, +37], −15 % [−26, +4].

**Conclusion.**
- **The fusion makes things worse.** Feeding the learned (or DOB) wind to the
  navigation filter, as specified, is what makes N4 (and N1) worse.
- **Control-side compensation does not change TSE significantly,** because TSE is
  dominated by NSE, which the controller does not affect.

## Setup (as in the criterion)

- **Truth:** 2D prototype with a horizontal Dryden gust (u, v) in the spatial form.
  - The time-domain form made the gust jump when the airspeed changed (fixed before the
    data, 64d88c9; the 3D truth has the same issue: separate task).
  - Mean wind 7 m/s at 30°, σ_u 1.5 m/s, altitude 20 m.
  - G1 IMU; t_loss ~ U[120, 600] s, unknown; heading held.
- **Data:** 100 training and 20 validation flights of 300 s, each flown with and without
  wind; GNSS lost at 150–180 s.
- **Network:** 110 inputs (2 s at 5 Hz, heading frame), 24-24 tanh, 3314 parameters.
  Adam, best epoch 12 of 32.
- **DOB:** ω_d = 5 rad/s, the top of the grid {0.5, 1, 2, 5}.
- **Methods:**
  - N0: no wind feed-forward.
  - N1: DOB control, plus its wind to E0 at 1 Hz.
  - N2: E0's wind in the feed-forward.
  - N3: E0 with the wind as consider states.
  - N4: N0 control + NN term, plus its wind to E0 at 1 Hz.

## Next steps (the user's decision)

- **Target.** Define it from the GNSS phase only, or as the drag-cancelling tilt with the
  true air velocity (needs a criterion change). Either removes the post-loss label noise.
- **Inputs.** Remove the closed loop: no estimated or commanded tilt, or use the tilt
  minus the network's own past output. The accelerometer and gyro carry the drag
  information.
- **Navigation.** Do not fuse a learned wind at 1 Hz with an R that ignores time
  correlation. Use a decorrelated rate, an inflated R, or no fusion. The DOB result shows
  that control-side compensation already fixes FTE; TSE needs better NSE.
- **Real measured wind data:** after the method works on Dryden.
