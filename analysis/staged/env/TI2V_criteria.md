# TI-2V criteria: does the TI-2 gust-intensity statistic survive motor vibration?

Committed before any TI-2V flight. The user asked for this step on 2026-11-13 ("làm 2 cái việc nhỏ trước") and chose the vibration level ("Real post-filter level").

## Why

TI-2's `vib1` cells did not vibrate. `env_run` set `opt.vib = 1`, and entry 1 of `n.vib.acc_rms_range` is 0 (`TI2.md`). That bug is fixed (bc7e72e).

A smoke flight at the raw level of 15 m/s² (dry05, seed 92101) made E0 diverge 7.5 s after take-off. That level is raw, measured before the autopilot's low-pass. The user chose the **post-filter level measured in real PX4 logs** instead: B2a, 20 vehicles, a drag-fit residual RMSE of 0.15–0.85 m/s² and one vehicle at 2.8 m/s², covering vibration plus unmodelled effects. They are added as `n.vib` entries 4–6 (`wpn_params`, SOURCE: B2a). The gyro term uses the worst sensitivity in the range (MPU, 0.1 °/s/g).

Smoke flights (dry05, seed 92101; not TI-2V seeds, not read as results) checked only that E0 flies at each level and that the accelerometer noise rises as set:
- base 0.021 m/s²;
- vp015 0.154;
- vp085 0.875;
- vp280 3.96 (white-noise std from diff f).

No divergence.

## Run (`ti2v_cells`, `ti2v_jobs`)

- E0 flying, closed loop, as TI-2: path speed 5 m/s; winds dry05, dry10, vk05, light (MoTUS), moderate and strong (WFIP2).
- The TI-2 seeds, 92109–92116, so each flight pairs with TI-2's `base` flight at the same seed and wind. The draws are identical apart from the vibration term, which draws no random numbers (`platform_params.md` §6).
- **core:** `vp015` and `vp085`, the B2a range (12 cells).
- **robust:** `vp280`, the outlying B2a vehicle (6 cells).
- 144 flights in total, run on Octave on this machine. This keeps the pairing with TI-2's Octave flights, and the measured-wind files exist only here.

## Rule per cell and decision (the TI-2 statistic and rule, unchanged; `ti2_summary([], {}, 'ti2v')`)

The per-cell rule is TI-2's:
- PASS / FAIL by the ratio band [0.77, 1.30] (or the absolute rule when s_true < 0.3);
- NOT MEASURABLE, NOT FLOWN, MISSING and NO READING as in TI-2;
- a flight whose E0 diverges before the loss gives no reading.

| result | verdict |
|---|---|
| no core cell FAILs, and ≤ 20 % of the flown core cells are NOT MEASURABLE | **ROBUST TO VIBRATION** (printed as FEASIBLE) |
| the same, and no `vp280` cell FAILs | **ROBUST, including the outlier** (printed as FEASIBLE and ROBUST) |
| otherwise | **NOT ROBUST** (printed as NOT FEASIBLE) |

Also reported per cell: the median ratio against TI-2's `base` ratio for the same wind at 5 m/s. Any FAIL is listed as scope. Nothing is fixed and re-run.

## Limits

- 8 seeds per cell.
- The vibration is white, whereas real vibration is tonal and aliased.
- B2a's residual includes unmodelled effects, so it is an upper bound on the post-filter vibration.
- E0 is not told the extra noise. That is as `opt.vib` defines, and stricter than PX4's tuned EKF2_ACC_NOISE.
