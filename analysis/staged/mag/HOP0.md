# HOP0 result — pure-IMU drift after a rest (criteria `HOP0_criteria.md`, commit 94a4ffc)

Run 2026-12-13, local Python (log analysis, no flight simulation), `experiments/mag/hop0_px4logs.py`, 80 public
Pixhawk 4 quadrotor logs (seed 92953); 24 had a usable liftoff (56 without ≥ 4 s landed before liftoff or without
30 s of GNSS-aided position after it). Per-log table kept in the scratchpad only. One mechanics fix before the run
(landed duration read from the run of `landed` = 1, not from the previous 1 Hz message), checked on logs outside
the sample.

| after liftoff | error median | error p80 | distance travelled (median) |
|---|---|---|---|
| 10 s | 0.9 m | 2.6 m | 0.2 m |
| 20 s | 3.9 m | 11.4 m | 0.4 m |
| 30 s | 11.0 m | 31.0 m | 0.7 m |

**Verdict: WEAK** (rule: GO if median ≤ 5 m and p80 ≤ 10 m at 20 s; median 3.9 m passes, p80 11.4 m does not).

Hypotheses only (no change made):
- H-short: the error grows about as t² to t³ (gyro-bias and tilt terms), so hops of about 10 s would stay inside
  ±10 m (p80 2.6 m at 10 s here). Not judged: the 10 s horizon was reported, not the rule.
- H-tail: the large tails (4 logs > 20 m at 20 s) may come from a rest that was not still (motors spooling,
  ground handling) or vibration rectification in flight; the rest windows were not screened for motion.
- Caveat: most liftoffs here hover (median 0.4 m moved in 20 s), so the errors from flying fast (scale factor,
  misalignment under tilt) are not yet tested.
