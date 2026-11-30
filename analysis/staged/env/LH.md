# LH result: no long-horizon edge over EVERY competitor (by the fixed rule); 2026-11-30

- Criteria: `LH_criteria.md` (4b00298, before the data). Data: `lh_features.csv` from the user's MATLAB; its L20 / L50 equal AP's. 115 common segments.
- Output: `LH_output.txt`.

## Verdict

| label | W 20 | W 50 | W 100 | W 200 |
|---|---|---|---|---|
| safe | yes | yes | yes | yes |
| beats all | no | no | no | **yes** |
| decisive | no | no | no | no |
| safer as shipped | no | no | no | no |

- **grow: yes.**
- **LH decision: no long-horizon edge over every competitor** (the rule needs "all" at W 100 too).

## What the numbers say

**1. The true tracking distance gap grows with the horizon.** Median L\*, E2 v2 against the best competitor:

| W | E2 v2 | best competitor | ratio | E2 v2 / VB |
|---|---|---|---|---|
| 20 | 85 m | 74 m | 1.15 | |
| 50 | 152 m | 128 m | 1.19 | |
| 100 | 262 m | 187 m (IAE-R(s)) | 1.40 | |
| 200 | 499 m | 347 m (IAE-R(s)) | 1.44 | 1.83 |

**2. With the same fair calibration for everyone**, E2 v2's safe distance over the closest competitor grows from 0.83 (W 20) to 1.12 [1.03, 1.20] (W 200):
- it beats all five only at W 200, and by little;
- in light and moderate wind at W 200: 180–189 m against 152–155 m;
- in strong wind: equal, about 150 m. **The strong-wind tail again.**

**3. With each filter's own bound as it comes:**
- E2 v2 goes 1.39–2.19× farther than the adaptive filters at W 100, and 1.69–3.16× at W 200 (5.4–5.9× for E0).
- **But no one is safe this way:** E2 v2's danger is 30–36 %, the adaptive filters' 36–73 %, E0's 85–86 %.

**4. E0 (PX4-style)** is beaten decisively at every W: fair 2.0–3.5×, own bound 2.6–5.9×.

## Hypotheses

- **H1:** the strong-wind tail (TD) caps E2 v2's fair safe distance. E2 v3 (V3, the loss smoothing) targets it; LH is re-run with E2 v3 if V3 passes.
- **H2:** E2 v2's own-bound danger (11 % at W 20, 30–36 % at W 100–200) despite ρ(60) ≈ 1 in light / moderate wind:
  - the danger counts **any** crossing before the stop (a first passage), not one time;
  - and strong wind is overconfident (ρ ≈ 3).
  - Check: own-bound danger per class.
