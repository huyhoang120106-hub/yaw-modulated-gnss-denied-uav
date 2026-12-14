# S7 / S8 wind data: build pipeline, flyability rule, selection, blinding, files (DRAFT, 2026-12-14)

Status: DRAFT by Research, written BEFORE any raw wind is fetched or any S7 / S8 segment is built. Not committed. Becomes
binding only when the director commits it together with the build scripts, after the user answers D1-D4 (section 9).
Nothing here was fetched or flown. Every number carries its source; "GIẢ THUYẾT" = estimate with its computation; "chưa có số" /
"chưa kiểm" = not known.

Inputs read: PLAN_v5 section 6 (three uses, R4), `WD_plan.md`, `data/README_wind.md`, `S7_inventory.md`, `S6_criteria.md` sections 5 and 7
(user 2026-12-14: Q4 = exclude by a wind-only rule fixed before S7, identical for every flyer and split), `WQC_criteria.md`, `WQC.md`,
`S5_5g.md`, `wd_segments.py`, `s3_select.py`, `wind_qc.py`, `s3_qc_apply.py`, `motus_fetch.py`, `wfip2_fetch*.py`, `wfip2_convert*.py`,
`p3n_seg_table.m`, `p3n_run.m`, `sim.yml`.

## 1. The pipeline (one script chain, same code for S7 and S8, only the day list and the split flag differ)

| step | what | code today | to write (ticket) |
|---|---|---|---|
| 0 | **Day plan** from the day lists only (no wind): eligible days, a seeded random order, the days to fetch (section 3.4) | none | `s7_dayplan.py` (T1) |
| 1 | **Fetch** the planned days: WFIP2 `wd_segments.py wfip2 z21 son21m 21 <day> <raw> <out>` (WDH_USER / WDH_PASS, files deleted after conversion); ASIT: Zenodo 12802958 `sonic_20_min_Tower.tar` (5817 MB), then `wd_segments.py asit`; MoTUS: `motus_fetch.py` then `wd_segments.py csv motus ...` | `wd_segments.py`, `motus_fetch.py` | (a) a `--days <file>` filter for `asit()` and `motus_fetch.py`: today `asit()` cuts every day of its split and `motus_fetch.py` loops over all 62 files of the record, test days included; (b) a test-day guard in `csv` mode (today the split is a free argv string, no check) (T2) |
| 2 | **Convert + cut** into non-overlapping 1600 s segments at random starts (`starts()`, seeded per source and day: the tiling of a day is deterministic, so a rebuilt dev day gives the dev segments again) | `wd_segments.py` | none |
| 3 | **Quality filter** `ok` (valid >= 99 %, gap <= 1 s) | `wd_segments.cut` | none |
| 4 | **WQC**: `wind_qc.qc_segment` on every segment, rule and constants unchanged (STUCK_N 20, WIN_S 300 s, K_SIG 3.5/3.5/5.0, MAX_RUN 3, N_PASS 20, REJECT_FRAC 1 %). Cleaned series are used from here on; `u_mean_20m`, `sigma_u` and the class are **recomputed on the cleaned series** (the dev table keeps pre-QC values; WQC G3 bounds the difference: mean <= 0.1 m/s, sigma <= 10 %). The USER_REJECT list does not apply (dev seeds only). | `wind_qc.py` | `s7_build.py` calls it (T1) |
| 5 | **Flyability rule** (section 2) on the cleaned series | none | `wind_fly.py` (T1) |
| 6 | **Selection** (section 3) from the pool that passed 3, 4, 5 | `s3_select.py` as model | `s7_build.py` (T1) |
| 7 | **Files** (section 5) | `s3_select.py` writes | `s7_build.py` (T1) |

Order is fixed: QC before flyability before selection; a rejected segment is simply absent from the pool, so "replacement by the next
passing segment" (S6 section 5 item 3) is the selection draw itself, with no second rule. All steps use the wind only, never a flight
outcome. Build runs in the cloud container, not on the runner (it has WDH_USER / WDH_PASS, 57 GB free, 4 cores, 15 GB RAM: checked
2026-12-14 with `df`, `nproc`, `free`; whether the Actions runner can reach wdh.energy.gov or holds the secrets: **chưa kiểm**).
Python needs `py7zr` and `doe_dap_dl` (neither is installed here: `import py7zr` fails; pip through the proxy: **chưa kiểm**).

## 2. The wind-only flyability rule (Q4)

**What it must say:** the platform cannot be asked to fly a wind it physically cannot stay in. It uses SK8's own thrust and drag only,
the same constants for every flyer, source and split, and no mission outcome.

**Physics (all constants from existing sourced files):**
- m = 7.91 kg (`config/params_default.m:26`, CB Table II); g = 9.81 m/s^2.
- Rotor thrust at 100 % throttle 5372 gf = 52.70 N per rotor, 210.8 N for four (`config/p3_params.m:37`, T-Motor table; `p3_mission_params.m:24`
  `c.T_max`). `decisions.md` (2026-11-01) has the same 210.7 N.
- Drag, quadratic, CB fit: D2 = diag(0.36, 0.28, 0.35) (`params_default`, CB Sec. IV-B). The rule takes the largest, **0.36 on all axes**
  (conservative: any yaw is covered).
- PX4 tilt limit 45 deg, `MPC_TILTMAX_AIR` (`p3_mission_params.m:16`, `c.tilt_max = pi/4`).

**Rule H (proposed, mission-free "can the platform hold position"):** a segment is flyable iff both hold on its cleaned series.
- **H1 (steady, tilt limit):** |mean horizontal wind over the segment| <= V45 = sqrt(m g tan 45 deg / D2) = **14.68 m/s** (the existing `va_max` 14.7,
  `p3_mission_params.m:9`, rounded up; the rule uses the computed 14.68, not the rounded value, because one dev segment sits at 14.7).
- **H2 (gust, full thrust):** for the 1 s moving mean of the 3D wind vector w, the required thrust |m g e_z - D2 |w| w| <= 4 x 52.70 N = 210.8 N at
  every instant. For a horizontal wind this is |w_h| <= sqrt(sqrt(210.8^2 - (m g)^2) / 0.36) = **23.33 m/s**.
  Window 1 s = 3 time constants of the attitude loop, 1 / K_R = 1 / 3 s (`p3_mission_params.m:14`), so shorter gusts are filtered by the vehicle itself
  (design number, tagged CHECK). Sensitivity: in variant M below the dev count was identical for windows 0.5, 1, 2, 5 s; for H2 itself **chưa có số**.
- Tags: `SOURCE:` m, g, T_rotor, D2, tilt 45 deg; `CHECK:` window 1 s, isotropic D2 = 0.36, hover (no manoeuvre acceleration, no wind shear).
- Limits stated, not hidden: it ignores manoeuvre thrust and the vertical gradient; it is a necessary condition, not a promise that every
  flyer flies the segment (the user's Q4 wording: exclude, not guarantee).

**Rule M (the alternative, mission-bound):** the S3 rule (|v_course - mean wind| <= 14.7, course North 5 m/s: `s3_select.py:23-25`, `wpr_params.m:30`) plus
the H2 thrust test evaluated for both mission legs, v = +5 and -5 m/s North (the mission reverses for the return: `p3n_mission.m:38`).
Rejected as a first choice: the S3 steady test is not applied to the return leg (it would remove 39 of 143 dev segments, 35 of them strong, but
the 5g strong segments flew), so M mixes a mission leg that is tested with one that is not.

**Effect on the 150 dev segments** (`data/s3_wind.mat`, the cleaned file; no test data; script was an ad-hoc python run in the scratchpad, to be
committed as `experiments/wd/wind_fly.py` with its test; the constants above were fixed from the physics before the count):

| rule | removed of 150 | of the 143 that pass WQC | which |
|---|---|---|---|
| S3 steady alone (course N) | 0 (by construction: dev was drawn under it) | 0 | - |
| **H1** mean horizontal wind > 14.68 | 5 | **4** | strong: WFIP2 92765; ASIT 92774, 92782, 92792; plus 92775 (already WQC-rejected) |
| **H2** 1 s thrust > 210.8 N | 4 | **0** | the 4 already WQC-rejected (92753, 92759, 92775, 92787) |
| **H = H1 or H2** | 8 | **4 (2.8 %)**, all strong, 3 ASIT + 1 WFIP2 | the other 4 are the WQC-rejected 92753, 92759, 92775, 92787 |
| M (S3 + thrust, legs +5 / -5) | 6 | 2 | strong ASIT 92782, 92792 |
| steady test on both legs (not proposed) | 43 | 39 | 35 strong, 4 ASIT moderate |

Reading: H is nearly inert on dev (4 of 143, all strong), so the dev results are not changed by it; it matters for the strong class, which is
the scarce one (section 3). The two ASIT segments 92782 and 92792 have mean wind 16.4 and 16.6 m/s with sigma_u only 1.5 and 1.3 m/s: they are steady
strong wind, not gusty; they are excluded by the tilt limit, not by turbulence. The user's earlier example "sigma_u above a cap" is not used: 92775's
sigma_u of 8.23 m/s came from stuck 25.00 m/s values, which WQC removes (`WQC.md`); after WQC the largest sigma_u of an accepted dev segment is
2.48 m/s (seed 92726; `data/s3_segments.csv` joined with `data/s3_qc.csv`, qc_ok = 1), so a sigma cap would not have removed anything the thrust test keeps.

**Applied at:** S7 and S8 identically, in `s7_build.py`, before selection. Thresholds and window are written into the script header and into
`s7_segments_meta` (the table of rule inputs). Not applied to the 150 dev segments (they are the past; the dev results stand, 5g PASS stands).
Evidence the 3D mission has no own feasibility test: `grep 'va_max|infeasible' experiments/p3d/p3n_*.m` returns nothing (only `p3_run.m:166`
of the older P3 runner uses `va_max`), so selection is the only place the rule can act.

**Possible error, for Kiểm lỗi:** `SO_LOI.md` L20 ("a 35 m/s spike needs 80 N > T_max 52.7 N") and `S5_5g.md` Hypothesis A ("tilt limit 0.6 rad,
`sk8_px4_params.m:51`"). My computation: a 35 m/s horizontal wind needs 0.36 x 35^2 = 441 N, 448 N total with weight, 112 N per rotor (88 N with
D2_y = 0.28), not 80 N; and the 3D controller's tilt limit is `p3_mission_params.m:16` pi/4 (0.6 rad is the 2D / estimator configuration `c.tilt_max`).
The conclusion of L20 (thrust exceeded) is unchanged. Not verified further: **chưa kiểm** which tilt limit the p3n flights actually used.

## 3. Selection (Q3 proposal)

### 3.1 Which days (R4, and section 6 of PLAN_v5)

| set | days allowed | not allowed |
|---|---|---|
| **S7** (seeds 94001-94600) | rows with `split` = `calibration/dev` of the three day lists; MoTUS: the 53 `calibration/dev` days only (the 3 `calibration (frozen v1)` days are excluded: free choice, no supply loss, MoTUS light has 53 days x 54 segments) | any `test` row, `unused (short)`, `short` |
| **S8** (seeds 93201-93800) | rows with `split` starting `test` (ASIT 59, WFIP2 157, MoTUS 6 days) | any calibration row |

Dev segments: the 150 are excluded **by (source, day, seg)** (exact, because the tiling is deterministic: PLAN_v5 section 6 says "segments not used
for dev runs"). Other segments of a dev day stay allowed in S7 (D2 option 2 below excludes whole dev days).
Reproducibility check C-REBUILD: when a dev day is rebuilt, its `start_sample` and `u_mean_20m` (pre-QC, 4 decimals) must equal the row of
`data/s3_segments.csv`; a mismatch stops the build (the tiling or the converter changed).
S7 and S8 never share a day: guaranteed by the split column; checked as C-DISJOINT (the day sets of the two output tables intersect in 0 days).

### 3.2 Targets (the same cell table for S7 and S8, so the maps are built on the composition they are judged on)

Target 200 per class (PLAN_v5). Per (source, class) cell, equal shares among the sources that have supply, capped by what the **test** side
can give, so S7 mirrors S8. Supply estimates are GIẢ THUYẾT from the day lists only (`k = floor(n_day / 32000)`, share `frac_c`; `S7_inventory.md`
method; for S7 minus the dev segments); they are before WQC, the flyability rule and the quality filter. Capacity at cap 8 per (source, day):

| class | S7 capacity WFIP2 / ASIT / MoTUS | S8 capacity WFIP2 / ASIT / MoTUS | target cells (WFIP2 / ASIT / MoTUS) |
|---|---|---|---|
| light | 1128 / 325 / 448 | 1102 / 329 / 48 | 76 / 76 / 48 |
| moderate | 960 / 403 / 9 | 979 / 410 / 0 | 100 / 100 / 0 |
| strong | 313 / 198 / 0 | 252 / 173 / 0 | 100 / 100 / 0 |

(MoTUS has no test moderate or strong: `S7_inventory.md` section 3; MoTUS light test = 6 days x cap 8 = 48, so it fills the cell to the last day:
its target is the weakest in the table, shortfall goes to WFIP2 and ASIT by the same round robin as `s3_select.py:54-58`.) Strong is the tightest:
S8 capacity 252 / 173 against 100 / 100 before WQC, flyability, quality loss; dev lost 7 of 150 to WQC (4.7 %) and 4 of 143 to H (2.8 %): the
S8 margin (173 vs 100 for ASIT) is 1.7x, GIẢ THUYẾT enough, true count **chưa có số**.

### 3.3 Two options

| | **Option A (recommended)** | Option B |
|---|---|---|
| per-day cap | 8 segments per (source, day) | 12 |
| distinct days per set | >= 600 / 8 = 75 by construction | >= 50 |
| fetch | about 40-55 WFIP2 days + ASIT tar + 6-14 MoTUS days per set | about 30-40 WFIP2 days (about -30 %) |
| statistics | more weather states, narrower day-clustered CIs | fewer days: wider CIs; days with strong wind are few (S8: WFIP2 4 strong days, ASIT 8), so each strong day weighs more |
| strong class (S8 capacity WFIP2 / ASIT) | 252 / 173 | 314 / 239 (cap 12, day lists) |
| risk | strong cells nearer to their supply | one stormy day can hold 6 % of a class |

The S6 proposal ">= 40 distinct days per set" is a floor and is met by both. Within a class, equal shares per source maximise cross-source claims
("per source" strata of 76-100 segments); the alternative, shares in proportion to supply, would give WFIP2 about 60 % of every class and weaker per-source claims
for the other two sources, so it is not offered as an option.

**If a cell falls short after QC and flyability** (counted at build, not before): pre-registered order, applied identically to S7 and S8:
(1) shortfall goes to the other sources of the class (round robin); (2) if the class still has < 200, the per-day cap of that class rises 8 to 12 and
the draw repeats; (3) if still < 200, all passing segments are taken, the class n is reported, and the user decides before any flight (S6 section 5 item 5).
No threshold or rule changes afterwards.

### 3.4 Draw

Seeded (CHECK constants in the script header: `S7_SEED = 94000`, `S8_SEED = 93200`). Per class: pool grouped by source; each source's pool is shuffled; round robin in a
seeded random source order; a segment is skipped if its (source, day) already has 8; stops at 200. Seeds: class-major, the picked order inside a class:
light 94001-94200, moderate 94201-94400, strong 94401-94600 (S8: 93201-93400, 93401-93600, 93601-93800). Vibration group rotated `j mod 3` inside a class
(as `s3_select.py:63`). `row` = position in the concatenated wind array (section 5).

**Day plan (step 0) for fetching, from the day lists only:** for each source and class, eligible days are put in a seeded random order and taken until the summed
estimated yield (`min(8, k * frac_c)`) reaches 1.5 x the cell target (CHECK; margin for WQC + flyability + quality, dev loss 7 % so 1.5 is generous); the union over
classes is the fetch list. ASIT is one tar whatever the list (all 5.8 GB are read once). For S8 the day plan is made from the test day list and is the only step that touches test
information before the build.

## 4. Blinding (S8) and checks

Rule (PLAN_v5 section 6, CLAUDE.md): no person or agent reads, prints, summarises or plots test-segment wind before the S8 run. What is already public and
is not a violation: the test rows of `data/*_days.csv` (per-window class shares and median / p90 / max of each day; they are the basis of the R4 split) and counts derived from them (`S7_inventory.md`).
Nothing finer exists in the repo.

| id | check | how verified |
|---|---|---|
| B1 | The S8 build prints counts only. | `test_s7_build_blind.py`: run the builder on a synthetic fixture with `--test`-style flags; assert every stdout / stderr line matches `^[A-Za-z0-9_ :/().=-]*$` with integers only (regex rejects any token with a decimal point and any 'm/s'); run before S8 and pasted in the S8 report |
| B2 | No test raw or test segment on any disk, branch or artifact before S8. | `check_blind.sh`: the ASIT tar and all raw files are deleted at the end of S7 (the S7 build refuses an ASIT day list containing a test day: assert in code); `git log --all -- 'data/s8*' 'data/*test*'` empty; no `data-s8` ref on origin until the S8 release (section 6) |
| B3 | The S7 builder cannot touch a test day. | `wd_segments.py` guards (wfip2, asit exist; csv mode and motus_fetch get theirs, T2); unit tests with a fake test day must raise |
| B4 | No evaluator runs on S8 data before the S8 criteria commit. | `p3n_seg_table` / sim.yml guard (section 6) |
| B5 | Logs are public (public repo): the S8 build runs in the container, its stdout is the counts only; GitHub Actions logs of the S8 flights print seeds and walls only (as today). | by B1 |
| B6 | The S8 table `s8_segments.csv` holds `u_mean_20m`, `sigma_u`, `day`, `start_sample` per segment (the loader needs the 11 columns; `sigma_u` drives the simulator, `p3n_setup.m:87`). It is therefore written by the build and **not opened** by anyone until S8; it is committed by the director without being read. | procedural; optional hard guard: D4 |
| B7 | Test segments are built after the freeze (S6 section 5 item 6: S8 criteria committed first), never "to see what is there". | order in the S8 ticket |

Counts the builder may print for S8 (integers only): days fetched, segments cut, passing quality, passing WQC, passing H, per (source, class) cell: pool size and
number drawn, days used, shortfall. Nothing else.

## 5. Where the files live

Size: `data/s3_wind.mat` is 21.8 MB for 150 segments (`ls -l`, 21,822,170 bytes, int16 cm/s, compressed) = 145 KB per segment. Scaling (GIẢ THUYẾT): 600 segments about **87 MB**,
raw 600 x 3 x 32000 x 2 B = 115.2 MB (the figure in `S6_criteria.md`). Under GitHub's 100 MB hard limit by 13 MB only, and above the 50 MB warning: do not rely on it.

Proposal: three files per set, one per class (about 29 MB each, GIẢ THUYẾT by scaling), rows 1-200 / 201-400 / 401-600 of the concatenated array so the `row` column is valid:
`s7_wind_light.mat`, `s7_wind_moderate.mat`, `s7_wind_strong.mat`, each `segs_cms` (200 x 3 x 32000 int16), `fs`, `components`; and, in the 11-column layout of `s3_segments.csv`:
`s7_segments.csv`, plus `s7_qc.csv` (seed, qc_stuck, qc_spike, qc_ok = 1 for all drawn) and `s7_fly.csv` (seed, mean_horizontal_wind, peak_thrust_N, fly_ok = 1). Same names with `s8`.

Location, two choices:
- **(i) in `data/` on the working branch**: the workflow already finds them; +87 MB per set in git history (pack is 40 MB today, `git count-objects`), and S8 files would sit in history before the release.
- **(ii) orphan branches `data-s7` and `data-s8`** (the precedent is `data-wfip2`, 40 MB, 865 files): `sim.yml` adds one step to the p3n job, `git fetch origin data-s7 && git checkout FETCH_HEAD -- data/`. Main history stays small; `data-s8` can be created at the S8 release only. **Recommended: (ii).**

**How `p3n_run` reads them:** `cfg.set` in {'s3' (default, today), 's7', 's8'} selects the file family; the three class files are loaded and concatenated into `Bk.segs_cms` (600 x 3 x 32000 int16 = 115 MB in RAM per job: fine on a runner; **chưa kiểm** the runner RAM, GitHub states 16 GB for the standard Linux runner, not verified here). The QC assert (`p3n_run.m:50-55`) is kept on `<set>_qc.csv`, and a second identical assert on `<set>_fly.csv`
(`fly_ok = 0` refuses the seed). The seed list key `"seeds": "s7"` / `"s8"` expands to 94001:94600 / 93201:93800 in the plan step of `sim.yml`.

## 6. The S8 guard (`p3n_seg_table` refuses non-calibration splits on purpose)

Today `p3n_seg_table.m` asserts every `split` starts with `calibration` (`p3n_seg_table:split`). It stays the default. Proposal (ticket T3, Kỹ thuật + Vận hành):
1. `p3n_seg_table(file, kind)` with `kind` = `'calibration'` (default, behaviour unchanged) or `'test'`: `'test'` demands every row starts with `test` **and** that the file name is `s8_segments.csv`; `'calibration'` on `s8_segments.csv` errors. The two kinds never mix.
2. `p3n_run` passes `kind = 'test'` only when `cfg.set == 's8'`; for `cfg.set` in {'s3', 's7'} it passes the default.
3. `sim.yml` plan step accepts `"set": "s8"` only if `ci/s8_release.json` exists on the checked-out commit with three fields: `criteria_commit` (the S8 criteria, an ancestor of HEAD:
   `git merge-base --is-ancestor`), `freeze_tag` (the S7 freeze tag, same test), and `released_by: "user"` text; the file is added by the director in a commit **after** the S8 criteria commit
   and the user's go-ahead. Without it the job exits before any file is read. The `data-s8` fetch step runs only under that condition.
4. Tests: `tests/test_p3n_seg_table_guard.m`: default call on an `s8_segments.csv` fixture errors; `kind='test'` on `s7_segments.csv` errors; a mixed-split file errors; plus a plan-step test (shell, `jq`) that a request with `"set": "s8"` and no release file exits non-zero.
5. The guard lifts for the S8 run only: no other request, tag or set can read S8 data.

## 7. Disk and time (fetch and build, per set; GIẢ THUYẾT unless stated; nothing was downloaded to measure)

| source | volume (from) | time (assumption) |
|---|---|---|
| WFIP2 z21 21 m | about 100 MB raw per sonic-day (`WD_plan.md` section 5b, one file checked), 96 files of 18,000 rows; 40-55 days -> **4-5.5 GB**; deleted after each day, output 3-5 MB .mat per day (`WD_plan.md`) | 1-3 min per day (96 requests, 5-20 MB/s) + 15-40 s parse in Python -> **1-3 h** |
| ASIT | one tar **5817 MB** (Zenodo 12802958, facts from the director); `tarfile.getmembers()` scans it all once, then per day extract the 72 members; peak disk 5.8 GB + a few hundred MB | download 2-10 min at 10-50 MB/s, scan + extract 15-40 min -> **0.3-1 h** |
| MoTUS | archive 110-140 MB per day (`motus_fetch.py` header), S7 6-14 days, S8 6 days -> 0.8-1.8 GB; `py7zr` extraction + convert about 1-2 min per day | **10-30 min** |
| QC + flyability + selection | `qc_segment` measured **0.013 s per segment** (10 dev segments, 2026-12-14); a few thousand segments per set: minutes | **< 10 min** |
| writing files | 3 x 29 MB per set | seconds |
| **total per set** | network about 11-13 GB, peak disk < 8 GB (57 GB free here), outputs < 100 MB | **about 2-5 h wall-clock**, one session, resumable (a day whose .mat exists is skipped: add this check, T2) |

S7 and S8 each need their own ASIT download (the tar is deleted after S7 so no test raw sits on disk: B2); the extra 5.8 GB costs minutes. WFIP2 and MoTUS test days are fetched only in the S8 build.
Measure first: the S7 build prints its own fetch seconds per day, and the S8 estimate is replaced by that measurement (chưa có số until then).

## 8. Gate, criteria and what each outcome means

Pre-registered (CHECK constants in `s7_build.py`), evaluated by `s7_build_check.py` after the S7 build and again after the S8 build (counts only for S8):

- **D-1** the rule constants equal the sourced values (python test compares them with a JSON written by a MATLAB script from `params_default` / `p3_params` / `p3_mission_params`).
- **D-2** every drawn segment: `ok = 1`, `qc_ok = 1`, `fly_ok = 1`, split as the set requires, not a dev (source, day, seg).
- **D-3** C-REBUILD and C-DISJOINT (section 3.1).
- **D-4** class counts: 200 / 200 / 200 -> PASS; a class below 200 after the order of section 3.3 -> STOP, the user decides (it changes the claims); cell counts and days used (>= 40 distinct days per set, >= 25 for the strong class by the cap) listed.
- **D-5** S8 only: B1-B7.
- **D-6** the files are under 100 MB each, the table header is the 11 expected columns, `p3n_seg_table` reads the table with the default guard (S7) or with `kind = 'test'` (S8 fixture only).

Verdict PASS = D-1..D-4 and D-6 (S7), plus D-5 (S8). A FAIL is reported with a hypothesis and stops; no threshold, cap or window is changed after a count.

## 9. Decisions for the user (through the director)

- **D1 flyability rule:** H (recommended: tilt-limit steady wind 14.68 m/s + full-thrust 1 s gust 23.33 m/s; removes 4 of 143 dev segments) or M (S3 rule + thrust on both legs; removes 2 of 143). Both are wind-only and identical for every flyer and split.
- **D2 selection:** Option A (cap 8 per day, >= 75 days; recommended) or B (cap 12, >= 50 days); and whether S7 may use the other segments of days that hold dev segments (recommended yes: PLAN_v5 says segments; excluding whole dev days leaves strong cal supply of about 424 est before caps and 24 WFIP2 + 10 ASIT days, too thin for 100 + 100 at cap 8).
- **D3 stations:** WFIP2 z21 21 m only (recommended: same sensor as the 150 dev segments and the inventory; scarcity is in strong-weather days, not in sensors) against the `WD_plan.md` section 7 list z18 (10 m), z21 (10, 21 m), z23 (10 m), which adds site diversity on the same days at 3-4x the WFIP2 fetch and a 10 m to 20 m correction (`ALPHA`, R2) for more segments.
- **D4 blinding strength:** procedural + separate branch + B1-B7 (recommended), or additionally encrypt `s8_wind_*.mat` (AES, key in an Actions secret that the user sets, the key published after S8): a hard guard against an accidental read; costs one user action and a decrypt step in the S8 job.

### Answers (director, 2026-12-14; the user may overrule)

D1 = H; D2 = option A (cap 8 per source-day, >= 75 days) and yes, S7 may use other segments of days that hold dev
segments (PLAN_v5 separates segments); D3 = WFIP2 z21 21 m only (deviation from WD_plan.md section 7 recorded here and
in decisions.md); D4 = procedural blinding + separate branch + checks B1-B7 (no encryption).

## 10. Tickets (proposed; none started)

- **T1 Kỹ thuật:** `s7_dayplan.py`, `wind_fly.py` (+ test), `s7_build.py` (+ `test_s7_build_blind.py`), `s7_build_check.py`, MATLAB-to-JSON constants script.
- **T2 Kỹ thuật:** `--days` filter and test-day guard for `asit()`, `motus_fetch.py`, `wd_segments.py csv`; skip finished days; `pip` requirements file.
- **T3 Kỹ thuật + Vận hành:** `p3n_seg_table(file, kind)`, `p3n_run` `cfg.set`, `sim.yml` keys `set`, `seeds: s7|s8`, release-file guard, data-branch checkout step, guard tests.
- **T4 nv-thong-ke:** after D1, confirm the section 2 dev counts independently on the dev wind (dev only, never test).
- **T5 nv-tai-lieu:** cite sources of m, D2, thrust table, PX4 tilt parameter in `S7_data_criteria.md` (CB 2026, TM store, PX4 reference); no PDF in the repo.

## Debate (short, rk-debate hypothesis form)

- Innovator: replace the single hover rule by a platform envelope map (airspeed vs tilt vs thrust) used by the map ② of PLAN_v5 itself.
- Pragmatist: H needs 30 lines of code and 4 constants already in the repo; the supply is not the limit except for strong.
- Contrarian: H1 uses D2_x of CB's quadratic fit and neglects manoeuvre thrust, so a segment passed by H can still be unflyable (5g-type failures would then return as "failed flights" in S7, not as an exclusion). Also a rule tuned on 150 dev segments after looking at their counts is a mild post-hoc risk: here the constants come from physics fixed first, and the count is reported, not used to choose.
Decision input: Proceed with H, Option A, after D1-D4. Main risk: strong-class supply at S8 (counts only, section 3.3 order pre-registered).

## Amendment 2026-12-14 (clarifications from the T1 build, before any real data; no dev outcome changes)

1. Constants come from the MATLAB parameters, not rounded text: g = 9.80665 (`params_default`), T_rotor = 52.68 N
   (`p3_params`), T_max = 210.73 N; V45 = 14.679 m/s, H2 horizontal limit 23.329 m/s (`export_fly_constants.m` JSON).
2. H2 sign in NED: required thrust vector = m g e_z(down) + aerodynamic force of the gust; a downward gust adds to
   weight. Horizontal-only gusts are unaffected (the dev counts stand).
3. H1 uses the magnitude of the segment-mean horizontal wind vector (as `s3_select.py`).
4. S7 MoTUS supply excludes the 3 "calibration (frozen v1)" days (section 3.1): MoTUS light supply 424, not 448.
   S7 cell targets follow the S8 capacity and are unchanged. Dev segments on frozen days are outside C-REBUILD.
5. Check D-5 automates B1-B3; B4-B7 are manual and the S8 report must state them.
