# Less drift, longer flight? What sets the stop, and what a three-axis compass gives (2026-12-30, exploratory, development half of RF only)
User: "làm sao ít lệch hơn thì tất nhiên bay xa hơn rồi, vấn đề ở đấy". Scripts and output: `mag3/`. E2 v5 is unchanged; the RF test half was not touched.

1. **Less typical error does not buy much time.** The error of E2 grows about as t^1.77 (20 to 40 s): half the error gives 1.48 times the time.
2. **The stop is set by the worst tenth of the outages, not by the typical one.** Median time to +-10 m 25.2 s, worst 5 % 10.3 s (IAE 9.3, VB 9.4, Crocoll 9.7). That is why 37 % less error than IAE gives only 3 % more safe time (`RF.md` F4).
   In E2's worst 29 outages the error at 20 s is 30 m against 5.4 m in the others, and 76 to 83 % of them are also among the worst tenth of IAE, VB and Crocoll: a common cause (roll and pitch drift, `CAUSE.md`), not the filter.
3. **The PX4 port with the three-axis magnetometer fails less there** (18.9 m) than the same port with the heading only (28.8 m). The worst tenth is chosen on E2's own error, so part of this is chance.
4. **Test in the compiled port:** the magnetometer (3 x 3 matrix, offset, thrust term) is fitted on the flight before the cut, and after the cut its three axes replace the heading in E2. 287 outages, 103 vehicles; with the heading only the port gives the official errors (median ratio 1.005).

| noise of the field | error at 40 s / heading only | safe time at equal safety, +-10 m | +-25 m |
|---|---|---|---|
| as fitted (`m3`) | 0.96 [0.90, 1.02] | 1.071 [1.028, 1.132] | 1.121 [1.035, 1.186] |
| variance x 4 (`m3_w`) | 0.94 [0.90, 0.97] | **1.094 [1.043, 1.151]** | **1.134 [1.068, 1.199]** |
| variance / 4 (`m3_s`) | 1.09 [1.01, 1.18] | 1.002 [0.938, 1.067] | 1.041 [0.934, 1.099] |

5. **Reading.** A gain, mostly in the bad outages, with a sensor every drone carries; not a leap. The field scatter (1.0 deg, slowly varying) is coarser than the tilt error to be cured (0.5 deg). The best of three settings is shown, so it is optimistic.
   The ceiling of this road: with roll and pitch known exactly the error is 0.54 (`CAUSE.md`), which by item 1 is about 1.4 times the time. The rivals would gain from the same compass, so it does not widen the gap to them.
6. **If it is ever used** it is a new version (E2 v6) with rules first and vehicles no filter has seen, and the rivals get the same compass.
