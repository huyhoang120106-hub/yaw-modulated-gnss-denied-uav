# OS result: the room is the DRAG (strong wind, W 100 and 200); 2026-12-01

- Criteria: `OS_criteria.md` (6843fb3, before any flight). Data: `lh_features.csv` from the user's MATLAB (300 OS flights plus everything before). Output: `OS_output.txt`.
- **Decision (strong wind at W 100 / 200): DRAG, DRAG** → the next fix is the drag.

## What the numbers say (verified)

**1. In strong wind, the drag alone holds all of O-init's room.**

| W | O-drag / E2 v2 | O-init / E2 v2 | drag's share |
|---|---|---|---|
| 100 | 1.58 [1.29, 1.90] | 1.57 [1.36, 1.85] | 1.01 |
| 200 | 1.44 [1.22, 1.73] | 1.44 [1.26, 1.66] | 1.01 |

- W 50: 1.31 against 1.38.
- Moderate wind: DRAG too at W 50 and 100 (1.21 against 1.14–1.15).

**2. The truth state at the loss alone makes E2 v2 WORSE** (O-state / E2 v2 = 0.56–0.92 everywhere). E2 v2's wind and bias at the loss are consistent with its own (wrong) drag model. Replacing them by the truth while the drag stays wrong breaks that consistency.
- Consequence: V3's "state at the loss" diagnosis (TD) pointed at a symptom. The cause of the strong-wind tail is the drag model.

**3. Light wind** has no clear single part (NEITHER), and the room there is smaller.

## Next

Measure E2 v2's drag calibration error against the truth drag law (both are in the result files: `e1cal`, `params.truth_D1/D2/m_truth`). Per class: at which airspeeds and by how much. Then design the drag fix with its own criteria.
