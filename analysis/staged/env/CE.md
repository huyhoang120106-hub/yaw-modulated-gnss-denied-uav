# CE result: the ceiling on G3f's own flights (diagnosis)

- Criteria: `CE_criteria.md` (254f306).
- User's MATLAB, 600 oracle flights paired with G3f's.
- Output: `CE_output.txt`.
- "Missing 21 per flyer" means 7 seeds × 3 moderate cells with no usable wind record. It is the same for every flyer, as in G3f (43 moderate flights per cell).

## Answers

**1. There is room to win everywhere.**
- The ceiling is above the best competitor in every cell. The ceiling / best ratio is 1.28–1.83, and its CI lower bound is above 1 everywhere.
- ROOM in 4 cells; UNCERTAIN in moderate wind at mid and high vibration (W 20 lower bounds 1.06–1.07).
- No competitor is at the ceiling, and none flies beyond E1h's ceiling.

**2. At mid and high vibration, E1h is at or near its ceiling.**
- Light wind: ceiling / E1h 1.02–1.19.
- Moderate wind: 1.16–1.38.
- **That is why it wins there:** it reaches the ceiling, the competitors do not.

**3. At low vibration, E1h is far from its ceiling.** The ceiling / E1h ratio is 1.8–2.4.
- **The state at the loss** (wind, bias, tilt) is the larger part: ceiling / drag 1.44–1.83.
- **The drag** is the smaller part: drag / E1h 1.14–1.30.
- By the fixed labels:
  - moderate wind, low vibration: STATE at W 20, DRAG + STATE at W 50;
  - light wind, low vibration: not significantly behind (CI upper bound 1.05 / 1.03), but the same pattern.

## Hypothesis for the root cause (to check, not tested)

**The claim.** At low vibration, E1h's measurement noise (its own vibration statistic) is small. The residual of the drag model is then dominated by **model error**: drag-law mismatch, gusts and dynamics the model does not have. E1h's R contains no model error, so E1h over-trusts the drag fusion. Its wind, bias and tilt at the loss are pulled off.

**Why IAE-R / VB fit this.** They learn R from the innovations, which contain the model error, so their R is larger there.

**Why this was never checked before.** SC's "the same R learned by all three" was measured at **mid and high vibration only** (SC's cells). At low vibration it was never checked.

## Check (no flight; next step)

Run `sc_summary` over G3f's files with G3f's six cells (`sc_summary([], 'g3f', [], @g3f_cells)`). Per cell, it prints for E1h, IAE-R, IAE-R(s), VB and VB(s):
- the accelerometer R each used at the loss;
- the wind error at the loss (E1h);
- the velocity error at the loss;
- the gust model;
- the position std at 60 s.

**The hypothesis is supported** if, at low vibration only, E1h's R is clearly below IAE-R's and VB's while at mid and high vibration they agree.

Then a change is designed against it, with its own criteria.

## R check result (`CE_R_output.txt`): the hypothesis is not supported

**At low vibration, E1h's R at the loss is close to the competitors'.**
- E1h: std 0.170–0.171 m/s².
- IAE-R and VB: 0.180–0.195 m/s².
- At mid and high vibration E1h's R is slightly larger than theirs.

**The wind error at the loss is similar**, and E1h's velocity error at the loss is slightly larger.

**The clearest difference is the gust model, in every cell.**
- E1h measures smaller and faster gusts: per-step std 0.020–0.032, τ 5.5–11 s.
- The competitors keep the nominal values: 0.037, 16.5 s.

Next: ablation (`AB_criteria.md`).
