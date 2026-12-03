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
