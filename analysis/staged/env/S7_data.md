# S7 calibration wind set — build PASS (2026-12-14)

Criteria: `analysis/staged/env/S7_data_criteria.md` (96950b0 + amendment 032ca73). Calibration/dev days only; no test
day was fetched or opened. Commands (scratch work dir W):
`s7_dayplan.py s7 W/plan` → `s7_fetch.sh` (WFIP2 z21 son21m 21 m via `wd_segments.py wfip2`, MoTUS anem7 via
`motus_fetch.py` + `wd_segments.py csv motus 6.566 27`, ASIT Zenodo 12802958 tar via `wd_segments.py asit`, all with
`--days`) → `s7_build.py s7 W/bank W/out` → `export_fly_constants.m` → `s7_build_check.py s7 ... --constants`.

| step | count |
|---|---|
| days in the bank | 103 (WFIP2 55, ASIT 40, MoTUS 9; one planned day gave no file) |
| segments cut / pass quality / pass WQC / pass rule H | 5549 / 5299 / 4974 / 4707 |
| dev segments excluded (same source, day, seg) | 85 |
| drawn | light 200 (WFIP2 76, ASIT 76, MoTUS 48; 70 days), moderate 200 (100 / 100; 70 days), strong 200 (100 / 100; 44 days) |

Checks: D-1 PASS (rule constants = MATLAB parameters, WQC constants unchanged), D-2 PASS (600 / 600 re-derived),
**D-3 PASS (the 85 dev segments rebuilt from the fresh fetch match `data/s3_segments.csv` exactly)**, D-4 PASS, D-6 PASS.
Verdict **PASS**.

Files: `data/s7/` — `s7_segments.csv` (seeds 94001–94600, layout of `s3_segments.csv`), `s7_qc.csv`, `s7_fly.csv`,
`s7_meta.json`, `s7_wind_{light,moderate,strong}.mat` (27–31 MB each), `dayplan_s7.json`, `fly_constants.json`.
Kept on the working branch, not on an orphan `data-s7` branch (D4): pushing another branch needs the user's permission,
and each file is under the 100 MB limit. The S8 storage question stays open for the user.

Not yet done: the MATLAB loader for `data/s7` (T3: `p3n_seg_table(file, kind)`, `cfg.set`, `sim.yml` keys), so S7
cannot fly until T3 is built and tested. The S7 flight run also waits on S6 passing.
