# PV criteria: early read — the honest flyer against the competitors (Octave pilot)

Written 2026-12-03, before any PV flight. The user: "là m định lmj" → the plan: stop the internal 1 % gap (DX: no single
defect found), measure what the paper needs — ours (honest) against the competitors.

## Flights (Octave, full simulation; set `pv`)

- Segments: the 8 RQ / RQ2 dev segments 92754, 92757, 92790, 92769, 92758, 92761, 92768, 92777 (dev seeds).
- Ours: e2c + KM (`kd_meas` 'inflate'), the YC mission with the figure-eight half width 60 m, straight only — the RQ /
  DX honest flyer. For 92757, 92777, 92761, 92768 the DX2 rev. 2 flights are reused (same settings; the state log
  does not change the flight); 4 new flights for the rest.
- Competitors: e0p (PX4-style E0), iaer (IAE-R), vbt (VB(s), RN's strongest) on the NM mission as published, as
  `s3_cells('rn')`. 24 flights.
- Read: `ap_export(dir, csv, [100 200], 'entry', prefix)` — L\*_W from the final entry (true error first above W/2),
  censoring and NEES60, per flyer.

## Labels (fixed now)

r_W(seg) = L\*_W(ours) / max over the 3 competitors of L\*_W.

| label | condition | next |
|---|---|---|
| **PV-lead** | W 200: r ≥ 1 on ≥ 6 of 8 and median r ≥ 1.2; ours NEES60 ≤ 2.1 on ≥ 6 of 8 | RN revision 3 (ours = e2c + KM), §49 / §48 to MATLAB |
| **PV-behind** | W 200: r < 1 on ≥ 4 of 8 | STOP, to the user: the honest flyer does not beat the competitors |
| mixed | otherwise | reported; RN on 150 segments decides (8 are too few) |

W 100 reported the same way (logged, not a label).

## Limits

- 8 segments, picked for RQ (not random); a pilot, never a paper number.
- Ours with a fixed 60 m loop (as RQ), not the self-sized loop (CF method 2, pending §49).

## Result (2026-12-03, Octave, `experiments/p2/pv_eval.m`)

28 new flights (4 ours, 24 competitors), no error; ours on 92757 / 92777 / 92761 / 92768 = DX2 rev. 2 files.
L\*_W in m from the final entry; r = ours / best competitor.

| seg | W100 ours | e0p | iaer | vbt | r_100 | W200 ours | e0p | iaer | vbt | r_200 | NEES60 ours |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 92754 | 258.8 | 161.9 | 164.2 | 134.3 | 1.58 | 362.6 | 283.2 | 210.7 | 210.1 | 1.28 | 1.42 |
| 92757 | 367.0 | 98.4 | 90.6 | 82.4 | 3.73 | 600.7 | 234.8 | 156.5 | 168.3 | 2.56 | 1.05 |
| 92790 | 1509.0 (censored) | 200.4 | 148.1 | 161.7 | 7.53 | 1509.0 (censored) | 345.8 | 129.8 | 144.5 | 4.36 | 0.06 |
| 92769 | 254.1 | 188.0 | 216.2 | 223.8 | 1.14 | 384.4 | 225.3 | 360.4 | 366.3 | 1.05 | 6.47 |
| 92758 | 385.6 | 134.1 | 131.4 | 135.9 | 2.84 | 586.0 | 216.4 | 281.1 | 282.1 | 2.08 | 0.36 |
| 92761 | 448.5 | 94.2 | 102.4 | 110.9 | 4.04 | 754.7 | 144.3 | 185.9 | 191.4 | 3.94 | 1.35 |
| 92768 | 755.5 | 229.3 | 228.6 | 223.0 | 3.30 | 915.2 | 507.2 | 615.0 | 615.4 | 1.49 | 0.19 |
| 92777 | 301.1 | 337.3 | 149.8 | 146.8 | 0.89 | 482.3 | 454.2 | 250.3 | 272.3 | 1.06 | 2.62 |

- W 200: r ≥ 1 on 8/8, median r 1.78; NEES60 ≤ 2.1 on 6/8 → **PV-lead**.
- W 100 (logged): r ≥ 1 on 7/8, median 3.07.

Read (not part of the label):
- The margin is thin on 92769 (1.05) and 92777 (1.06), and those are the two where ours is over-confident (NEES60
  6.47, 2.62). On 92790 / 92768 it is very cautious (0.06, 0.19). So "honest" holds on average, not per segment.
- Ours flies its own mission (the 60 m loop before the final pass); the competitors fly NM as published. The win
  mixes the method and the mission. RN revision 3 needs the row that separates them (a competitor with the same loop,
  or ours without it), else the paper cannot say which part wins.
- 8 hand-picked dev segments; a pilot, not a paper number.

STOPPED: next per the label is RN revision 3 (ours = e2c + KM as a setting, plus the separating rows), then §49 / §48
on MATLAB — awaiting the user.
