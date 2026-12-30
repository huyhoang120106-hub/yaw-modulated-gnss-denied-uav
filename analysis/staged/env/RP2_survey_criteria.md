# RP2 survey: public Pixhawk 6C and 6X logs (user 2026-12-23, "Khảo sát 6C và 6X")

Written before any of these logs is opened. Same purpose, same rules U0-U6, same verdict rule and the same threshold (80 vehicles) as `RP_survey_criteria.md`; Pixhawk 4 alone was NOT ENOUGH (`RP_survey.md`) and that verdict stands.
**Counts only: no estimator is run, no position error of any filter is read.**

What differs, fixed now:
1. **Boards:** `sys_hw` PX4_FMU_V6C or PX4_FMU_V6X, one common pool. Judged on these two boards alone; Pixhawk 4 vehicles are not added.
2. **Double uploads removed** (43 of 120 vehicles in the first survey): of the logs of one vehicle with the same duration only the first `log_id` is kept, before counting. Stricter than the first survey: it can only shrink the pool.
3. **Sample:** `random.Random(92103)`, 120 dev and 120 test vehicles with at least 2 different logs, 2 logs each = 480 logs. Twice the first sample, for a narrower interval; chosen before any count is seen.
4. The 50 "other board" logs of stage P1 cannot be rebuilt exactly (8 candidates have left the index) and are not excluded; only counts were read from them.

Split by vehicle as before (SHA-256 of `rp1:<uuid>`). Verdict: ENOUGH if N x (lower end of the 95 % Wilson interval of the share of vehicles with a usable flight) >= 80 and both halves have usable vehicles; otherwise NOT ENOUGH, and this
direction is closed: the paper keeps the Matrice 100 result and states the limit.

Known limit: the IMUs of these boards are not the simulated drone's (ICM-20689 / BMI055). A later test would need noise values from their datasheets or from the logs, its own criteria and the user's go-ahead.
Code: `experiments/rp/rp_survey.py --boards v6`.
