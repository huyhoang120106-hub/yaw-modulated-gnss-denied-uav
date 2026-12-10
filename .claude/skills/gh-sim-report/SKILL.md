---
name: gh-sim-report
description: Use as soon as a GitHub Actions simulation run (skill gh-sim) ends, whether it succeeded, was resumed or gave up - fetch its tables, evaluate them against the committed criteria, write the stage report and tell the user in short Vietnamese what ran and what came out; the user asked to always be told when a run finishes
---

# gh-sim-report — after every GitHub run

The user (2026-12-05): "vẫn phải báo cáo nội dung chạy xong cho t". No run ends silently.

1. **Fetch** the small outputs: `ci/gh_sim.sh fetch <run id> <scratchpad>/gh_<run id>` → `ci_summary.md`
   (per prefix and flyer: flights, wall time, entered), `ci_flights.csv`, the stage's CSV tables. Copy the tables
   the stage scripts read into `results/` (as the user's MATLAB would have written them; never committed).
2. **Check completeness**: flights in `ci_flights.csv` = flights the stage plans (count the cells); entered
   share; any part missing. A shortfall is reported, never hidden.
3. **Evaluate only with the committed criteria and scripts** of the stage (e.g. `rn_eval.py`,
   `csv_compare.py` for stage GH). No new threshold after seeing numbers. PASS/FAIL with the numbers in
   `analysis/staged/<stage>.md`; on FAIL hypotheses only, then STOP (CLAUDE.md).
4. **Verify** every number with `rk-verify` before it reaches the user.
5. **Report to the user** (Vietnamese, short; tags ĐÃ KIỂM CHỨNG / GIẢ THUYẾT):
   - what ran (stage, flights, jobs, run link `https://github.com/huyhoang120106-hub/yaw-modulated-gnss-denied-uav/actions/runs/<id>`),
     how long, resumed or not;
   - the verdict and the 2–4 numbers that decide it;
   - what is next, and the one decision the user must take, if any (`rk-gates`).
6. **Record**: `analysis/PROJECT_MAP.md` (skill `project-map`), a lesson in `analysis/LESSONS.jsonl` for any
   error; commit and push (without touching `ci/sim_request.json`, which would start a run).
