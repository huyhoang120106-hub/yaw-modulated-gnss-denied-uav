# RF: the whole filters on recorded real flights, GNSS hidden (rules; written before any filter has seen any of these logs)
User 2026-12-26: "Viết luật bay thật", after the question whether the paper as it is reaches a Q1 journal. **Rules, evaluator and tests only. Each stage below starts only when the user names it.**
Amended the same day, before any log was opened: the user named stage 0 and then handed over the whole test ("m phải xử lý hết cho t"), so stages A and B follow without a new question if the stage before them allows it. Counting tool: `experiments/rp/rf_count.py`.

## 1. Question and place in the paper
E2 has beaten its rivals in simulation with measured wind (S8). Real flights have tested its wind law only (`RL.md`). Does the **whole filter** still drift less than the published filters, and is its own error bound still honest, on the
sensors of real drones flown by other people?
Secondary evidence beside S8: never pooled with it, never called "flight tested" (recorded flights, replayed; the drone did not fly the filter's error). E2 v5, its scales and the rivals stay closed whatever comes out.

## 2. What is already known, said openly
- The surveys `RP_survey.md` and `RP2_survey.md` asked for 80 vehicles on each board family alone and said NOT ENOUGH. **Those verdicts stand and are reported.** This is another, smaller question (Section 5). It is asked after the counts
  were known, and before any filter output on these logs exists.
- In the samples opened so far: 37 vehicles with a usable flight, 22 dev and 15 test. 15 is too few. Both pools hold 1288 vehicles with two logs; 360 were opened. The rest is expected to hold about 100 more, uncertain by half.
- On the Matrice 100 (`RL.md`) a drag fitted only on the short part before the cut made the bound several times too small. **This is the main risk here.** Windows are longer (300 s before the cut instead of 60-130 s).

## 3. Data
- Source: PX4 Flight Review public logs, "publicly available under CC-BY PX4 license"; index of 2026-12-23. Boards Pixhawk 4 (V5), 6C, 6X. Usable = rules U0-U6 of `RP_survey_criteria.md`, all instances of a topic read (bug L41), double uploads removed.
- **All** vehicles with at least two logs in both pools: those already opened keep their logs; for the others two logs drawn with `random.Random(92104)`. Split by vehicle as before (SHA-256 of `rp1:<uuid>`), never both halves.
- **R7, an outage counts if** before the cut there are at least 300 s with GNSS, at least 60 s of them faster than 3 m/s, and the ground velocity varies by at least 1.5 m/s (standard deviation) in its weakest horizontal direction,
  because otherwise drag, mounting offset and wind cannot be told apart; and after it 60 s inside the same usable window. Judged from the GNSS velocity before the cut only.
- **Cuts, fixed by rule:** the earliest valid one; the last one, 60 s before the end of the window, if at least 60 s later; one halfway if both gaps are at least 60 s. At most 3 per flight, 2 flights per vehicle. Every cut is replayed from the
  start of the window. Nobody looks at a flight to choose a cut.
- Published per log: `log_id`, counts, numbers. No coordinates (used in memory only, for gravity and magnetic declination), no names, no link to an uploader. Logs are deleted after use, never committed.

## 4. Filters
Ten: `e2cm5`; IAE `iaer1005`, `iaer1005_q10`; VB `vb5`, `vb5_q05`; PX4 `e0p_def`, `e0p_def_hd`; Crocoll `crc5x_pool`; no learning `e0cm5_pool` (law from S7) and `e0cm5_dev` (one law fitted on the dev vehicles). Algorithms, tunings and scales as at S8.
In each family the variant with the smaller error **on the judged half** is the opponent (in the rival's favour).
- **Vehicle layer, one for all:** a real drone has no known mass, drag or mounting offset. One function fits a drag coefficient and a constant body-axis offset, with their uncertainty, from the log before the cut, and gives the same values to every
  filter that uses drag. IAE and VB thereby get a calibrated drag that they did not have at S8, so **their gap to E2 should be smaller here**. Crocoll estimates its own drag, as published. No setting by hand for any vehicle.
- **Sensor noise, one for all:** by the device id written in the log, from that sensor's datasheet (`SOURCE:`); unknown id = the noisiest of the table. Vibration is measured by each filter as at S8.

## 5. Stages
| stage | what | ends with |
|---|---|---|
| **0. Count** | open the remaining logs, count the valid outages; no filter runs | **at least 30 test and 20 dev vehicles: go on. Otherwise STOP**, no comparison |
| **A. Build, dev vehicles only** | converter, vehicle layer, replay; checks V1-V3; `e0cm5_dev` | code and constants committed; dev table reported to the user, good or bad |
| **B. Judge** | the test vehicles, once, on GitHub (MATLAB); `experiments/ml/rf_eval.py` | report, then STOP |

- In stage A only the converter and the vehicle layer may change, and only to pass V1-V3 or to lower the mean log error over **all ten filters**; never because of E2's own result.
- **V1** a simulated flight written in the log format and replayed gives the simulator's position errors within 1 cm. **V2** no GNSS sample reaches a filter after the cut. **V3** before the cut every filter stays within 3 m (95th percentile) of GNSS;
  an outage where one filter does not is dropped for all, and more than 10 % dropped means no result.
- Stage B needs V2, V3 and complete tables, else no comparison is printed. A filter that diverges counts as 500 m; it is not dropped.
- **Why 30 vehicles** (paired log ratio of the error 40 s after the loss, spread as in the S8 flights, 2 outages per vehicle, one-sided 5 %): if the real effect is only half that of S8, 30 vehicles show E2 ahead of IAE, VB, PX4 with probability
  0.93, 0.91, 0.62; 15 vehicles with 0.72, 0.69, 0.40.

## 6. Reading, fixed now (test half; every vehicle counts once; 90 % bootstrap over vehicles)
| | measure | verdict |
|---|---|---|
| **F1** | horizontal error 40 s after the cut, rival / E2 (geometric mean, floor 2 m) | BETTER: lower end > 1; WORSE: upper end < 1; else LEVEL |
| **F2** | real error inside E2's own 95 % ellipse, no tuning | at least 80 % of the outages (the limit used in RL-1) |
| F3 | log score, learned law minus the better constant law | BETTER / LEVEL / WORSE |

- **CONFIRMED:** F2 met, E2 BETTER than IAE and VB, not WORSE than PX4.
- **NOT CONFIRMED:** E2 WORSE than IAE, VB or PX4, or F2 not met.
- **PARTLY:** anything else.
- Always printed, not part of the reading: Crocoll; the constant laws; errors at 20 and 60 s; the S8 stop rule with the frozen S7 scales (safe time and lost share at +-10 and +-25 m).
- 40 s, because the S8 errors at 40 s are published (`S8_error_40s.csv`), so simulation and real flights can stand side by side.
- **Whatever comes out goes into the paper**, NOT CONFIRMED included.

## 7. What this cannot show
- **Not that learning the wind lowers the drift:** in simulation E2 is only 9 % better than the strongest filter without learning at 40 s, and 30 vehicles would see that with probability 0.24. Expect LEVEL against Crocoll and the constant laws; LEVEL is not equality.
- The reference is the drone's own GNSS (about 2 m). Speeds are low (median 2-5 m/s). Nobody measured the wind. The owners' airframes are unknown.

## 8. Expected (HYPOTHESIS)
E2 ahead of IAE and VB, by less than at S8; ahead of or level with PX4; level with Crocoll and the constant laws. **F2 is the open one:** real vibration, unknown mounting and a drag learned in flight can make the bound too small. PARTLY or NOT CONFIRMED is a real possibility.

## 9. Amendment: a larger pool (user 2026-12-26, "Mở rộng kho log"; written before any log of it is opened)
- **Why:** stage 0 ended with 20 test vehicles of the 30 needed (`RF_count.md`). That verdict stands and is reported. The need of 30, the rules U0-U6 and R7, the cuts, the split and the reading of Section 6 **do not change**.
- **What:** every vehicle not drawn before that has a public log of at least 360 s (shorter ones cannot hold 300 s before and 60 s after a cut), same index, same filter of the index fields, on **any** autopilot board that is not a simulator (board name empty or with SIM, SITL, HIL, X86), and
  on the three first boards the vehicles with a single log. Two different logs drawn with `random.Random(92105)`, one if there is no second; an all-zero vehicle id is left out. Count from the index: 7934 logs of 6061 vehicles.
- **All of them are opened, however the count stands on the way**; the first pool stays in. Code: `rf_count.py --ext`, planted tests first. If the test half still has fewer than 30 vehicles: STOP for good, no third pool.
- **Known when this was written:** the counts of the first pool, and two debugging outages of stage A on dev logs (`RF_count.md`). No filter has seen a test log.
- One maker's fleet could fill the table: the report gives the vehicles per board, and F1 again without the board that has the most vehicles (descriptive).
- **Added 2026-12-26 after about 180 logs of this pool were opened: rule U7.** A log whose accelerometer is PX4's simulated one (device type 0x14) is not a real flight and does not count. At that moment 18 opened logs had one and none of them was usable, so no count changes.
- Sensors not in the table of `rf_params.m` get the noisiest values, as before; the table may be extended from datasheets on dev, before stage B.
- If the count allows it, stages A and B follow without a new question (user, 2026-12-26: "m phải xử lý hết cho t").

## 10. Stage A in steps (written 2026-12-26 before any dev table exists; stage A starts only when the count has reached 30 test vehicles)
The simulated flights gave every filter the start uncertainty of S8 (compass 1 deg, accelerometer never calibrated). Real drones differ, so the start setting is chosen on dev, **one for all vehicles and all filters**, from nine fixed in advance:
- compass heading, std: 1 deg (S8), 3 deg, 0.3 rad (PX4 default `EKF2_HEAD_NOISE`);
- accelerometer bias and tilt at the start, std: as at S8; 0.2 m/s^2 and 0.1 rad (PX4 defaults `EKF2_ABIAS_INIT`, `EKF2_ANGERR_INIT`); 0.05 m/s^2 and 0.02 rad (a calibrated sensor). The PX4 port as shipped keeps its own.

| step | flights | gives |
|---|---|---|
| **A1** | first outage of the first 40 dev vehicles (fewer if there are fewer), nine settings, the nine filters without `e0cm5_dev` | the setting with the smallest **mean log error at 40 s over all nine filters**, every vehicle once; within 1 % the lower number (S8 = 1). A setting that drops more than 10 % of the outages (V3) cannot be taken (`rf_settings.py --choose`) |
| **A2** | all dev outages, `e2cm5` alone, that setting | the constant law of `e0cm5_dev`: recipe of the S7 constant law, every vehicle once (`rf_settings.py --law`) |
| **A3** | all dev outages, all ten filters | V1-V3 and the dev table (`rf_eval.py --half dev`), reported to the user, good or bad; then the freeze |
- If A3 breaks V3 or shows a fault of the converter, the fault is repaired and A3 flown again; every repair is listed in the report. E2's own rank is never a reason.

## 11. Amendment to the sensor layer: barometer noise (2026-12-26, stage A, dev logs only; no test log has been opened by any filter)
- **Fault:** the replay took S8's barometer noise, 0.1 m (the resolution of the sensor), over to real flights. Real barometers on a flying drone also feel its own and the wind's pressure: on the 141 dev logs, before the cut, barometer minus GNSS height has a standard
  deviation of 1.5 m (median log; 10-90 %: 0.8 to 3.9 m). On dev log `188ec1ea` a step of 7.7 m in level flight made E2's horizontal velocity jump by about 40 m/s, 10.6 s after the cut (error 1.9 m before it, 102 m 4.4 s later).
- **Repair:** 3.5 m, the published default of PX4 (`EKF2_BARO_NOISE`), **for every filter**; the PX4 port has had this value all along. Not fitted to anything.
- Allowed by Section 5 (a fault of the layer between log and filters, the same for all); the reason is not E2's rank: every strapdown filter was hit.
- **A1 is flown again from the start** with it; the nine settings and the rule of choice (Section 10) stay. The unfinished first table is not used for any choice; its state after 10 logs is kept in `RF_stageA.md`.

## 12. Amendment to the sensor layer: one compass sample, one use (2026-12-26, stage A, dev logs only; no test log has been opened by any filter)
- **Fault:** the replay gave the filters a heading at every 200 Hz step, as S8 does. In S8 every step has a new noisy heading. A recorded compass gives about 2 samples a second (median of the 141 dev logs), so the replay repeated each one about 100 times, carried by the gyro, with its variance
  multiplied by the number of repeats. A filter with a fixed variance does not mind. **IAE and VB adapt the variance from their residuals**: repeats leave small residuals, so they took the compass for nearly perfect (0.6 to 6.5 deg per step instead of 172) and turned their attitude to it.
- **Seen in** the first complete A1 table: IAE 230 and VB 176 m at 40 s, far worse than the bare IMU (59 m, median of 141 logs) and than the same filter without adaptation (24 m). **Tested** on three dev logs with only the heading variance held: IAE 646 (accelerometer variance held; above 500 with all adapted) -> 34, 323 -> 7, 212 -> 20 m.
- **Repair, for every filter that takes a heading:** a compass sample is used once, in the step in which it arrives, with the variance of the setting (`rf_step.m`). In IAE and VB the compass becomes a group of its own with its own epochs, as the barometer and the GNSS already are (`rf_akf_step.m`; the frozen
  `akf5_step.m` is not edited, S7 and S8 are not touched). No filter's own settings change. The initial heading variance follows the setting too (it had the same multiplier).
- **This helps the competitors, not E2.** It is made because a comparison against a competitor we broke is worth nothing (Section 5: a fault of the layer between log and filters).
- **A1 is flown again from the start**, same nine settings, same rule. The table of run 51996578173 is not used for the choice; it stays in `RF_stageA.md`.

## 13. Amendment: GNSS position noise, compass variance, constant law (2026-12-27, stage A, dev logs only; no test log has been opened by any filter)
Found in the final A1 table and in A2 (run 52026866474, E2 on all 336 dev outages). None is made because of E2's rank; who gains is written with each.
- **GNSS position, every filter.** *Fault:* the filters still carried S8's receiver model: a white error and a slow one (time constant 60 s, together 2.5 m CEP) that a filter estimates and takes off. In S8 the error is taken against the true position. Here it is taken against the **logged GNSS position
  itself**, which by definition has no error of its own. On 48 of 141 dev logs the logged position wanders more than 3 m from its own velocity over the flight; the strapdown filters called that wander a receiver error and stayed away from the reference: 49 of 336 outages (14.6 %) failed V3,
  most of them at 3 to 5 m, with **the same number for E2, IAE, VB, Crocoll and the constant law** (A1), while the PX4 port, which has no such state, stayed below 1 m.
  *Repair:* one white GNSS position noise of 0.5 m for every filter, the PX4 port included (`EKF2_GPS_P_NOISE` default; vertical 1.5 times, as PX4), and no slow error. *Gains:* the strapdown filters alike, against PX4. The V3 limits (3 m, 10 %) stay.
- **Compass variance of IAE and VB.** *Fault:* Section 12 gave their adaptation the compass as a group. Used once per sample its variance still shrinks to 1-8 deg, because a real compass is wrong slowly (disturbance, offset) and residuals do not show that. This undoes the one setting "for all filters" of Section 10: A1 had
  rejected 1 and 3 deg for every filter. Neither paper adapts a compass. *Tested* on dev logs with IAE, error at 40 s: compass held 174 -> 15, 222 -> 105, 379 -> 102 m; accelerometer or barometer held instead: no change. *Repair:* the compass has the variance of the setting in every filter and is not adapted.
  *Gains:* IAE and VB, against E2.
- **Law of `e0cm5_dev`.** *Fault:* the recipe averages the structure functions over the vehicles; on 5 of 122 vehicles the alignment breaks down (no compass sample at all, a compass disturbed by 45 % of the field, aerobatics) and E2 "learns" winds of up to 245 000 m/s: the mean gives sigma 15 693 m/s.
  *Repair:* only outages on which E2 meets V3, and the **median** over the vehicles instead of the mean. *Gains:* the constant law, against E2.
- Vehicles with a broken alignment are **not** taken out by hand: V3 decides, and a filter that diverges counts as 500 m (Section 5).
- **A1 and A2 are flown again from the start** with all three, same nine settings, same rule of choice. The tables of runs 52014147019 and 52026866474 are not used for any choice; they stay in `RF_stageA.md`.

## 14. Amendment: compass rule R8 and the scale of real flights (2026-12-27, after the dev table A3 and before any filter has seen a test log; user: "Thêm hai luật rồi mở")
Both are written after a look at the dev half, so they are not blind to dev. They are blind to the test half. Sections 5 and 6 (thresholds, F1-F3, the reading) do not change.
- **R8, an outage counts only if the drone's compass was usable before the cut:** the heading of the magnetometer samples (turned by the vehicle's own logged attitude, declination taken off) spreads at most **20 deg** (standard deviation around its mean) against the logged yaw,
  from the start of the window to the cut. No sample at all: out. Computed by the converter from the log alone; no filter output, no GNSS position and nothing after the cut enters. The same for every filter; a constant offset does not count against a flight.
  - *Why:* A3 dropped 9.8 % (limit 10 %), and vehicles drawn from dev at the size of the test half break the limit in 46 % of the draws, which would end the test without any result. 13 of the 33 drops are one PX4 variant that follows a bad compass. With R8 5.1 % are dropped on dev (15 of 297, 106 vehicles), and the chance falls to 1.4 %.
  - *Who gains:* E2 a little (dev, rival / E2 with a rule of the same size: IAE 1.48 -> 1.55, VB 1.40 -> 1.48, PX4 1.93 -> 1.98). Therefore the judge **always prints the numbers without R8 too**, and the paper gives both.
  - 20 deg is the value put to the user before it was tried in the converter; it is not moved afterwards.
- **F4, safe time at equal safety (side result; it cannot change the reading of Section 6).** The S7 scales come from simulation and do not carry over (dev: every filter loses about 20 % at +-10 m). So the step S7 -> S8 is repeated on real flights (`experiments/ml/rf_scale.py`):
  - *Dev half:* for each filter and each corridor (+-10 m judged, +-25 m beside it) the smallest scale of 0.1, 0.2 ... 10 with at most `a` lost outages; `a` from the function that set it for S7 (`s78_eval.margin`: 5 % lost at most, 90 % sure, design effect from the data, clusters = vehicles). In each family the filter with the longest mean safe time is the opponent.
    Written to `RF_scales.json`, committed, frozen.
  - *Test half, once:* safe time = time from the cut to the filter's own stop, 0 if the error passed W/2 before it, 60 s at most. E2 is SAFE if it loses no more than the 95th percentile that a correct scale gives (`s78_eval.x_max`). Ratio of mean safe times, E2 / opponent, 90 % bootstrap over vehicles: BETTER, LEVEL, WORSE.
  - *Reading:* not SAFE = no claim; BETTER than IAE, VB and PX4 = "stays safe longer at equal safety on recorded flights"; else PARTLY or WORSE by name. A pair whose lost shares differ by more than 2 points is marked. Printed beside it: E2's own filter with one fixed stop time chosen the same way
    (does its own bound carry information on real flights?).
- **Repair 9, scoring, every filter:** an epoch without a logged GNSS position counted as a loss (3 of 336 dev outages, lost for all ten filters at once). It says nothing about a filter: it is now skipped, and an error time without a logged position takes the next one within 2 s. The errors of A3 do not change.
- The start setting (A1) and the constant law of `e0cm5_dev` (A2) stay as chosen. **A3 is flown once more**, only to write the stop time of every scale; its errors at 20, 40, 60 s must repeat. Then scales, freeze (now also the filters' own code and this file), stage B once, report, STOP.
- **Correction of the dev numbers above, before the freeze (2026-12-27, run 52062862713; the rule, 20 deg and the code are as committed in e3e6144).** They came from a side check that turned each compass sample by the vehicle attitude of the next GNSS epoch, up to 0.2 s late; on fast-yawing drones that alone gives up to 24 deg.
  The converter takes the nearest logged attitude, as the rule says. With it R8 takes out 32 of 336 outages (not 39); V3 then drops 17 of 304 = **5.6 %** (not 5.1), 103 vehicles and 287 outages stay; the chance of no result is **3 %** (not 1.4; without R8 46 %).
  Rival / E2 with R8: IAE 1.49, VB 1.42, PX4 1.89, Crocoll 1.27; without: 1.48, 1.40, 1.93, 1.26. **R8 hardly helps E2**, less than stated above.
- **Frozen scales** (`RF_scales.json`, from `RF_dev_outages.csv.gz`), E2 2.6 at +-10 m and 2.5 at +-25 m; opponents IAE `iaer1005` 2.9 / 3.4, VB `vb5_q05` 2.9 / `vb5` 3.2, PX4 `e0p_def` 2.0 / 2.4, Crocoll 2.8 / 3.2.
