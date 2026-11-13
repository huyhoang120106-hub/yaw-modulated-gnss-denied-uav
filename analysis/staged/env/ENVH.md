# ENV-H result (diagnosis): INCONCLUSIVE, because V0 failed

Criteria: `ENVH_criteria.md` (revision 1, committed in dc17939 before any ENV-H result).

Raw outputs:
- `ENVH_summary_output.txt`: `envh_summary([], false)`.
- `ENVH_v0_output.txt`: `envg_summary` run on the ENV-H files, then `envh_v0.py`.

Run: 112 flights, Octave 8.4.0, seeds 92101–92108, 7 winds × {E0, kdall flying}, closed loop, 5 m/s, 300 s branch. No files are missing. One (cell, seed) pair is left out because a flight diverged before the loss, as in ENV-G.

## Checks

| check | condition | value | result |
|---|---|---|---|
| V0 reproduction (rev. 1) | per-cell E0 / kdall medians equal the committed ENV-G output | 3 mismatches in 2 cells, all E0 flying | **FAIL** |
| V1 the split explains the error | corrections share (3), kdall, T50, pooled ≤ 0.20 | 0.07 [0.02, 0.10] | PASS |

The rule fixed before the run says V0 FAIL → **INCONCLUSIVE**. No root is declared, and nothing below is a decision.

## The V0 mismatches

| cell | quantity | ENV-G (E0 / kdall) | ENV-H (E0 / kdall) |
|---|---|---|---|
| steady5 | median T50 [s] | 208 / 300 | 214 / 300 |
| steady5 | median e300 [m] | 77 / 21 | 69 / 21 |
| vk05 | median e300 [m] | 627 / 343 | 510 / 343 |

The rest matches exactly at the printed precision:
- **kdall flying**: every value in all 7 cells.
- **E0 flying**: the 5 other cells, including the 2 that use the rebuilt real-wind data (light: MoTUS; moderate: WFIP2), and in steady5 and vk05 the along-track error at 120 s, the speed ratio and the coverage.

Only late values of E0 flights differ (T50 near 200 s, error at 300 s), in two of the synthetic-wind cells (steady, von Kármán). The rebuilt wind data are therefore not the cause.

### Hypotheses (not tested, nothing changed)

- **H-a, floating-point differences amplified by the closed loop.** The reinstalled Octave / BLAS, or multi-threaded BLAS under heavy load (load about 20 on 4 cores), gives last-bit differences. The E0 closed loop is the less stable one, and over 300 s it amplifies them. This fits two facts: the early values match and the late values differ, and kdall, which drifts less, matches everywhere.
- **H-b, a different but deterministic arithmetic path** after the reinstall (library version, CPU instruction set). It would give the same pattern.
- **H-c, the new log changes the E0 flight.** Unlikely: the log only reads the state and the truth, and the kdall flights, which run the same code, all match. Still not excluded.

To tell them apart (not run):
1. Fly one affected E0 flight twice on this machine, with `OMP_NUM_THREADS=1`. If the two flights are identical, H-a with threading is excluded.
2. Fly it with the code at 4e69234 (no log) on this machine. If that matches ENV-H, H-c is excluded.

## Descriptive readings (not a decision, since V0 failed)

These are reported because the kdall flights, which the decision is read on, reproduce ENV-G exactly. They are not used to decide.

kdall flying, T50, pooled over the turbulent cells (39 flights), median share [95 % CI]:

| part | share |
|---|---|
| (1) air velocity | 0.38 [0.34, 0.41] |
| (2a) wind at the loss | 0.40 [0.36, 0.44] |
| (2b) wind change | 0.15 [0.11, 0.18] |
| (3) corrections | 0.07 [0.02, 0.10] |
| (0) initial | 0.01 [0.00, 0.01] |

- κ = 0.17: the parts cancel strongly.
- Wind tracking ρ = 0.17.

Under the fixed table, no share reaches 0.50, so the reading would be **"mixed → the user decides"**, even if V0 had passed.

E0 flying, same pooling (40 flights):
- the wind change (2b) is the largest part: 0.45 [0.41, 0.50] at T50 and 0.53 [0.50, 0.56] at 300 s;
- κ = 0.41;
- wind tracking ρ = −1.33, so E0's wind estimate after the loss moves away from the true change, which is worse than holding it.

What the readings suggest (to be checked, not concluded):
- **kdall** is accurate because two large errors cancel. Its air-velocity error (1) and its wind-at-loss error (2a) are each about 0.4 of the total, while the final error is only 0.17 of their sum. This is the ENV-F mechanism, measured directly: the inflated drag scale and the wind error at the loss are not separated in the GNSS phase. They are tied together, and kdall's accuracy depends on that tie holding after the loss.
- **E0** loses mainly to the wind change after the loss, and its wind state drifts the wrong way.
- So the two filters fail in different places. For kdall, a single "drag model" or "wind at loss" fix would break the cancellation. The candidate root is the **coupling of drag and wind** (one combined quantity is observable, not each part), not either part alone. This is a hypothesis for the user's decision, not an ENV-H result.

Per cell: see `ENVH_summary_output.txt`. kdall's calm and steady5 rows are NaN because its median flight never reached 50 m in 300 s.

## Status

ENV-H is INCONCLUSIVE (V0). Under the fixed table the descriptive kdall reading would also be "mixed", which hands the choice to the user. So no next stage is started automatically. The options are in the session report.
