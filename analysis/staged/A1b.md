# Stage A1b report: PCRB of the fused INS + drag + wind model — **PASS**

Criteria: `analysis/staged/A1b_criteria.md` (8b8ef63). Code: `bound/a1b_model.m`,
`bound/a1b_bound.m`, `bound/a1b_params.m`, `tests/test_a1b.m`, `checks/check_a1b.m`
(committed before the run). Dev data only (P2 dev seeds), no new flight.

## Tests

| test | result |
|---|---|
| T5a: the bound grows with the gust sigma and the accelerometer noise | **PASS** |
| T5b: no noise, every state known → no growth | **PASS** |
| **T6: no estimator beats its bound (moderate, 46 seeds), median ratio ≤ 1.1** | **PASS**: S0/B_E0 0.63 (W 20), 0.45 (W 50); O3/B_O3 0.70, 0.73 |

## Numbers (median escape distance at 5 m/s, P2 dev seeds)

| | moderate W 20 | moderate W 50 | light W 20 (fitted Dryden) | light W 50 |
|---|---|---|---|---|
| bound B_E0 (vehicle's own information) | 94 m | 208 m | 132 m | 371 m |
| bound B_O3 (states reset to truth at entry) | 140 m | 278 m | 190 m | 446 m |
| E0-std S0 / B_E0 | **0.63** | **0.45** | 0.57 | 0.37 |
| S1 / B_E0, S2 / B_E0 (T_cal 40 s) | 0.61, 0.63 | 0.50, 0.44 | 0.59, 0.53 | 0.37, 0.35 |
| O3 / B_O3 | 0.70 | 0.73 | 0.69 | 0.49 |
| B_E0, gust off (IMU-limited only) | > 1500 m (censored at 300 s) | > 1500 m | — | — |
| B_E0, IMU noises and drift off (wind-limited only) | 360 m | 590 m | — | — |

## Findings

1. **The corrected bound holds**: no estimator in P2 beats it; the A1 contradiction is gone.
2. **Neither the wind nor the IMU alone sets the limit — their coupling does.** Gust alone
   (perfect IMU): 360 / 590 m; IMU alone (no gust): > 1500 m; both together: 94 / 208 m, 4–6 ×
   shorter than either alone. Mechanism: IMU errors (gyro drift → tilt, accelerometer noise
   and thermal ramp) make the filter lean on the drag channel for velocity, and the drag
   channel is corrupted by the unpredictable gust. This is the non-trivial content of (A):
   **C1 and C3 merge into one coupled bound.**
3. **There is real headroom for estimation**, unlike the conclusion of `P2_diagnosis.md`:
   E0-std reaches only 45–63 % of the bound (moderate), 37–57 % (light, approximate).
   Recalibration (S1, S2) does not move it.
4. Caveats (the bound is optimistic, so the true headroom is smaller):
   - scale / cross-axis IMU errors and heading error are omitted (stage 1a: scale /
     cross-axis was the largest NEES driver of E0);
   - the bound knows each flight's true gust statistics (sigma, L, mean-wind direction),
     E0 uses nominal ones;
   - linearised about straight flight; light class uses a Dryden fitted to measured wind.

## Next (your decision)

- **A1c: gap decomposition** — recompute B_E0 with each omitted / unknown item added back
  (scale and cross-axis errors, unknown gust statistics as parameters, drag-scale learning
  off as in E0): shows how much of the 1.6–2.7 × gap a practical estimator can close, and
  which item to fix first.
- **A2: speed law from the PCRB** (not the A1 floor) and its check against the simulator's
  speed sweep (v ∈ {5, 10, 14} m/s).
