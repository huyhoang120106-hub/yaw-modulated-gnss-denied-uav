# OC result: PASS (diagnosis on the NM files; MATLAB, 2026-11-28)

Criteria: `OC_criteria.md` (reference revised after the pilot, before this run). Output: `OC_output.txt`. Seeds 92601–92650, all 2400 NM files present.

## Verdict by the fixed rule

**OC PASS: 5 of 5 one-step learners.** Each has ρ(60) ≥ 2 and ρ(60)/ρ_G ≥ 2 in at least 4 of the 6 cells:

| flyer | cells meeting the rule |
|---|---|
| E1h | 6 |
| IAE-R | 5 |
| IAE-R(s) | 5 |
| VB(s) | 5 |
| VB | 4 |

## What the numbers say

1. **Honest while GNSS is there.** ρ_G = 0.86–1.24 for every flyer except E0 (PX4) at mid and high vibration (1.49–1.85).
2. **Overconfident after the loss, more so with time.**
   - At 60 s, ρ is 2–20 for the one-step learners in 5 of the 6 cells.
   - **The worst is moderate wind:**
     - IAE-R: 7.6–19.5;
     - VB and VB(s): 6.4–15;
     - E1h: 6.4–14.7.
   - In 61–87 % of those flights NEES(60) > 5.99, where a consistent filter would have 5 %.
   - **Light wind at high vibration is the exception:**
     - IAE-R, VB and VB(s) are at 0.9–1.4 there;
     - IAE-R(s) is at 1.87 and E1h at 3.06.
3. **The competitors' covariance does not follow the conditions.**
   - Their √trace P at 60 s is 58–64 m in every cell.
   - Their true median error at 60 s ranges from 51 to 232 m.
   - E1h's covariance is tighter (21–40 m) for errors of 40–118 m.
4. **The rehearsal flyers are close to honest.**
   - E1hd and E1hdc have ρ(60) = 0.36–2.29: the drift learned over whole rehearsals sets their covariance after the loss.
   - At light wind and high vibration they are pessimistic (0.36 / 0.60).
5. **Logged (H1).**
   - The competitors are not more overconfident at low vibration than at high: ratio 0.66–1.07.
   - E1h is (2.29).
   - So the competitors' parity at low vibration is not explained by their consistency.

## What this does and does not show

- **It shows:** the one-step learners do not know their error over an outage. Their covariance is right on one step and far too small over a minute. That is the gap the proposed direction targets.
- **It does not show** that a filter which knows its long-horizon error flies a better final pass. Covariance is not the mean error.
  - E1hd's covariance is already close to honest, yet its L* is level with the best competitor in 7 of 12 points.
  - Its rehearsals only set P after the loss (and the gust model). They do not change how the filter weighs its drag and wind model against GNSS before the loss.
  - Whether learning the process noise from multi-step drift during the GNSS phase moves the mean (wind and drag at the entry, hence L*) is still open.

## Next (to the user)

Not started:
1. a literature check of the idea (multi-step / outage-length noise identification);
2. a room check: is there a process-noise setting for E1h's drag and wind states (a fixed grid, oracle for this check only) that gives a longer L* on the final pass? If no setting helps, learning that setting cannot help either.
