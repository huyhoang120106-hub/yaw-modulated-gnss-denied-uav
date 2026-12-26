# AB criteria: ablation of E1h on G3f's own flights. Which part of E1h makes it lose at low vibration?

Fixed before any AB flight beyond the pilot. It follows CE, as part of the same diagnosis (user 2026-11-17: the algorithm must win, find the root cause first; "làm đi"). This stage is a **diagnosis, not a gate**.

## What CE and the R check found

**CE.** At low vibration, E1h is 1.8–2.4 times below its ceiling, mainly in the state at the loss (`CE.md`).

**The R check** (`CE_R_output.txt`): CE's hypothesis, that E1h's R lacks the model error, is **not supported**.
- At low vibration, E1h's R at the loss is close to IAE-R's and VB's: std 0.170–0.171 against 0.180–0.195 m/s².
- The wind error at the loss is similar: E1h 0.95 / 1.03 m/s against 0.88–1.16 for IAE-R and VB.
- E1h's velocity error at the loss is a little larger: 0.42 / 0.50 m/s against 0.36–0.48.

**The part that differs most is the gust model.** In every cell:
- E1h measures a gust intensity per step of 0.020–0.032 and a time constant of 5.5–11 s;
- the competitors keep the nominal 0.037 and 16.5 s;
- so E1h believes the stationary gusts are about 2.7 times smaller.

Whether this hurts only at low vibration is not known. That is what AB measures.

## The ablations (each is E1h minus one part; nothing else changes)

| flyer | what is removed |
|---|---|
| `e1hg` | the **gust measurement**: σ and τ stay nominal, as the competitors' (`gust_update` off) |
| `e1hn` | the **noise awareness**: the accelerometer R stays nominal (`noise_adapt` off) |

The third part, the in-flight drag calibration, is shared with the competitors (they are calibrated the same way, G3b), so it is not ablated.

## Flights (`ab_cells`, `ab_jobs`; set `ab`)

- G3f's 6 cells and **G3f's seeds 92401–92450**, paired flight by flight with E1h and the nine competitors.
- 2 × 6 × 50 = **600 flights** on the user's MATLAB.

## Reading (`ab_summary`; fixed now)

**What is computed.**
- L*_W as G3f (speed-fault rule included), W = 20, 50 m.
- Per cell and W: (E1h without the part) / E1h, and (E1h without the part) / best competitor. These are paired HL ratios with 95 % CIs.

**The effect of a part** in a cell and W:

| label | condition |
|---|---|
| **HURTS** | (without it) / E1h has its CI lower bound above 1 |
| **HELPS** | its CI upper bound is below 1 |
| **NEUTRAL** | otherwise |

**What follows.**
- A part that **HURTS at low vibration** is the root cause there. The change to E1h is designed against it, with its own criteria, and must keep that part's help where it **HELPS**.
- If neither part hurts at low vibration, the cause lies in the parts shared with the competitors, or in their interaction. Hypotheses only.

## Pilot (pilot seeds 92101–92102, light wind, mid vibration; `AB_pilot.txt`)

Purpose:
- both ablations fly;
- `ab_summary` runs on real files;
- the run time.
