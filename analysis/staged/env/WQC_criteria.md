# WQC — quality control of the measured wind segments (bug L21)

Written 2026-12-14, before any cleaned segment is used. User: "Chấp nhận" (write and fix a wind QC rule, rebuild the
wind file for all sources, re-run 5g). Applies to every segment of every source and every split (calibration / dev now,
test at S8), the same for every flyer. Code: `experiments/wd/wind_qc.py` (rule), `experiments/wd/s3_qc_apply.py`
(applies it to `data/s3_wind.mat`), test `experiments/wd/test_wind_qc.py`.

## Why

`data/s3_wind.mat` was built with a validity filter only (error codes and gaps, `experiments/wd/wd_segments.py`).
Sensor faults remained: WFIP2 sonic values stuck at exactly 25.00 m/s on every axis (seed 92775: 9 % of samples in
runs of identical values; the vehicle turned over in 6 of 8 5g flights), and single-sample ASIT spikes up to 199.6 m/s
(seed 92772). See `analysis/SO_LOI.md` L20, L21.

## Rule (all settings fixed here)

Per segment, per component (north, east, down; a component with zero variance, e.g. the MoTUS vertical that the
simulator replaces by Dryden, is left as is):

1. **Stuck values (drop-outs).** A run of at least `STUCK_N = 20` identical consecutive samples (1 s at 20 Hz) in a
   component is flagged. CHECK: the data are int16 cm/s; on the clean segments the longest identical run is 9 (MoTUS),
   13 (ASIT), 90 only on the faulty WFIP2 segments (median 5 for every source), so 20 leaves clean data untouched.
   Flagged samples are replaced by linear interpolation between the nearest unflagged samples (all three components
   at a flagged time, since the fault code hits all axes).
2. **Spikes, Vickers & Mahrt (1997), JTECH 14, 512–526, with the EddyPro defaults** (LI-COR EddyPro 7 manual, "Despiking
   and raw data statistical screening", which states its defaults are derived from the paper): moving window = 1/6 of
   the averaging period (5 min of a 30 min period; here `WIN_S = 300` s), moved forward by half its length; an outlier is
   a sample outside the window mean ± 3.5 standard deviations (u, v: north, east) or ± 5.0 (w: down); up to 3
   consecutive outliers form one spike (4 or more are a local trend, not a spike); spikes are replaced by linear
   interpolation of neighbouring values; repeated up to 20 times or until no spike is found.
3. **Rejection.** A segment whose flagged fraction (stuck samples plus spike samples, any component) is above 1 % is
   rejected (the VM97 / EddyPro hard flag "too many spikes", 1 % of the samples, applied to all flags together). A
   rejected segment is not flown by any flyer in any later stage.

Outputs per segment (columns added to `data/s3_segments.csv`): `qc_stuck` (fraction), `qc_spike` (fraction of samples
replaced as spikes), `qc_ok` (1 / 0); `data/s3_wind.mat` holds the cleaned series. The pre-QC file is kept as
`data/s3_wind_raw.mat` for traceability.

## Interim set (rn_pre)

The interim rule of `experiments/p2/rn_pre_seeds.m` is extended, fixed here: a segment rejected by WQC is replaced by
the next seed of its class (wrapping) that passes WQC and lies on a day not yet taken — the same replacement rule as
for a taken day. 5g keeps 15 segments x 8 flyers and its criteria (`S5_criteria.md`) unchanged.

## Gate (on the QC itself, before any flight)

- G1: the four WFIP2 segments with values at exactly 25.00 m/s (92753, 92759, 92775, 92787) are rejected or cleaned so
  that no sample of a horizontal component lies at |25.00| m/s and no stuck run of 20 remains.
- G2: after cleaning, no horizontal speed above 30 m/s remains in any accepted segment.
- G3: on accepted segments, the cleaning changes the segment mean wind by at most 0.1 m/s and sigma_u by at most 10 %
  (the QC removes faults, it does not reshape the turbulence); a segment breaking G3 is reported, not silently kept.
- G4: `test_wind_qc.py` passes (synthetic spikes, a stuck run, a 4-sample trend kept).

Report: `analysis/staged/env/WQC.md` (counts per source and class, rejected seeds, G1–G4 PASS / FAIL).

## Consequence for earlier results

RN (2D) ran on the uncleaned segments. Its paired comparisons used the same wind for every flyer; its absolute numbers
may be affected on the faulty segments. RN stays exploratory; the official numbers are S8 on cleaned test segments.
Whether RN is re-run is a later decision of the user.

## Amendment 2026-12-14 (output location only, no threshold or rule changed)

The QC columns are written to `data/s3_qc.csv` (seed, qc_stuck, qc_spike, qc_ok) instead of being appended to
`data/s3_segments.csv`: four MATLAB readers parse that file with a fixed 11-column format and a header assert
(`p3n_seg_table`), so extra columns would break them. Found after the first apply, before any commit of data.
