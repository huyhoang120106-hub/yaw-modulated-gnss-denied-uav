# S7e: the same-sensor PX4 rival `e0p_def_hd` on the S7 segments (2026-12-23): **FAIL (mechanics)**, no scale frozen, no ratio read

Criteria: `S78_criteria.md` Section 19. Run 51302058614, commit 9ff9508. `S7_calib_v5c.json` stays the only frozen calibration; E2 and the 22 other flyers are not affected.

**What failed.** Four jobs of 40 stop at the end of the 1600 s of recorded wind (`p3n_advance:draws`, seeds 94278, 94280, 94420, 94524; the rest of those jobs' segments were not flown).
**It is not only a time limit: the rival itself loses its attitude while GNSS is on.** Of the 474 flights tried when this was written (7 jobs still running): 4 without a file and 7 that never re-enter although `e0p_def`, `e0p_def_cm` and `e2cm5` do on the same segments (94030 94250 94252 94306 94406 94536 94588).
These flights have 116-606 yaw resets (one about every second) and most of them leave the route while GNSS is still on: place of the first loss along the route -1.3, 2.6, 4.2, 4.7, 5.9, 7.0 and 10.3 km, against 0.4-2.7 km in the ordinary flights. In 94252 the true tilt stays between 73 and 99 deg for the whole second phase with a position error of a few metres.
In the 461 ordinary flights (first outage, re-learning and entry as for the other flyers) 369 have at least one yaw reset; error with GNSS on median 5.1 m, 95 % 6.9 m. The older PX4 variants have no such counter, so no comparison is possible there.

**Hypotheses (not tested, nothing repaired):**
- **H1.** Our heading sample is the 3-2-1 Euler yaw of the true attitude. PX4's yaw equation (H = 1 about the vertical) assumes a heading projected with PX4's own tilt, and PX4 switches to a 3-1-2 yaw at large pitch. With the sample we give it, a tilt error e enters the innovation as e tan(tilt), and PX4 puts it on the yaw.
  At large tilt this can feed itself: wrong yaw -> wrong tilt -> samples rejected -> reset to a wrong yaw. E2, IAE and VB use the full 3-2-1 Jacobian, so the same sample is harmless for them.
  Against H1: in open-loop replays of two recorded E2 flights (tilt up to 45 deg) the rival's yaw stays within 0.7 deg with and without the tilt terms, with no reset (`analysis/diag_strong/s7e_hd_replay.m.txt`). So the start of the failure has not been seen yet.
  **Update, same day (user: one repair):** H1 reproduced on short synthetic closed loops; it starts from the tilt error of the first seconds, not only at large tilt. Repair and dev gate: `S78_criteria.md` Section 19b.
- **H2.** The mission code cuts a flight at the last wind sample in the final pass (L18) and in the re-entry window (L23), not in the back leg and the figure-eight. A flyer that is far away then stops the job instead of being counted as not entered.

**Not allowed by the criteria:** a freeze, a comparison, or S8 with this rival. S8 stays on hold.
