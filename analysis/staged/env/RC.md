# RC result: ROOM (2026-11-29; MATLAB; NM seeds 92601–92650)

Criteria: `RC_criteria.md` (5c7b6f5, pilot d672b54). Output: `RC_output.txt`. All 1500 files present.

## Verdict by the fixed rule

**RC ROOM.**
- The setting chosen on half A is **e1hqw10**: E1h with the mean-wind random walk ×10, i.e. q = 0.1 m/s/√s instead of 0.01.
- On half B it beats E1h in 11 of 12 points, with a median HL of 1.21.

## What the numbers say

1. **The wind channel is the room; the velocity channel is not.**
   - Wind ×3, ×10 and both ×3: median HL against E1h of 1.20–1.22 on all 50 seeds, consistent between the halves.
   - Velocity ×3: 1.00. Velocity ×10: **0.92**, worse.
2. **One number changed in E1h moves it past the competitors.** e1hqw10 against the best competitor (all 50 seeds, paired HL with 95 % CI):
   - **above, CI above 1:** in 8 of 12 points (+17 to +55 %): light wind in every vibration group at both W, and moderate wind at W 50 for mid and high vibration;
   - **level:** moderate wind at low vibration (0.96–1.02), and at W 20 for mid vibration (1.03);
   - **borderline:** moderate wind, high vibration, W 20 (1.09 [1.00, 1.22]).
   - It is level with or above E1hd almost everywhere (0.96–1.28), without rehearsals.
   - NM step 2's E1hd was above the best in 4 of 12.
3. **Consistency follows the room.**
   - ρ(60) falls from 3–15 (E1h) to 0.36–0.86 in light wind (honest to pessimistic) and to 1.97–5.08 in moderate wind (still overconfident).
   - So ×10 is about right for light wind and **too small for moderate wind**. One fixed value cannot fit every wind: the case for learning it per flight (E2).

## What this does and does not show

- **It shows:** the process noise of the mean wind is where L\* was lost. The one-step learners and E1h leave it at a nominal value that is about 10× too small for measured-like winds.
- **It does not show a method.**
  - e1hqw10 is a constant chosen with the outcome known (an oracle-style room check).
  - The method is E2, which must find the value in flight.
  - The S3 pilot's E2 found q = 0.10–0.12 m/s/√s on its own (two flights; not a result).
- **The truth here** is NM's (Dryden moderate wind driven by measured statistics, MoTUS light wind), not the new segment bank.

## Next (S3, before its run)

- **e1hqw10 enters S3 as a reference flyer:** the best fixed value from RC.
- S3 then answers whether learning q per flight (E2) beats the best constant. This matters most in moderate wind, where ×10 is still overconfident.
- The addition is made before any S3 flight and disclosed in `S3_criteria.md`.
