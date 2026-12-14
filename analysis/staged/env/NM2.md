# NM step 2 result: E1 against the competitors on the final pass (development; dev block I, 92601–92650; `NM2_output.txt`)

Read as fixed in `NM_criteria.md` (item 4). 8 flyers × 6 cells × 50 seeds, no file missing. Best = the competitor with the largest median in that cell and W, chosen after the fact (the hardest comparison for E1).

## E1hd / best competitor (paired HL, 95 % CI)

| cell | W 20 | W 50 |
|---|---|---|
| light, low vib. | 0.97 [0.86, 1.11] (IAE-R) | 1.04 [0.96, 1.25] (VB(s)) |
| moderate, low vib. | 0.99 [0.91, 1.10] (IAE-R(s)) | 1.04 [0.93, 1.16] (IAE-R(s)) |
| light, mid vib. | **1.17 [1.04, 1.32]** (IAE-R) | **1.27 [1.12, 1.54]** (VB(s)) |
| moderate, mid vib. | 0.98 [0.84, 1.11] (IAE-R(s)) | 1.11 [1.00, 1.22] (IAE-R(s)) |
| light, high vib. | 1.05 [0.93, 1.24] (VB) | **1.27 [1.10, 1.60]** (VB) |
| moderate, high vib. | 1.07 [0.95, 1.24] (IAE-R(s)) | **1.36 [1.22, 1.51]** (VB) |

- **Above the best in 4 of 12** (+17–36 %), one more at the limit (moderate, mid, W 50: lower bound 1.00); **level in the other 7; below nowhere.**
- **Low vibration (both winds): level** with IAE-R / IAE-R(s) / VB(s).
- **W 20 at mid and high vibration in moderate wind: level** with IAE-R(s).
- The wins are at mid and high vibration, mostly at W 50.
- **E1hd / E0 (PX4): ×1.17–4.0, every CI above 1.** E0 often does not reach the final pass at mid and high vibration (60–80 %); its pairs cover only the flights it flew, so the ratio favours E0.
- E1hdc gives the same picture (0.91–1.30); the variant choice changes nothing here.

## What the rehearsals do against the competitors (E1h / best)

| | W 20 | W 50 |
|---|---|---|
| low vibration | 0.81–0.83 (**below**) | 0.84–1.05 |
| mid / high vibration | 0.77–1.09 | 0.94–1.44 |

- **Without the rehearsals E1h is below the best competitor at low vibration and in moderate wind at W 20** (0.77–0.91, CI below 1 in 5 points).
- The rehearsals lift E1 to parity there and to clear wins at mid and high vibration.
- So E1h's own blocks (noise awareness, gust measurement) lose to IAE / VB at low vibration; AB found the same before (the gust measurement hurts at very low vibration).

## Hypotheses (not tested; nothing changed)

- **H1, low vibration:** IAE-R / IAE-R(s) learn R from the innovations, which also carry the drag and wind model error; at low vibration that model error dominates, and the innovation-based R is the better weight. E1h's R comes from the raw vibration, blind to model error (`LIT_competitors.md`, C1 / C2).
- **H2, W 20:** the safe distance at W 20 (60–110 m, 12–22 s) lies mostly before the learned drift matters; the rehearsals' advantage grows with the distance (W 50).
- **H3, room:** unknown on this mission. The ceiling of the final pass (an oracle with the true state at the entry) has not been measured; earlier (CE2 / CE3, other design) the ceiling over E1hd was ×1.0–1.36.

## What follows (to be confirmed by the user)

1. The ceiling of the final pass on the level cells (oracle), to tell "no room" from "room left".
2. If room: the low-vibration weakness (H1) is the target.
3. The safety map for the final pass.
