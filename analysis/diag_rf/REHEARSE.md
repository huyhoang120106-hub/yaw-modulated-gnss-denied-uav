# Rehearsed outages: does a drone that has practised losing GNSS know better when to stop? (2026-12-30)
User: "nhung da du manh chua, neu nop chua du manh thi cung vay". **Exploratory, development vehicles only, no new flight, no filter changed.** Script `gap/rehearse.py`, output `gap/rehearse_output.txt`. The tables were read back first: E2 at scale 2.6 gives 4 lost and 10.11 s, as frozen in `RF_scales.json`.

**Idea.** While GNSS is still there, a second copy of the filter runs for a while without it. The drone sees how large its own bound should have been ("needed scale") in this flight, on this airframe, in this wind, and uses that for the real loss, together with what other drones showed.

**Data.** 373 outages of 103 vehicles (RF and SS development cuts). 253 outages of 80 vehicles have at least one earlier outage in the same flight, at least 60 s before; mostly one or two.

| +-10 m, at most 4 % lost | one scale for all | scale from the earlier outages | ratio (90 %) |
|---|---|---|---|
| E2 | 11.7 s | 13.4 s | 1.14 [1.04, 1.30] |
| E2, constant law | 11.7 | 12.8 | 1.09 [0.99, 1.24] |
| IAE | 10.3 | 11.8 | 1.15 [1.00, 1.25] |
| VB | 10.2 | 12.5 | 1.22 [1.03, 1.31] |
| Crocoll | 10.9 | 12.6 | 1.16 [1.03, 1.27] |
| PX4 | 9.3 | 11.7 | 1.26 [1.07, 1.34] |

- 42 % of the spread of the needed scale (log) belongs to the flight; an earlier outage and the next correlate 0.45, with two or more earlier ones 0.50.
- Trained on half of the vehicles and judged on the other half (200 splits), +-10 m: 11.6 s with 4.6 % lost against 13.3 s with 5.4 % lost. The gain is partly bought with more losses.
- **+-25 m: nothing for E2 (1.00 [0.87, 1.13]).**
- The error of E2 really stays inside +-10 m for 27.5 s on average, so a stop at 11.7 s wastes more than half.
- The weight 0.75 was chosen on the same data; the numbers are a hint, not a result.

**Helps every filter**, so the method, not E2, would be the new part.
**Prior art to respect:** Goodall uses simulated outages to tune the filter (`../staged/env/LIT_goodall.md`; that is why PLAN_v5 kept away from them). Two web searches found nobody who uses them to set a stop rule; not conclusive.
**Not known:** what more rehearsals give (one or two here), and whether it holds on new drones. Needs a run on development logs with many cuts per flight, rules first, then new blind vehicles.

**The project has used rehearsals before** (2D simulation, November; `../staged/env/NM.md`): used inside the filter to choose the gust model and remove a learned drift, they made the final pass 15-26 % longer in 7 of 12 cells and shorter in none. They were left when the user asked for one mechanism instead of an assembly of blocks, and because learning the filter noise from simulated outages is Goodall's published method; not because they failed. The use proposed here is another one: the filter stays as it is, the rehearsals only set when to stop.

**Judged since (2026-12-30, `../staged/env/REH.md`):** with up to 8 rehearsals per flight and rules fixed beforehand, E2 +-10 m 1.076 [1.019, 1.152], +-25 m 1.023 [0.926, 1.124]: STOP. The numbers above were the exploration's and were too hopeful.
