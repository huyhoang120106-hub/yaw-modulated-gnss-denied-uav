---
name: gh-sim
description: Use whenever simulation flights must be run in this repo (any env_matlab_run stage, env_run / s3_cells sets, Monte Carlo, RN, S7/S8) - every run goes to GitHub Actions (.github/workflows/sim.yml, MATLAB R2022b, free for this public repo), never to local Octave or the user's machine (user, 2026-12-05); how to size, request, watch, auto-resume and finish a run, and the rules that keep it valid. Pair with gh-sim-report for the report.
---

# gh-sim — run simulations on GitHub Actions

User, 2026-12-05: "từ bây giờ chạy sẽ là trên github thay vì octave, matlab, và vẫn phải báo cáo nội dung chạy
xong cho t"; "ko được tắt mà tự tắt phải bật lại luôn, ko để ngủ khi đang làm việc".
So: every flight runs on GitHub; everyday work the user did on their own machine is in Codespaces
(`.devcontainer/`, user 2026-12-09); a run that stops is resumed without asking; the session watches it to the end
and then reports (skill `gh-sim-report`). Local Octave is only for a code check of a few seconds, never a flight.

Pieces: workflow `.github/workflows/sim.yml`; request `ci/sim_request.json`; helper `ci/gh_sim.sh`;
entries `experiments/p2/env_matlab_run.m` (mode stage) and `experiments/p2/ci_run.m` (mode cells);
tables `experiments/p2/ci_summary.m`; table comparison `experiments/ml/csv_compare.py`.

## 1. Before a run (CLAUDE.md wins over this skill)

0. A run starts only when the user asks for THAT run (stage or set) in their current message. A hold the user set
   (e.g. RN, 2026-12-05) is lifted only in explicit words; a terse "đc rồi" can mean "understood" - ask in one line
   (lesson 2026-12-06). To undo a pushed request without starting a run, revert it with `[skip ci]` in the message.
1. The stage criteria and scripts are committed first (`analysis/staged/.../<stage>_criteria.md`).
2. Seeds allowed for the stage: dev 92xxx blocks (purpose first), calibration 94001–94600; test 93201–93800 and
   test wind days ONLY at S8.
3. One platform per comparison. MATLAB R2022b on GitHub matches the user's MATLAB (pilot e2cm identical; stage
   GH checks every flyer). Octave files are never mixed with MATLAB files.
4. The repo is public: no Neural-Fly data or code, no copyrighted PDFs, nothing private in a request.

## 2. Size the run

Measured (2026-12-05): MATLAB about 90 s per flight (e2cm; median 76, max 146 s); job overhead about 2 min.
Concurrent jobs: Pro 40 (the user's student Pro, active 2026-12-09; default `max_parallel` 40). The first run at 40
confirms GitHub really starts 40 at once (count jobs in_progress); if it does not, size with what it gives.

- flights F; per-job budget about 4 h of flights (the fly attempt times out at 300 min) → per job ≤ 160 flights.
- `nparts` = max(concurrent limit, ceil(F / 160)), ≤ 256. `max_parallel` = the concurrent limit.
- Wall time ≈ ceil(nparts / max_parallel) × (F / nparts × 90 s) + 5 min. Say it to the user before pushing.
- Examples: RN 5250 flights → nparts 40, one wave ≈ 3.3 h (it was 2 waves ≈ 6.6 h on Free).

## 3. Request and start

`ci/sim_request.json` (pushing a change to it on a `claude/**` branch starts a run):

```json
{ "purpose": "stage, criteria file, why",
  "mode": "stage",              // "stage": env_matlab_run(stage, part, nparts) - the user's own command
  "stage": "rn", "post": "summaryrn",   // post: env_matlab_run(post) on all files in the summary job (tables)
  "engine": "matlab", "nparts": 40, "max_parallel": 40 }
```
or `"mode": "cells", "set": "rn", "flyers": ["e2cm"], "seeds": "rn_pre" | "all" | [..], "prefix": "ghp"` for
a subset through `ci_run`. Remove `resume_run` from an old request before a new run. Commit with the trailer,
push, then `ci/gh_sim.sh latest` for the run id.

## 4. Watch to the end, never let it sleep

Start one Monitor (timeout the maximum, re-arm on expiry until the last line is DONE or GAVE UP):

```bash
ci/gh_sim.sh watch <run id> 3
```

It prints a line per state change; when fly jobs failed or timed out it pushes a resume request
(`resume_run` = that run, same nparts: each job downloads its part's files, ENV_RUN skips them) and follows the
new run, up to 3 times. Inside a job, a crashed MATLAB attempt is retried twice before the job fails.
Also arm a `send_later` check-in about 60 min ahead while a run is long (the container may be reclaimed while
idle); on wake, re-check with `ci/gh_sim.sh status <id>` and re-arm the watch.
GAVE UP: read the failed job's log (`gh api repos/huyhoang120106-hub/yaw-modulated-gnss-denied-uav/actions/jobs/<job id>/logs`),
state the cause to the user; a code error is a FAIL of the stage: hypotheses only, no fix without the user.

## 5. Finish

Go straight to `gh-sim-report`: fetch the tables, check the criteria, report to the user. The flight files stay
as `part-*` artifacts for 90 days (about 0.3 MB per flight); fetch them only when a script needs the .mat files.
Never commit `results/` or artifacts.
