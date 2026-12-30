# OBS-P result: kdall NEAR the bound; headroom for an honest filter LARGE (khgm 2.1–2.6 × the bound)

Criteria: `OBSP_criteria.md` (705dbb4). Raw output: `OBSP_summary_output.txt`.
Run: 150 CRB cases (4 cells × directions × 3 t_loss × 2 wind-rate std), Octave 8.4.

## Checks

| check | value | result |
|---|---|---|
| V1 `tests/test_bnd.m` | passed for OBS-K, no `bnd_*` change since | PASS |
| V2 trim residual | 1.5e-14 m/s² | PASS |
| V4 dt halved | 98.61 → 98.61 m (dry05, direction 0, t_loss 360) | PASS |
| V4b re-used vs fresh Jacobians | 0 | PASS |

## The bound and the filters (primary: constant mean wind, as the ENV truth)

Bound = median |e| of a correct-model, unbiased filter, mixed over wind directions and t_loss. The filters are the ENV-G medians (8 seeds per cell).

| cell | bound at 60 / 120 / 300 s [m] | bound T50 [s] | e300 / bound: E0, kdall, khgm | T50 / bound: E0, kdall, khgm |
|---|---|---|---|---|
| calm | 3.8 / 6.0 / 15.3 | 300 (not reached) | 1.90, 1.31, 3.99 | 1.00, 1.00, 0.88 |
| steady5 | 3.8 / 5.8 / 13.8 | 300 (not reached) | 5.58, 1.52, 5.29 | 0.69, 1.00, 0.67 |
| **dry05** | 18.4 / 36.9 / 83.9 | 168 | 4.39, **1.67**, **2.58** | 0.36, 0.76, 0.45 |
| vk05 (dry05 bound) | — | — | 7.48, 4.09, 3.02 | 0.26, 0.55, 0.39 |
| **dry10** | 27.2 / 62.0 / 147.9 | 99 | 5.34, **0.85**, **2.14** | 0.46, 0.49, 0.63 |

## Decision (dry05, dry10)

- **Q1 kdall: NEAR.** e300 / bound = 1.67 and 0.85; neither "both < 1" nor "both ≥ 2".
  - In dry10, kdall's error at 300 s is below the bound. That is only possible for a biased estimator on this path.
  - In both cells, kdall reaches 50 m much earlier than the bound does (T50 0.76 and 0.49 of the bound). Its error grows fast at first, and its later accuracy comes from the cancellation (ENV-H).
- **Q2 headroom: LARGE.** khgm's e300 is 2.58 and 2.14 × the bound. A correct-model, honest filter could be at least 2 × more accurate than khgm at 300 s. It would reach 50 m 1.6–2.2 × later than khgm (T50 / bound 0.45, 0.63), and 1.3–2 × later than kdall.

## Other readings

- E0 is 4–5 × the bound in turbulence, and 5.6 × in steady 5 m/s wind.
- The bound depends little on t_loss: 300 s values of 97 / 81 / 76 m (dry05) and 164 / 145 / 137 m (dry10) for t_loss 120 / 360 / 600 s.
- With a drifting mean wind (0.01 m/s²), the bound is much looser (dry05 342 m, dry10 379 m at 300 s). All filters fall below it, because the ENV truth's mean does not drift. This setting is not the ENV truth and is reported only as a sensitivity. It shows that the bound is set by what the filter must assume about the wind.

## What it means

- The limit for this path in turbulence is set by the gusts, not by the drag. A correct gust model in the filter is worth about 2 × in e300 and 1.3–2 × in T50 over today's best (kdall, khgm), while staying honest.
- kdall's late-branch accuracy is near the bound, or below it in dry10, only through its biased drag scale. Its early error growth is far worse than the bound.
- Together with OBS-K (MODEL-BIAS) and ENV-F (gust intensity × 4 removes the inflation), this points the estimator work at the **turbulence model inside the filter**: the gust intensity and correlation, and their interaction with the drag. Neither excitation nor drag identification is the target.

Limits: OU turbulence in the bound, synthetic winds only, 8-seed ENV-G medians (no CI on the ratios).

No next stage is started. The result goes to the user.
