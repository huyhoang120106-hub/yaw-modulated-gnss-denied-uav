# G3f result: E1h against the nine competitor flyers, under the real coloured vibration

- Criteria: `G3f_criteria.md` (7c3b0f9), final after its pilot.
- 3000 flights on the user's MATLAB, dev block E (92401–92450).
- Output: the user's console (2026-11-17), summarised here.
- No file is missing. 210 flights were infeasible (moderate wind).

## Decisions (by the fixed rules)

- **DECISION G3f (safe distance L*): FAIL.**
  - Decision cells passing: 2 of 4 at W 20, 3 of 4 at W 50.
  - Low-vibration cells not below the best: 1 of 2.
- **DECISION G3f-guaranteed (honest 95 % safe distance L̂): FAIL.**
  - Decision cells above the best: 3 of 4 at W 20, 2 of 4 at W 50.

## A. Safe distance: E1h against the best competitor of the cell

HL [95 % CI]:

| cell | W 20 | W 50 | best competitor |
|---|---|---|---|
| light, low | 0.84 [0.69, 1.05] | 0.79 [0.60, 1.03] | IAE-R |
| moderate, low | **0.87 [0.73, 0.99] below** | **0.80 [0.66, 0.97] below** | VB / IAE-R(s) |
| light, mid | **1.26 [1.03, 1.63]** | **1.28 [1.08, 1.63]** | IAE-R(s) / IAE-R |
| moderate, mid | 0.99 [0.89, 1.11] | 1.11 [0.92, 1.38] | IAE-R(s) |
| light, high | **1.38 [1.17, 1.67]** | **1.46 [1.22, 1.74]** | IAE-R(s) |
| moderate, high | 1.06 [0.93, 1.25] | **1.23 [1.06, 1.47]** | IAE-R(s) / VB(s) |

**Against the other competitors (mid / high vibration):**
- E0 (PX4-style): ×5.4–9.9;
- A2: ×44–68;
- Crocoll: ×9–18;
- IAE-Q: ×2.2–3.0.

**Losses of control** (mostly speed faults, the vehicle not flying the mission):

| flyer | losses |
|---|---|
| E0 | 121 |
| Crocoll | 190 |
| IAE-Q | 148 |
| IAE-Q(s) | 196 |
| A2 | 45 |
| E1h | 13 |
| IAE-R, IAE-R(s), VB, VB(s) | 3–6 each |

## B. Guaranteed safe distance: E1h against the best competitor

**Miss rates on the validation halves:** 1.7–7.5 % (E1h 6.8 %). The cross-fitted calibration is near, but not always within, 5 %.

| cell | W 20 | W 50 |
|---|---|---|
| light, low | 0.64 [0.56, 0.74] | 0.73 [0.61, 0.88] |
| moderate, low | 0.60 [0.57, 0.65] | 0.66 [0.62, 0.70] |
| light, mid | **1.28 [1.14, 1.45]** | **1.45 [1.26, 1.68]** |
| moderate, mid | 1.02 [0.97, 1.08] | 1.01 [0.94, 1.10] |
| light, high | **1.78 [1.62, 1.95]** | **1.49 [1.30, 1.68]** |
| moderate, high | **1.33 [1.23, 1.44]** | 0.96 [0.89, 1.05] |

## Reading

- **In light wind at the vibration of real healthy vehicles (mid, high), E1h is clearly the best:**
  - +26–46 % safe distance;
  - +28–78 % guaranteed distance, over the best of the nine.
- **In moderate wind it ties the best adaptive filters** (IAE-R, VB-AKF), with one cell clearly ahead (high, W 50).
- **At the low vibration it is behind IAE-R / VB-AKF:**
  - −13 to −20 % safe distance, significant in moderate wind;
  - −27 to −40 % guaranteed distance.
- E0, A2, Crocoll and IAE-Q fail under the real vibration. Most of their flights do not even fly the mission.

## Cause hypotheses (not tested; nothing fixed)

- **Low vibration.**
  - E1h's noise statistic (Δa)²/2 is too small for the low-passed vibration of some quiet vehicles (RV2: q up to 3 for vehicle 3), so its R is too small there.
  - IAE-R / VB-AKF learn R from their innovations, which include all error sources.
  - V3's block fusion (E1k) was +17–40 % exactly there. OHR found the remaining headroom there too.
- **Moderate wind.**
  - E1h's measured gust model approaches the default in moderate wind (σ per step 0.030 against 0.039; SC).
  - Its advantage from the gust model shrinks, and the shared noise handling dominates.
- **Guaranteed distance** follows the safe distance. Its calibration is near 5 % but not always within; the 2-fold halves have about 150 flights each.

## What it means / next step (to the user)

- The claim "better than every competitor" does **not** hold everywhere. It holds in light wind at the typical vibration; it is a tie in moderate wind and a loss at the low vibration.
- **Options:**
  - (1) report as is, honestly;
  - (2) improve E1h where it loses (low vibration: an innovation-aware or block-fused noise handling), then a new comparison on a fresh block.
- **Block E is used.** A new comparison needs a fresh block (92471 on; 93200 is the limit).
