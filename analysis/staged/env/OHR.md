# OHR result: how much gain is left in E1h, under the real vibration

- Criteria: `OHR_criteria.md`, final at 295b2f5 after its pilot (`OHR_pilot.txt`).
- Run on the user's MATLAB: 900 flights, dev block D, seeds 92351–92400.
- Output: `OHR_summary_output.txt`.
- No file is missing. 36 flights were infeasible.
- No loss of control by any flyer.

## Reading by the fixed rule

- **Drag oracle: SMALL / UNCERTAIN** (1 of 6 cells with headroom).
- **State oracle: SMALL / UNCERTAIN** (1 of 6 cells). This is the wind, the accelerometer bias and the tilt at the loss, once the drag is right.

HL ratio [95 % CI], W 20 / W 50; **bold** = CI lower bound above 1.15 at both W:

| vibration | wind | perfect drag / E1h | + perfect state at the loss / perfect drag |
|---|---|---|---|
| low | light | 1.10 [1.00, 1.25] / 1.11 [1.03, 1.21] | **1.46 [1.20, 1.76] / 1.44 [1.18, 1.76]** |
| low | moderate | **1.31 [1.18, 1.45] / 1.32 [1.21, 1.47]** | 1.27 [1.13, 1.45] / 1.40 [1.19, 1.68] |
| **mid (typical healthy)** | light | 1.01 [0.99, 1.06] / 1.03 [1.00, 1.16] | 1.26 [1.08, 1.45] / 1.03 [0.89, 1.23] |
| **mid** | moderate | 1.02 [0.99, 1.11] / 1.07 [1.00, 1.24] | 1.10 [1.01, 1.20] / 1.16 [1.03, 1.32] |
| high | light | 1.03 [1.00, 1.08] / 1.04 [1.01, 1.12] | 1.19 [1.05, 1.34] / 1.04 [0.95, 1.18] |
| high | moderate | 1.04 [1.00, 1.18] / 1.03 [0.98, 1.09] | 1.07 [0.98, 1.17] / 1.14 [1.01, 1.32] |

## What it means

- **At the vibration of typical and strongly vibrating healthy vehicles (mid, high), E1h is close to its ceiling** in both parts that can be measured with truth:
  - a perfect drag adds 1–7 %;
  - a perfect state at the loss adds 3–26 %, mostly around 10 %, with no cell clearly above 15 % at both W.
- **The remaining headroom is at the low vibration** (rare: 2–3 of 14 healthy vehicles):
  - the drag adds 31 % in moderate wind;
  - the state adds 27–46 %;
  - together about 1.6–1.8×.

  That matches V3, where the correct noise level (E1k) gave +17–40 % only there.
- **E1h's wind error at the loss is about 0.75–1.5 m/s (median)** even where its safe distance is near the ceiling. The accelerometer bias compensates it on the straight leg (OHR pilot). That is harmless with the heading held, but it matters for a turn after the loss (the return).

## Limits

- 2D, dev block D, N = 50.
- The oracles measure only what they set: the drag law and the state at the loss. The wind after the loss is unknowable.
- The noise handling cannot be measured by an oracle under coloured vibration (V3).
