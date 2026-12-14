# Stage GH — the GitHub Actions runner gives the user's numbers (criteria, written before the run)

Date 2026-12-05. User: "từ bây giờ chạy sẽ là trên github thay vì octave, matlab" (runs move to GitHub Actions,
`.github/workflows/sim.yml`, skills `gh-sim`, `gh-sim-report`). Before any official flight is taken from the
runner, every flyer must give on it the numbers the user's own MATLAB gave.

Pilot (done, run 47542006443): e2cm on the 15 interim segments, `ap_export` table identical (324 columns, diff 0).

## Run

`env_matlab_run('rnpre', part, 20)` on 20 jobs (the user's command, unchanged), then `env_matlab_run('summaryrnpre')`
on all files: the 6 interim tables `results/env/pre/lh_features_{rn,rnw,rnt05,rnt2,rnq,rnqw}.csv`, 525 flights
(35 flyers x 15 segments, `rn_pre_seeds`, dev block 92651-92800 as RN). No new seed, no new flyer.

## Rule (CHECK; fixed before the run)

- GH-ID: for each of the 6 tables, the runner's table and the user's (`results/env/pre/`, from their MATLAB) have
  the same (seed, flyer) rows, the same NaN pattern, and every numeric column within relative 1e-9
  (`experiments/ml/csv_compare.py`). All 6 PASS = the runner may fly official runs and its files may be mixed with
  the user's. Any FAIL: the runner's files are not mixed with the user's; hypotheses only, STOP.
- Side, no verdict: wall time per flight per flyer (`ci_flights.csv`), the job overhead, failed or resumed jobs.

Output: `GH.md`.
