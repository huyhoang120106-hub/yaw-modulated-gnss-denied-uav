# WD plan: many real wind datasets, cut into many segments, one frozen run in 3D (draft, 2026-11-28)

**Where the official numbers come from:** the **3D 6-DoF simulator** (PLAN_v4, the user 2026-11-14). 2D is development only. Corrected on 2026-11-28 after the user's reminder: an earlier version of this plan put the frozen run in 2D. Segments therefore keep the **vertical wind** too.

**The advisor's instruction (2026-11-28, 13:00):**
- consider many kinds of wind, for statistics;
- collect wind datasets, as many as possible;
- freeze our algorithm and every competitor before running, then run everything at once;
- do not run one case at a time: cut the datasets into tens to hundreds of segments, because each segment of random wind differs;
- claim only from the statistics.

This file is the plan. Nothing in it has been run; the decision rules are written in a separate criteria file before any test flight.

## 1. What exists today

| class | source | in use now | what the simulator gets |
|---|---|---|---|
| light | MoTUS 2018 (EPFL, Zenodo 1033386, CC BY 4.0) | 62 days, anemometer 7, 20 Hz (56 cal/dev, 6 test) | **the measured series**: a random start in a cal/dev day |
| moderate, strong | WFIP2 met.z21, 21 m sonic (Wind Data Hub, CC BY 4.0) | 328 days classified from 15-min statistics (b0); raw 20 Hz fetched for 16 cal days | **a synthetic Dryden series** driven by one measured 15-min record (mean, direction, σ_u): **not** the measured turbulence |

**So today only light wind is real turbulence.** Moderate and strong are synthetic.

Each flight needs **1600 s** of wind (t_loss up to 600 s + the NM mission's T_extra 1000 s, `nm_cells`).

## 2. Sources

Access checked from this container on 2026-11-28.

| # | source | where / what | rate, height | access | what it adds |
|---|---|---|---|---|---|
| A | **WFIP2, all sonic stations** | Columbia River Gorge / Basin, Oregon–Washington, 2015–2017. Stations with high-rate sonics: z09, z10, z11, z13, z15, z16, z18 (3, 10 m), z20, z21 (3, 10, 21 m), z22, z23 (3, 10 m) | 20 Hz (z18, z21, z23 confirmed RM Young 81000); 3–21 m | **open now** (the account is in this environment); about 200–300 MB raw per station-day, about 26 MB per sonic-day after conversion | complex terrain, all wind classes, about 10 sites, 1.5 years: **the main source** |
| B | **MoTUS**, other days and anemometers | as in use | 20 Hz | open (Zenodo) | already all 62 days; other anemometers share the same days (correlated), so it adds little |
| C | **ASIT** offshore tower (Martha's Vineyard) | Zenodo 12802958, 5.8 GB; 8569 records of 20 min, 2019-10-16 to 2020-02-12 | 20 Hz, about 21 m above sea | open (Zenodo, CC BY 4.0) | marine wind, mostly moderate and strong (U10 median 6.8, p90 12.3, max 21.7 m/s) |
| D | **NEON**, 47 US sites (forest, grassland, desert, tundra, tropical), tower-top 3D sonic | DP4.00200.001, expanded package (20 Hz L0′) | 20 Hz, above the canopy (about 8–60 m) | the catalogue answers, but **data downloads are refused here (403)**. An API token from a free NEON account may be needed; or the user downloads on their PC | many terrains and climates |
| E | **ICOS** raw EC (e.g. Hyytiälä, daily archives) | Carbon Portal | 10–20 Hz | ICOS licence; the listings ask users to consult the station PI | European forest sites |
| F | **ARM** raw ECOR (SGP and other sites) | armarchive@arm.gov | 10 Hz | free account; raw data by request | US plains |
| G | **NCAR/EOL** ISFS (Perdigão, CHEESEHEAD, M2HATS) | data.eol.ucar.edu | high rate (to confirm) | order with user agreement | complex terrain, forest |
| — | NREL NWTC M5 | — | — | **removed** (2026-11-01) | — |
| — | FINO1, Testfeld BHV, rotor-inflow LES (Zenodo) | — | — | open | **not usable**: spectra and statistics only, or synthetic |

**Proposal.**
- **Tier 1 (now, here):** A and C, plus MoTUS (B) as it is.
- **Tier 2 (the user's PC, or a token):** D.
- **Tier 3 (requests; weeks):** E–G.

## 3. Segments

**A segment** is 1600 s of contiguous measured 3D wind (toward north, toward east, down; 20 Hz; a 10 Hz source resampled to 20 Hz), one flight per segment. MoTUS needs a re-conversion from its raw files for the vertical component (the current CSVs hold only the horizontal).

**Quality filter** (fixed before any look at the results):
- ≥ 99 % valid samples;
- no gap longer than 1 s;
- the sonic's own flags clean.

**Random starts, no overlap** (the advisor, 2026-11-28: random starting points over the whole record; the user: both together):
- as many segments per day as fit (floor(day / 1600 s));
- the day's slack spread at random between them, seeded per source and day; seed and start recorded per segment;
- every part of a record can be drawn, and no two segments of a day share wind;
- confidence intervals are grouped by day: segments of one day share the weather.

The first build (a fixed grid, 2026-11-28) is kept as `results/wd_grid_v1`; stage WS ran on it.

**Labels per segment, from the wind only:**
- mean speed and turbulence intensity σ_u / U (the class: light / moderate / strong by the P1 rule R1 at 10 m);
- day or night;
- source and site.

**Count.** WFIP2 alone has thousands of segments per station-year (54 per day); the run uses a **stratified sample**, not all.

## 4. Splitting (CLAUDE.md: each source split before any run)

The project's rule R4 (`analysis/staged/P1_rules.md`), from wind statistics only, never from flights:
- per class, the days are sorted by their median mean speed and alternate between calibration/dev and test;
- the lists are committed before any use of the days.

Per source:
- **MoTUS:** keeps its existing split (the 6 test days stay test).
- **WFIP2:** one side per **day** for **all stations**, so the same weather never lands on both sides.
  - The existing z21 split (`data/wfip2_days.csv`) is reused for every station.
  - Only days with a z21 split are used (2016-02-15 to 2017-01-31; 316 classified days). Days outside it are not used, so no new classification is needed.
- **ASIT:** `data/asit_days.csv` (`experiments/wd/asit_days.py`), from the 20-min record speeds of the dataset's own summary file. The result: 38 light (19 test), 65 moderate (32 test), 16 strong (8 test), 1 short day.
- **calibration/dev:** for development and the freeze, as now.
- **test:** never touched before the frozen run.

## 5. The frozen run (the advisor's "all in one")

1. **Freeze the flyers.** Ours (the E1 variant chosen after RC) and every competitor: IAE-R, IAE-R(s), VB, VB(s), E0 (PX4), plus CRC and A2 as in G3f if the user wants them. Tag the commit.
2. **Write the criteria before the run:**
   - metrics: L* at W = 20 and 50 m on the final pass, plus the agreed safety metric if the advisor accepts it;
   - per class and per source: paired HL ratios with 95 % CI;
   - the share of segments won;
   - the claims allowed, fixed.
3. **Size.** Proposal:
   - about **600 test segments**: 200 per wind class, spread over the sources and sites;
   - × 6 flyers × one vibration drawn per flight from the measured library = **3600 flights**;
   - at about 100 flights per hour on the user's MATLAB: about **36 h**;
   - the vibration is drawn per segment, not crossed, to keep the size.
4. **One run, all flyers, the same segments** (paired).

## 5b. Station formats (checked on one file each, 2026-11-28)

**Ready now** (RM Young 81000 `.dat`, the existing WFIP2_CONVERT format, axes documented):
- z18: 3 and 10 m;
- z21: 3, 10 and 21 m;
- z23: 3 and 10 m.

The 10 and 21 m sonics are used; 3 m is too low for a flight at 20 m.

**Need their documentation (sonic axes and units) first:**
- z09, z10, z11: PNNL, 20 Hz ASCII, 30-min files;
- z13, z16: LI-COR `.ghg` archives;
- z15: daily text, about 10 Hz;
- z20, z22: hourly integer files, 20 Hz.

**Station coverage** (one day per month checked):
- z21 and z23: 2016-02 to 2017-01;
- z18: 2016-02 to 2017-04, with gaps;
- z09–z11, z20, z22: 2016-04 to 2017-03/04;
- z13, z16: 2015-10 to 2017-03.

**The cutter** (`experiments/wd/wd_segments.py`, test `tests/test_wd_segments.py`):
- one station-day is about 100 MB to fetch and gives 54 segments;
- it is stored as a 3–5 MB `.mat` (int16 cm/s);
- first dev day (2016-03-01, z21 21 m and z23 10 m): 108 segments, all pass the quality filter.

**ASIT format** (checked on files of 2019-10-16):
- 20-min files at 20 Hz;
- the streamwise speed keeps its mean and trend;
- the cross-stream component is detrended;
- one mean direction per file;
- 'yday' is the file's middle.

**Rebuilt** as streamwise along the file's mean direction plus the cross-stream fluctuation.

**Limitation:**
- within a file the direction is constant apart from the fluctuation;
- it steps at file boundaries (e.g. 144° to 169° between two files);
- slow direction changes are therefore coarser than in WFIP2 and MoTUS.

Results are reported with and without ASIT. Some files hold no series; they are left invalid and the quality filter drops those segments.

## 6. What can start now (no decision needed)

1. Commit the R4 day splits: ASIT done (`data/asit_days.csv`); the WFIP2 stations after their coverage is listed.
2. Fetch and convert **dev** segments first (WFIP2 by station, ASIT), and the segment quality filter. Develop the reader (`wpn_wind_data` already takes 20 Hz N-E CSV) and the segment table.
3. Switch moderate and strong from synthetic Dryden to the **measured** WFIP2 series. This changes the truth: it is a new stage, not compared with old numbers.
4. Test segments are fetched only when the flyers are frozen.

## 7. Decided (2026-11-28; the user: "m quyết định xem cái nào phù hợp ổn")

1. **Sources:**
   - **WFIP2** z18 (10 m), z21 (10 and 21 m) and z23 (10 m); z09–z11 are added only if their sonic axes and units are documented before the freeze;
   - **ASIT** (with the limitation above; results also without it);
   - **MoTUS**.

   NEON, ICOS, ARM and NCAR are not waited for. They are blocked here, or orders taking weeks; they can be a later extension.
2. **Size:**
   - **600 test segments, 200 per wind class**, drawn at random (recorded seed) from the test days' segments that pass the quality filter;
   - within a class, equal shares per source as far as the class has segments there; if a class has fewer than 200 test segments, all are used and the number is reported.
   - **Flyers:**
     - **ours = one mechanism**: the EKF (with the drag calibration that every flyer gets) plus process noise learned from the rehearsed outages. It replaces E1h's noise estimate, the gust measurement and model choice, and the drift correction (the advisor: no assembly of blocks). Kept whatever the RC result: with room it targets L* and safety, without room safety;
     - **ablations:** E1h and E1hd (the earlier assembled design);
     - **competitors:** IAE-R, IAE-R(s), VB, VB(s), E0 (PX4).
   - 8 × 600 = **4800 flights**, about 48 h on the user's MATLAB.
3. **Strata:**
   - wind class × source;
   - the vibration level (low / mid / high) is assigned in rotation within each class, a third each, so it can be reported per level;
   - day / night is logged, not a stratum.
4. **Metrics, both fixed before the frozen run:**
   - **primary:** the advisor's L* of the final pass (W = 20, 50 m), paired HL ratios with 95 % CI per stratum and overall;
   - **secondary:** the self-decided L* (the flyer stops on its own bound; at equal miss rate), written in its own criteria file before the run and shown to the advisor.

**Order:**
1. **RC result (2D).** The one-mechanism flyer is designed and checked in 2D on dev segments (fast iteration; criteria first).
2. **Port to 3D (stage 3D-a of PLAN_v4).** The 3D simulator has the B3a plant, E0-3D and Lg-3D (B3a–B3c PASS); not yet ported:
   - our flyer;
   - the competitors IAE-R / VB (both readings) and E0 (PX4);
   - E1h and E1hd (ablations);
   - the NM mission (return, figure-eight calibration, run-up with rehearsals, final pass);
   - the measured-segment wind input (3 components).
   Staged checks as B3b.
3. **3D pilot of moderate size on dev segments** (the user's rule: a pilot before each large run): mechanics, run time.
4. **Freeze** every flyer (tag); the frozen-run criteria committed; the test segments built.
5. **The one run in 3D:** 600 test segments × 8 flyers. The 3D run time per flight is to be measured in step 3: B3b/B3c took 340–780 s per flight on a shorter mission. If the size does not fit, the cut is decided before the run (fewer flyers or segments), never after.

**Limitation to state in the paper.** The sonics are at 3–21 m and a single point; the drone flies through the field (Taylor's hypothesis, as now).
