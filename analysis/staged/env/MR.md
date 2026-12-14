# MR result (development, no gate; dev block H, 92551–92600; `MR_output.txt`)

Read as fixed in `MR_criteria.md`. 6 flyers × 6 cells × 50 seeds, no file missing.

## 1. The return

- **Nose held (manoeuvre 0) is as good as or better than nose turned (1) for every flyer.**
  - E1hd at W 20: held 0.80–0.92 safe, turned 0.69–0.82.
  - IAE-R(s) is hurt most by the turn: 0.11–0.70 turned against 0.73–0.88 held.
  - VB and VB(s) are the least sensitive to the turn.
- At W 50 every adaptive flyer comes back safely in nearly all flights when it holds the nose (0.96–1.00).
- E0 (PX4) is often not back safely: 0.02–0.07 at W 20 at mid and high vibration. It re-enters in only 46–94 % of flights.

## 2. The re-learning leg

- Median T_relearn: 68–77 s in light wind, 83–105 s in moderate wind. Every adaptive flyer settles before the 180 s cap.
- E0 reaches the cap (180 s) at mid and high vibration: its wind estimate does not settle.

## 3–4. Does the second pass go farther than the first? (L*₂ / L*₁)

- Mostly level: most CIs contain 1 (0.88–1.22).
- Above 1 with the CI above 1 in moderate wind only: E1hd at low vibration W 50 (1.22), IAE-R(s) (1.12–1.31) and VB (1.15) at mid vibration.
- E0 gains most (up to ×2), from a low start, and only on the flights it re-entered.
- So returning and re-learning makes the vehicle **safe again**. It adds little range, because every adaptive filter was already converged before the first loss.

## 5. Second pass: E1hd against the others (L*₂)

E1hd has the largest median L*₂ in every cell and both W.

| cell | W 20: E1hd / best | W 50: E1hd / best |
|---|---|---|
| light, low vib. | 1.14 [0.98, 1.36] | 1.19 [0.98, 1.45] |
| moderate, low vib. | **1.17 [1.01, 1.37]** | 1.19 [0.99, 1.49] |
| light, mid vib. | **1.33 [1.04, 1.57]** | **1.30 [1.07, 1.61]** |
| moderate, mid vib. | 1.04 [0.92, 1.24] | 1.02 [0.90, 1.15] |
| light, high vib. | **1.28 [1.07, 1.53]** | **1.30 [1.06, 1.67]** |
| moderate, high vib. | 1.12 [0.91, 1.36] | **1.33 [1.12, 1.51]** |

- Bold: the CI lower bound is above 1. That is **6 of 12**. E1hd is below nowhere (lowest lower bound 0.90).
- "Best" is the competitor with the largest median in that cell, chosen afterwards. That is the hardest comparison for E1hd.
- Moderate wind at mid vibration is level again, as in the RD decision.
- **E1hd / E0 (PX4): ×1.6–7.4**, every CI above 1. These pairs cover only the flights E0 re-entered (23–47 of 50). Its worst flights are left out, so the ratio favours E0.

## Disclosed

- In moderate wind 5 seeds have no first-pass record for every flyer (n = 45). That is a property of those seeds, not of a flyer. Not yet checked; the hypothesis is a loss of control before the loss, as G3d.
- Development seeds, N = 50: no decision is drawn here.

## What follows (to be confirmed by the user)

- The return manoeuvre for the next stages: **nose held**, by this reading.
- The return rule and the safety map for the second pass, with their own criteria.
- Then a decision on fresh seeds, N = 200.
