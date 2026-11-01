# Wind data: what to download by hand (Stage P1)

The cloud session cannot reach `wind.nrel.gov` (the connection is refused by the network
policy, 2026-11-01). MoTUS (Zenodo) is fetched automatically by
`experiments/p1/motus_fetch.py`. NREL NWTC M5 must be downloaded by you.

## NREL NWTC M5 tower (moderate / strong wind class)

Portal: https://wind.nrel.gov/MetData/M5Twr (data root
`https://wind.nrel.gov/MetData/135mData/M5Twr/`). Data are public (NREL NWTC).

**Step 1: instrument list and one sample file (small).**
1. Download the tower documentation `https://wind.nrel.gov/MetData/Publications/NWTC_135m_MetMasts.pdf`
   (sonic heights, boom orientation).
2. Download **one** 20 Hz file, any day, from `.../M5Twr/20Hz/mat/2015/01/05/` (files are
   10-minute blocks named by date and time, e.g. `..._00_10_00_020.mat`; forum reports
   say the 23:50 file is missing on many days).
3. Put both in `data/nrel_m5/sample/` and tell Claude. The next session runs
   `nrel_m5_convert('data/nrel_m5/sample')` to list the real variable names; nothing about
   the names is assumed before that.

**Step 2: 10-minute statistics for one year (small), to pick days.**
- Download the M5 **10-minute** data for **2015** (folder `.../M5Twr/10min/` or the
  portal's "10-minute data" link; one file per day or month). 2015 is the first full year
  after the March 2014 sonic replacement (NREL forum, "M5 Maintenance Log").
- Put them in `data/nrel_m5/10min/2015/`. The days are then classified with the Stage P1
  rules (R1-R4 of `analysis/staged/P1_rules.md`) from the 10-minute mean speed of the sonic
  closest to 20 m, converted to 20 m.

**Step 3: 20 Hz data only for the selected days.**
- Claude writes the list of days (all moderate and strong days of the classification, split
  calibration/dev and test by rule R4) into `data/nrel_m5/days.txt`.
- Download the 20 Hz `.mat` folders of exactly those days
  (`.../M5Twr/20Hz/mat/2015/MM/DD/`), about 144 files per day, into
  `data/nrel_m5/20Hz/2015/MM/DD/`.
- Conversion: `nrel_m5_convert(day_dir, 'results/nrel_m5/nrel_m5_<yyyy-mm-dd>_<h>m.csv', names)`
  gives the MoTUS format used by `wind_classify.py` and the simulator.

`data/nrel_m5/` holds raw data: do not commit it (add it to `.gitignore` if needed).

## A2e / WFIP2 (optional, 10 m sonics)

Access needs a free account at https://a2e.energy.gov (Wind Data Hub). Not attempted here.
