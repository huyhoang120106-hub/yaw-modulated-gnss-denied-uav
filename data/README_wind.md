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

**Step 3–4: level 00 raw 20 Hz files (rule R9).** The Hub data are public, but downloads
need a free Wind Data Hub account (https://wdh.energy.gov). Two ways:

- **In the cloud session (preferred):** add two environment variables in the cloud environment
  settings (session title bar -> environment menu -> Edit): `WDH_USER` and `WDH_PASS` (your
  Hub login). A new session picks them up. Never paste the password into the chat. Claude then
  runs `python3 experiments/p1/wfip2_fetch.py get data/wfip2/00 results/wfip2 plan data/wfip2_days.csv`.
- **On your machine:** `pip install doe-dap-dl numpy`, then the same command from the repo
  root (it prompts for the login), then push `results/wfip2/*.csv` (about 26 MB per day; zip
  them) to the `data-wfip2` branch.

The R9 selection is 16 calibration days only (format check 2016-02-23, 10 moderate, 5
strong): `python3 experiments/p1/wfip2_fetch.py plan data/wfip2_days.csv`. Test days are not
fetched before P6.

Raw format (Hub metadata, checked on its example file): 12 comma-separated columns, u in
column 9, v in column 10, +u = wind from the east, +v = wind from the north; 18 000 rows per
15-min file.
