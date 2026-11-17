# CS2 result: the cluster map's class combined with E1h's own covariance per flight (2D development)

- Criteria: `CS2_criteria.md` (91a4724).
- Run on the user's MATLAB on existing flights: train 567 (V3, OHR), test 357 (G3f, SC).
- Output: `CS2_output.txt`.

## Decision: **PASS** by the fixed rule; the code self-check's 14 mismatches are explained (below)

| W | test miss (≤ 5 %) | HL CS2 / CS map (CI above 1) | HL CS2 / fixed (CI above 1) |
|---|---|---|---|
| 20 m | 2.2 % [1.1, 4.4] | 1.11 [1.08, 1.14] | 1.15 [1.11, 1.18] |
| 50 m | 3.6 % [2.1, 6.1] | 1.24 [1.20, 1.28] | 1.34 [1.29, 1.40] |

**Median guaranteed distance:** CS2 35 / 77 m, against CS map 34 / 68 m and fixed 31 / 59 m.

**Median L̂/L*:**
- CS2: 0.41 / 0.43.
- CS map: 0.37 / 0.33.
- The physical limit of `g4_spread` stays: the 95 % promise is well below the typical safe distance.

## Self-check: 14 mismatches (expected 0); cause confirmed on the full data

**The check.** On the training flights, it compares two ways of saying "miss": by the prediction (L̂(κ) > L*), and by the score (κ ≤ κ_i). It tests 4 scales × 2 W × 567 flights = 4536 checks. 14 disagree.

**Cause** (found on the pilot flight `ohrpilot … 92101`):
- The distance `env.d` is the **straight-line distance from the loss point**, not the path length (G3d's convention, `wpn_simulate`). It decreases when a vehicle drifts back, e.g. 4 samples, up to −8.7 m, in that flight.
- The score takes the largest radius over distances ≤ L*, as the criteria wrote it. When the distance goes back, that set is not the time before the error crossing. So "a miss exactly when κ ≤ κ_i" is not exact on such flights.

**Reach.**
- This affects only the calibration of κ, on a few training flights.
- The test misses are counted directly by the defined rule (L̂ > L*), not through the score.
- No guaranteed distance on the test flights is non-finite: every median printed is finite.
- The margins are wide (miss 2.2 / 3.6 % against 5 %; CI lower bounds 1.08–1.29).

**Confirmed** (re-run on the user's MATLAB, 2026-11-17; `CS2_output.txt`).
- All the numbers are identical to the first run.
- All 14 mismatches are on 7 training flights (V3: 3, OHR: 4) whose distance from the loss point decreases 5–129 times. They are not on the test flights.
- Five of the 7 are in light wind, four of them with low vibration. Three barely leave the loss point (branch 74–241 m over 215–300 s), so the straight-line distance goes back and forth.
- No radius is NaN, and no guaranteed distance on the test flights is non-finite.

## Reported, not part of the decision

**Where the gain comes from.**
- E1h's own covariance with one κ per G4b measured-vibration group (corrected) gives a similar median: 36 / 78 m, with miss 2.8 / 4.8 %.
- So most of the gain over the CS map comes from the **per-flight covariance**. The cluster-map class adds safety at the same distance (miss 3.6 % against 4.8 % at W 50), not distance.
- The class oracle is no better than the map: 36 / 76 m.

**Per-class honesty is not reached in the weakest class.**
- Light wind, low vibration: CS2 misses 10 % (W 20) and 8 % (W 50); the CS map 4 % and 12 %.
- Light wind, mid vibration at W 50: 7 %.
- The pooled guarantee holds; a per-class guarantee would need more flights per class or a cautious per-class rule. This is not part of the gate.
