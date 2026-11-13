# TI-2V result: TI-2's gust-intensity statistic under motor vibration

- Criteria: `TI2V_criteria.md`, committed before any TI-2V flight (2ac3715).
- Output: `TI2V_summary_output.txt` (`ti2_summary([], {}, 'ti2v')`).
- Run: 144 flights, E0 flying, path speed 5 m/s, dev seeds 92109–92116, GNU Octave 8.4.
- No file is missing and no flight diverged before the loss. 24 flights were infeasible for the mission (strong wind, as in TI-2).

## Decision: **NOT ROBUST TO VIBRATION** (printed NOT FEASIBLE; rule fixed before the run)

| set | vibration (post-filter RMS) | cells | PASS | FAIL | NOT MEASURABLE | NOT FLOWN |
|---|---|---|---|---|---|---|
| core | vp015, 0.15 m/s² | 6 | **5** | 0 | 0 | 1 |
| core | vp085, 0.85 m/s² | 6 | 0 | **5** | 0 | 1 |
| robust | vp280, 2.8 m/s² | 6 | 0 | 5 | 0 | 1 |

All 5 flown cells at the upper end of the B2a range (0.85 m/s²) FAIL, so the core rule fails.

## Median ratio s_hat / s_true, against TI-2's base flights (same seeds and winds, 5 m/s)

| wind | base (TI-2) | vp015 | vp085 | vp280 |
|---|---|---|---|---|
| Dryden 0.5 | 0.83 | 0.88 PASS | 1.53 FAIL | 15.9 FAIL |
| Dryden 1.0 | 0.90 | 0.92 PASS | 1.40 FAIL | 5.4 FAIL |
| von Kármán 0.5 | 0.83 | 0.88 PASS | 1.95 FAIL | 15.8 FAIL |
| light (MoTUS) | 1.00 | 1.10 PASS | 1.55 FAIL | 8.8 FAIL |
| moderate (WFIP2) | 1.03 | 1.28 PASS | 2.45 FAIL | 10.3 FAIL |
| strong (WFIP2) | NOT FLOWN | NOT FLOWN | NOT FLOWN | NOT FLOWN |

What the numbers show (descriptive):
- Vibration always pushes the reading **up** (a false extra gust), never down.
- At 0.15 m/s² the push is small (+0.02 to +0.25 on the ratio). Moderate wind at 1.28 is close to the 1.30 edge.
- At 0.85 m/s² the reading is 1.4–2.5× the truth. The extra variance ŝ² − s_true² is 0.37 (Dryden 0.5), 0.75 (Dryden 1.0), 0.89 (von Kármán 0.5), 0.70 (light) and 4.5 m²/s² (moderate). It is **not a constant**: it depends on the wind, and is largest in moderate wind.
- A few flights abstained (1–2 per cell, against 0 in base), so vibration also moves E0's mean air-velocity estimate.
- TI-1's one-axis statistic fails the same way (1.32–1.70 at vp085).

## Scope (from the FAILs; nothing fixed)

- **Usable:** post-filter accelerometer vibration up to about 0.15 m/s² RMS (the low end of B2a).
- **Not usable as is:** 0.85 m/s² and above. The reading is biased high by a factor of 1.4–2.5 at 0.85 m/s².

## Cause hypotheses (not tested; nothing fixed)

**V1. Vibration enters E0's ground velocity.** TI-2D showed the false floor comes from the ground side, v_g. E0 integrates the noisy accelerometer between 5 Hz GNSS fixes, with process noise tuned for a clean IMU (it is not told the extra noise). v̂ then wanders between fixes. The noise subtraction var(diff f)/2 covers only the accelerometer path, not this wander in v_g.

**V2. Vibration leaks through E0's bias and wind states.** f = acc − b̂_a. If b̂_a, or E0's drag-fused wind state, follows the noise, part of it becomes slow (coloured) and survives the white-noise subtraction. The new abstentions show E0's mean air velocity does move with vibration.

**V3. Closed-loop amplification.** The vibration term scales with thrust (T/T_h). Stronger wind means larger thrust swings, a worse estimate, and harder control, so more of the vehicle's own motion goes unremoved. This would fit the excess growing with the wind (moderate 4.5 against about 0.4–0.9 m²/s²).

V1 and V2 could be told apart on the existing logs, without new flights, with the TI-2D split (ground side against air side) on the vp085 flights. That step goes to the user.

## Limits

- 8 seeds per cell; no CI.
- Octave only.
- The vibration is white. Real vibration is tonal and aliased, which was not tested.
- B2a's residual includes unmodelled effects, so 0.85 m/s² is an **upper bound** on real post-filter vibration. The true level of a given vehicle may be closer to vp015.
- E0 is not told the extra noise (stricter than PX4's tuned EKF2_ACC_NOISE).
