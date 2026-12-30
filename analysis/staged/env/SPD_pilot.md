# Speed pilot: does flying faster after the loss win decisively? (Octave, 2026-11-30; pilot, not judged)

**Question (user, 2026-11-30: "tốc độ bay đâu cần cố định").** Is the speed a lever, and is it a lever for E2 v2 only?

**Flights.** 3 dev segments (seeds 92651 light, 92701 moderate, 92751 strong), E2 v2 (`e2o`) and VB(s) (`vbt`) at 5 m/s
(the mission speed) and 10 m/s. E2 v2 at 5 m/s reuses the S3b Octave pilot file. `c.speed` changes the speed of the
whole mission, before the loss too. No 10 m/s segment was infeasible. Output: `SPD_pilot_output.txt` (script
`scratchpad/spd/peek.m`: L\* = distance until |e| > W/2; stop = own 95 % bound reaches W/2; danger as `SD_criteria.md`).

| seed | flyer | L\* W20, 5 → 10 m/s | own stop W20 | L\* W50 | own stop W50 |
|---|---|---|---|---|---|
| 92651 | E2 v2 | 38 → 113 | 47 (danger) → 102 | 82 → 201 | 143 (danger) → 277 (danger) |
| 92651 | VB(s) | 53 → 83 | 43 → 94 (danger) | 109 → 168 | 93 → 211 (danger) |
| 92701 | E2 v2 | 76 → 157 | 50 → 104 | 128 → 222 | 107 → 249 (danger) |
| 92701 | VB(s) | 61 → 143 | 40 → 93 | 174 → 308 | 85 → 182 |
| 92751 | E2 v2 | 68 → 169 | 51 → 93 | 142 → 238 | 108 → 195 |
| 92751 | VB(s) | 90 → 220 | 45 → 91 | 142 → 252 | 96 → 188 |

## Findings (3 segments: whether the idea is worth pursuing, nothing more)

- **Faster flies farther, for both flyers.** L\* at 10 m/s / at 5 m/s: E2 v2 1.7–3.0, VB(s) 1.5–2.4. The time to
  L\* stays about the same (8–36 s at either speed), so the error grows with time, not distance.
- **The gain is not E2 v2's.** The own-bound stop distance at the same speed is nearly the same for both flyers
  (W20 at 10 m/s: 102 / 104 / 93 m against 94 / 93 / 91 m). Speed is a mission setting any flyer can use.
- **Danger rises at 10 m/s, W50:** E2 v2 2 of 3, VB(s) 1 of 3 (at 5 m/s: E2 v2 1 of 3, VB(s) 0 of 3).

## Hypotheses (not checked)

- H-s1: E2 v2's W50 danger at 10 m/s comes from the drag-model error (estimator D2 ±15 % off truth), which grows
  with airspeed and enters its observed wind. Check: |e| and r95 at the W50 stop vs airspeed, E2 v2 vs E2.
- H-s2: with every flyer at its best fixed speed (the fair rule in `decisions.md`), the ratios of SD stay where they
  were (0.82–1.09). Check: SD at 10 m/s on the 150 segments for all flyers (about 900 flights).
