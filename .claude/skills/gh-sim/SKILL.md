---
name: gh-sim
description: Use whenever simulation flights (env_run / s3_cells sets, Monte Carlo, RN, S7/S8) must be run in this repo - run them on GitHub Actions (.github/workflows/sim.yml, MATLAB R2022b free for this public repo) instead of the user's machine or local Octave; how to request a run, watch it, fetch the files, and the rules that keep the runs valid
---

# gh-sim — simulation runs on GitHub Actions

Workflow: `.github/workflows/sim.yml`. Entry: `experiments/p2/ci_run.m` (filters `s3_cells(set)` by flyer, calls
`env_run`, same file names as the user's runs). Table: `experiments/p2/ci_summary.m`.

## Before any run (CLAUDE.md wins over this skill)

1. The stage criteria and scripts are committed first (rule: no flights before criteria).
2. The seeds are allowed for the stage: dev 92xxx blocks (purpose written first), calibration 94001–94600, test
   93201–93800 and test wind days ONLY at S8.
3. One platform per comparison: every flyer of a comparison on the same engine and release. MATLAB R2022b on
   GitHub gave files identical to the user's own MATLAB (pilot below), so they may be mixed; Octave files are never
   mixed with MATLAB files.
4. The repo is public: no Neural-Fly data or code, no copyrighted PDFs, nothing private in the request.

## Measured (pilot run 47542006443, 2026-12-05)

- e2cm, 15 RN interim segments, 15 jobs: whole run 6.5 min. MATLAB wall per flight median 76 s, max 146 s (mean
  90 s); job overhead (checkout + MATLAB R2022b setup) about 1.7 min. Octave in a cloud session: about 1150 s per
  flight (13x slower): use Octave only for code checks.
- The 15 files gave the same `ap_export` table as the user's own MATLAB r4 e2cm files: 324 numeric columns, max
  difference 0, same NaN pattern. MATLAB R2022b on GitHub and the user's MATLAB may be mixed.
- Planning: hours ≈ flights x 90 s / 3600 / concurrent jobs (Free 20). Keep each job ≤ about 200 flights (5 h):
  nparts ≥ flights / 200; jobs beyond 20 queue.
- The logs show "Matrix is close to singular" warnings from `e1g_dragfit_sm>lmfit`; they come with the same
  numbers as the user's runs (existing behaviour, not a runner fault).

## Request a run

Edit `ci/sim_request.json` and push it on the working branch (`claude/**`); the push starts the run
(`workflow_dispatch` works only once the workflow is on `main`).

```json
{ "purpose": "why, which stage, which criteria file",
  "engine": "matlab",            // or "octave"
  "set": "rn",                   // an s3_cells set
  "flyers": ["e2cm"],            // [] = every flyer of the set
  "seeds": "rn_pre",             // "rn_pre", "all", or [92651, 92663]
  "nparts": 15,                  // matrix jobs; each flies seeds(part:nparts:end) x flyers
  "prefix": "ghp" }              // file prefix, results/env/<prefix>_seg_v5_tdb2a_Y0_cl<flyer>_<seed>.mat
```

Size the jobs: flights per job = flyers x seeds / nparts. Limits: one job ≤ 6 h (timeout set 350 min), ≤ 256 jobs
per run, concurrent jobs Free 20 / Pro 40 (others queue). Keep one job under about 5 h of flights.

## Watch and fetch

```bash
R=repos/huyhoang120106-hub/yaw-modulated-gnss-denied-uav
gh api "$R/actions/runs?branch=<branch>&per_page=3" --jq '.workflow_runs[] | [.id,.status,.conclusion] | @tsv'
gh api "$R/actions/runs/<id>/jobs?per_page=100" --jq '.jobs[] | [.name,.status,.conclusion] | @tsv'
gh api "$R/actions/jobs/<job id>/logs"                         # a job's log
gh api "$R/actions/runs/<id>/artifacts" --jq '.artifacts[] | [.id,.name,.size_in_bytes] | @tsv'
gh api "$R/actions/artifacts/<artifact id>/zip" > /tmp/a.zip    # then unzip into results/env/ (never committed)
```

Watch with one Monitor poll loop (45 s), never sleep. The `results-<prefix>` artifact holds every file and
`ci_summary.md` (wall time per flight, entered). Artifacts are kept 14 days: copy what a stage needs into
`results/` and tell the user where.

## After the run

- A failed job: read its log, state the cause; re-run only that part (same request, `nparts` unchanged, then the
  existing files are skipped only if present locally - on GitHub each job starts empty, so re-run the whole run or
  use a request with the missing seeds).
- Report PASS/FAIL with numbers in `analysis/staged/<stage>.md` per CLAUDE.md, then stop.
- Never commit `results/` or the artifacts.
