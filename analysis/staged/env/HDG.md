# Dev gate of the repaired PX4 rival `e0p_def_hd` (S78_criteria.md Section 19b), 2026-12-23

User: "Bay dev PX4 mới". Run 51316174583, commit cfa7fbd, 139 dev flights, 37 of 37 jobs succeeded. Mechanics only; no distance to a loss was read.

**Result: the committed script prints GATE FAIL, on H2 only. The written H2 is met; the script codes it wrongly. The script is not changed: the user decides.**

| Rule as written | Measured | Script |
|---|---|---|
| H1: 139 files | 139 | PASS |
| H2: all enter | 139 of 139 entered (`s5_check` table and the entry time in every file) | **FAIL, "139 not entered"** |
| H3: position error with GNSS on at most 10 m | median 5.09 m, largest 8.23 m (67308 samples, no empty window) | PASS |
| H4: true tilt before the entry at most 60 deg | median 35.4 deg, largest 46.2 deg | PASS |
| H5: heading reset with GNSS on in at most 7 flights | 0 flights | PASS |
| `s5_check('fc')` without a failed row | 139 expected, 139 files, 139 entered, all logs finite, no `reenter_cut` | not part of the script |

## Why the script fails H2
- `hd_gate.py` counts a flight as "not entered" when `entered` is false **or `out` is true**. The criterion has no such second condition; it was my mistake when I wrote the script, and its self-test asserted the same mistake.
- `out` means that the horizontal error passed `e_stop` = 1000 m and the flight stopped there (`p3n_advance.m:41-45`). Here it always happens in the final pass, after the entry: this is the normal end of a drifting flyer.
- In the accepted run `fc`, `out` is 1 in 139 of 139 flights of `e0p_def_cm`, and in 9 to 116 of 139 flights of the other flyers, E2 included (12). All of them entered.

## How strong the evidence is
- The first version failed in 11 of 474 S7 flights. At that rate, 139 flights without a failure would still happen 4 % of the time, so the gate alone does not prove that the failure is gone.
- 0 of 139 bounds the failure rate at 2.1 % (one-sided 95 %). What supports the repair more: no heading reset at all, about 1 % of the heading samples rejected (at most 1.1 %), and the reproduced closed loops (Section 19b item 1).
- S7e, 600 flights, is the real test.

## Next, only when the user says so
1. Remove `or r['out']` from H2 in `hd_gate.py` (one condition, no threshold moves), correct the self-test, judge the same 139 files again.
2. If the gate then prints PASS: S7e again, exactly as Section 19 (600 flights, version v5d). A mechanics FAIL there drops the rival.

## Update, same day (user "Sửa H2 rồi bay S7")

H2 corrected as written (8715bf4, amendment in Section 19b), the same 139 files judged once more: **GATE PASS** (H1 139 files, H2 0 not entered, H3 0, H4 0, H5 0). S7e requested again.
