# Wind data: what to download by hand (Stage P1)

MoTUS (Zenodo) is fetched automatically by `experiments/p1/motus_fetch.py`.
NREL NWTC M5 is no longer available (NREL renamed NLR, M5 archive removed; user,
2026-11-01). The moderate/strong source is **WFIP2** (rule R7, `analysis/staged/P1_rules.md`).

## WFIP2 sonic towers, Wind Data Hub (CC-BY 4.0)

Dataset **`met.z21`** (sonics at 3, 10, 21 m, 20 Hz; site 45.638 N, 120.651 W, grass,
roughness length 0.015 m). Alternative: **`met.z19`** (3, 10, 17 m). Wind Data Hub:
https://a2e.energy.gov (free account). Use the **21 m** sonic (`son21m`), or 17 m for met.z19.

Two data levels are needed:

| level | content | file pattern | size | use |
|---|---|---|---|---|
| **b0** | EddyPro outputs, one 15-min record per row | `met.z21.b0.<yyyymmdd>.000000.son21m.full_output.csv` | ~100 kB / day | classify days (R7) |
| **00** | raw sonic, 20 Hz, one file per 15 min | `met.z21.00.<yyyymmdd>.<hhmmss>.son21m.dat` | 96 files / day | simulator input |

**Step 1 (done for 4 days):** b0 sample in `data/wfip2/sample/`.

**Step 2: b0 `son21m.full_output.csv` for the whole period you can get** (all days of
met.z21; small). Put them in `data/wfip2/b0/`. Then
`python3 experiments/p1/wfip2_b0_days.py data/wfip2/b0 son21m data/wfip2_days.csv`
classifies the days and splits them (R4, R7); the list is committed before use.
Only `full_output.csv` is needed (not essentials, metadata, biomet, .nc, .eddypro).

**Step 3: level 00 raw files of one day first** (96 `.dat` files of any day, e.g.
2016-02-16), in `data/wfip2/00/`. Run
`python3 experiments/p1/wfip2_convert.py inspect <one .dat file>` to check the columns
(u, v, w, T, qc; 99.99 bad) before converting anything.

**Step 4: level 00 for the selected moderate/strong days only** (from `data/wfip2_days.csv`),
then per day:
`python3 experiments/p1/wfip2_convert.py day data/wfip2/00 <yyyymmdd> son21m results/wfip2/wfip2_<yyyymmdd>_son21m.csv`
(MoTUS CSV format, used by `wind_classify.py` and the simulator).

`data/wfip2/` holds raw data: it is not committed (only `.gitkeep`).

Files named "… - Copy …" in the sample are duplicates and are ignored.
