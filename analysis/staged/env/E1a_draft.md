# E1a DRAFT (not committed as criteria): the new estimator E1g in the GNSS phase (gates G1b and G2)

**Status: draft, on hold.** Pilot flights on the pilot seed 92101 (`E1a_pilot.md`) showed that block ③ as drafted (drag scale free over the whole flight) drifts even without vibration. Before any E1a flight, the design goes back to the user. Nothing below binds.

Drafted with the code before any E1a flight. The user chose option (b) after G1 ("làm b đi", 2026-11-13): no further diagnosis; build blocks ② and ③ with a filter that knows its own noise, and test the gust measurement again with that filter's air velocity. The gates are those of `E1_gates.md` (thresholds unchanged). All flights run on the user's MATLAB R2022b.

## Estimator E1g (bank member `e1g`, a new configuration; E0-std unchanged)

E1g runs on the same sensor stream as E0, from take-off, as a passive member: E0 flies the vehicle, as in G1. It is E0-std's 33-state filter with three changes:

| block / requirement | what E1g does | code |
|---|---|---|
| ③ drag scale | estimated over the whole flight (as kdall: the consider states 22:23 released); prior as E0 (σ 0.087, the ±15 % draw) | `env_member` 'e1g' |
| requirement 5: the filter knows its own noise | per horizontal axis, an exponential average (τ 5 s) of the per-sample white variance (acc_k − acc_k−1)²/2. Its excess over the datasheet's nominal white variance is added to the accelerometer measurement noise at every step. Sensor data only. | `e1g_pre` |
| ② gust model from the measurement, with requirement 3 | from the start of the G1 window (t0, as G1), at each GNSS fix: GNSS velocity rotated with **E1g's own heading**; accelerometer block means over the half-intervals around the fix (at the filter rate); **E1g's own air velocity** and bias estimate averaged over the window. Every 10 s from t0 + 30 s, the G1 statistic (`e1g_gust`, the same arithmetic as `g1_stat`) on all fixes so far. The bias enters as its window mean, so its jitter cannot reach f′ (G1 hypothesis F2); the mean of f, and so m_x, is unchanged. If it does not abstain, the gust-state process noise is set to the measured intensity (floor 0.05 m/s); otherwise the last value is kept (nominal at start). Frozen from the loss on. | `e1g_post`, `e1g_gust` |

Settings: `e1g_params`. Its NUMERIC values (T_min 30 s, T_upd 10 s, τ_n 5 s, floor 0.05 m/s) are numerical choices, fixed now.

Unit tests (`tests/test_e1g.m`):
- `e1g_gust` equals `g1_stat` to 1e-12 on the same blocks;
- the white-noise estimate converges to the per-sample variance (within 15 %), and only the excess enters R;
- the block alignment, the window, the stop at the loss and the gust update are exact.

## Flights (`e1a_cells`, `e1a_jobs`; E0 flying, closed loop, GNSS velocity logged, E1g in the bank)

- **Set K** (G2, and G1b at 5 m/s): 7 turbulent winds × `base`, `vp015`, `vp085` at 5 m/s. **N = 50**, new dev seeds 92133–92182. 21 cells, 1050 flights.
- **Set S** (G1b at 3 and 8 m/s, and the robust cells): the G1 cells at 3 and 8 m/s (42), plus the 14 robust cells (`vp280`, `sh08` at 5 m/s). **N = 8**, new dev seeds 92125–92132. 448 flights.
- Total 1498 flights. Each flies two filters, so a flight costs about twice a G1 flight.

## G1b: gust intensity of E1g (rule and decision of G1, unchanged)

- Reading: E1g's own value at the loss (its last update, at most 10 s before the loss, from all fixes since t0), or its abstention flag.
- Cells: the 63 core and 14 robust cells of G1, with 50 seeds in the 5 m/s core cells and 8 elsewhere.
- Per-cell rule:
  - ratio band [0.77, 1.30];
  - |err| ≤ 0.1 m/s below s_true 0.3 m/s;
  - NOT MEASURABLE at ≥ 50 % abstentions.
- **PASS** when no core cell FAILs and ≤ 20 % of the flown core cells are NOT MEASURABLE. **PASS and ROBUST** when, in addition, no robust cell FAILs. Otherwise **FAIL**.
- Reference column: G1's statistic with E0's air velocity on the same flights.

## G2: drag scale of E1g at the loss (set K)

**Error that matters for the drift.** With quadratic drag, an error δk_i/k_i on body axis i biases the air velocity inferred from drag along i by ½(δk_i/k_i)V_i. The drift along the mean air flow is then ½|V| e_p, with

  e_p = Σ_i a_i (k̂_i/k_i − 1),   a_i = V_t,i² / |V_t|²

where V_t is the truth mean air velocity in the window (evaluation only).

**Threshold** (E1_gates.md: the k_d drift over E0's safe distance may use at most a quarter of the corridor):

  ε_W = (W/4) / (½ (v_air/V) L*_W)

- v_air: the cell's median truth air speed.
- V: the path speed (5 m/s).
- L*_W: E0's median safe distance in P2 (`P2.md`, S0, cross), by wind class:

| wind class | L* at W = 20 m | L* at W = 50 m |
|---|---|---|
| light: dry02, dry05, dry10, vk05, light | 73 m | 117 m |
| moderate: moderate, strong | 65 m | 103 m |

For example, light class with v_air = 6 m/s: ε_20 = 0.114 and ε_50 = 0.178. The values per cell are printed by the summary.

**Per cell:** PASS(W) if the median |e_p| ≤ ε_W.

**Coverage:** e_p is covered if |e_p| ≤ 2 sqrt(cᵀPc), with c_i = a_i/k_i and P E1g's drag-scale covariance at the loss. The coverage is pooled over all flown flights of set K.

**Decision G2:** **PASS** if every flown cell of set K passes at **both** W = 20 and W = 50 m, **and** the coverage is in [0.90, 0.98]. Otherwise **FAIL**. A non-finite E1g state at the loss counts as an infinite error, not covered.

**Reference, not part of the decision:** the prior, k̂ = 1, is printed per cell. The drag-scale draw is uniform ±15 %, which equals the prior, so the prior alone has a median |e_p| near 0.07. G2 therefore mainly tests that learning with the measured gust model does not drive k̂_d away from the truth, as kdall did (+40–76 % in C1 dev, `865bc16`). Whether E1g improves on the prior is read from the reference column.

## Smoke flights (disclosed; not results)

One flight on the pilot seed 92101 (dry05, 5 m/s, vp085), with and without E1g in the bank:
- E0's log rows 1–22 must be bit-identical (E1g is passive);
- E1g's rows must be finite.

Numbers in `E1a_smoke.txt`. Seed 92101 is not an E1a seed.

## Limits

- E1g is passive here: the closed loop with E1g flying is G3.
- The gust correlation time stays nominal; only the intensity is measured.
- The heading is E1g's.
- 8 seeds in set S.
- White vibration.
