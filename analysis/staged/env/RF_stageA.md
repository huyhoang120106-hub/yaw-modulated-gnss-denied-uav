# RF stage A (dev vehicles only): running notes, repairs and results
Rules: `RF_criteria.md` Sections 4, 5, 10. Every repair is listed here with its reason. No test log is read in this stage.

## Repairs and findings
1. **Sensor table** (2026-12-26, before any filter run on GitHub): ICM-45686 accelerometer noise 110, not 70; five parts added; device types of PX4 before 2021 translated (`rf_convert.part`).
2. **A1, first request** (run 51989061918): died before MATLAB, Python packages not visible under `python -I`; workflow repaired.
3. **A1, second request** (run 51989329313), part 15, log `2bdb1be2`: the alignment filter broke down 5.6 s after the start of the window (tilt error 4 -> 67 deg in 0.2 s), and the scoring stopped on an empty list.
   - Cause, tested on this log: the compass heading is made with the filter's own tilt (as PX4 does); at a magnetic dip of 71 deg a tilt error enters the heading 2.9 times larger, and with a trusted heading (1 deg, the S8 setting) the two feed each other.
     The same compass errors (up to 14 deg) with the tilt taken from the vehicle: no breakdown. Heading 3 deg instead of 1 deg, all else equal: no breakdown.
   - A first explanation (compass disturbed by the motor current) was wrong: the compass error did not jump at that moment.
   - Nothing in a filter was changed: 3 deg and 0.3 rad are among the nine settings of A1. Repaired: a filter that breaks down before the cut gets no `pre95` (so V3 drops the outage for every filter) instead of stopping the run; an axis whose drag the flight cannot tell counts as "no calibration".
- Read over all 141 dev logs: the accelerometer agrees with the vehicle's own attitude and GNSS velocity (largest axis, median difference 0.05 m/s^2, 95 % of the logs below 0.25): the conversion is right. Compass against the vehicle's yaw: offset above 5 deg on 22 of 139 logs, above 15 deg on 6.
