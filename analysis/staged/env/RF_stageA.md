# RF stage A (dev vehicles only): running notes, repairs and results
Rules: `RF_criteria.md` Sections 4, 5, 10. Every repair is listed here with its reason. No test log is read in this stage.

## Repairs and findings
1. **Sensor table** (2026-12-26, before any filter run on GitHub): ICM-45686 accelerometer noise 110, not 70; five parts added; device types of PX4 before 2021 translated (`rf_convert.part`).
2. **A1, first request** (run 51989061918): died before MATLAB, Python packages not visible under `python -I`; workflow repaired.
3. **A1, second request** (run 51989329313), part 15, log `2bdb1be2`: the alignment filter broke down 5.6 s after the start of the window (tilt error 4 -> 67 deg in 0.2 s), and the scoring stopped on an empty list.
   - Cause, tested on this log: the compass heading is made with the filter's own tilt (as PX4 does); at a magnetic dip of 71 deg a tilt error enters the heading 2.9 times larger, and with a trusted heading (1 deg, the S8 setting) the two feed each other.
     The same compass errors (up to 14 deg) with the tilt taken from the vehicle: no breakdown. Heading 3 deg instead of 1 deg, all else equal: no breakdown.
   - A first explanation (compass disturbed by the motor current) was wrong: the compass error did not jump at that moment.
   - Nothing in a filter was changed: 3 deg and 0.3 rad are among the nine settings of A1. Repaired: a filter that breaks down before the cut gets no `pre95` (so V3 drops the outage for every filter) instead of stopping the run; an axis whose drag the flight cannot tell counts as "no calibration".
- Read over all 141 dev logs: the accelerometer agrees with the vehicle's own attitude and GNSS velocity (largest axis, median difference 0.05 m/s^2, 95 % of the logs below 0.25): the conversion is right. Compass against the vehicle's yaw: offset above 5 deg on 22 of 139 logs, above 15 deg on 6.

## How far the bare IMU of the dev logs drifts (descriptive, 2026-12-26)
`analysis/diag_rf/plain_imu_drift.py` on all 141 dev logs, first outage: plain integration of the IMU from the vehicle's own logged attitude and GNSS velocity, accelerometer and gyro offsets taken as constants of the 60 s before the cut. No filter, no drag, no wind.

| | 10 % | 25 % | median | 75 % | 90 % |
|---|---|---|---|---|---|
| error after 20 s, m | 3.4 | 5.6 | 9.4 | 16.7 | 35.9 |
| error after 40 s, m | 18.7 | 28.0 | 59.1 | 87.4 | 186.6 |
| tilt error after 40 s, deg | 0.3 | 0.4 | 0.9 | 1.5 | 2.4 |

- Not a limit and not a rival: the start comes from the vehicle's own filter. It is a yardstick: a filter much worse than this on a log needs a look at that log.
- First two finished logs of A1 (setting 1): `40d06109` plain 87 m, E2 230, PX4 as shipped 102, VB 504; `a6efa539` plain 29 m, E2 47, PX4 as shipped 107, VB 343. Two logs say nothing about a ranking. They do say that E2's own error bound can be far too small on real sensors (NEES 244 and 5, expected 2).

## Repair 4: barometer noise (Section 11 of the criteria)
- Known-answer check first: a synthetic flight (planted drag, offset, bias, constant wind, no noise) through the whole chain: E2's error 0.07 m 40 s after the cut. The chain itself is right.
- Drag is there on real drones: body x specific force against airspeed (`phys` fit, vehicle's own attitude, wind constant per minute), 141 dev logs: coefficient 0.16 1/s (median; 10-90 %: 0.11 to 0.24), residual 0.17 m/s^2 of a signal of 0.70.
- A1 before the repair, first 10 of 40 logs, geometric mean error at 40 s over nine filters, settings 1 to 9: 187, 166, 143, 196, 166, 136, 191, 146, 134 m; E2 205 to 97 m, PX4 as shipped 82 m, bare IMU on the same logs 76 m. **Superseded, not used for any choice.**
- Measured on 141 dev logs before the cut (`analysis/diag_rf/sensor_noise.py`), medians: barometer minus GNSS height 1.5 m; barometer against its own 10 s median 0.48 m, largest deviation 2.7 m; GNSS velocity 0.02 m/s per axis (0.06 assumed: fine).
- Effect on four logs picked because they were bad (replayed locally for diagnosis, E2 only, error at 40 s, before -> after, bare IMU, E2's own 95 % radius after the repair):

| log, setting | before | after | bare IMU | own 95 % |
|---|---|---|---|---|
| `188ec1ea`, 3 | 418 m | 16 m | 46 m | 37 m |
| `40d06109`, 1 | 230 m | 127 m | 87 m | 62 m |
| `124abdd6`, 3 | 91 m | 78 m | 34 m | 36 m |
| `24d76f77`, 3 | 1707 m | 86 m | 196 m | 64 m |

  The jumps are gone, the error now grows smoothly. On three of these four E2's own 95 % radius is still too small. Four picked logs give no rate; A1 and A3 will.
- The superseded run 51989329313 was cancelled after 14 finished parts; its second failure (part 1) was the scoring fault of repair 3, already fixed.

## A1, third request (run 51996578173, barometer repaired, complete: 40 logs, 9 settings, 9 filters) - superseded by repair 5
Error 40 s after the cut, geometric mean over 40 vehicles, m (`rf_settings.py --choose`):

| set | dropped (V3) | E2 | IAE | IAE q10 | VB | VB q05 | PX4 as shipped | PX4 heading | Crocoll | constant law |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 (S8) | 27.5 % | 126.3 | 262.8 | 273.3 | 201.9 | 195.9 | 68.4 | 179.9 | 151.6 | 112.6 |
| 3 | 7.5 % | 26.4 | 246.4 | 259.2 | 171.8 | 178.1 | 68.4 | 57.3 | 31.5 | 24.3 |
| 6 (chosen by the rule) | 7.5 % | 26.4 | 229.8 | 238.5 | 175.9 | 182.4 | 68.4 | 57.3 | 31.5 | 24.4 |
| 9 | 7.5 % | 25.1 | 199.8 | 236.0 | 183.3 | 189.1 | 68.4 | 57.3 | 36.1 | 23.7 |

- The compass is the setting that matters: trusted to 1 or 3 deg it spoils every strapdown filter on real logs; at 0.3 rad (PX4's default) the vehicle layer gives sensible values on all 40 logs (accelerometer bias and offset below 1 m/s^2; at 1 deg up to 67).
- E2 against the constant law: 26.4 and 24.4 m, no gain from learning the wind on these logs. E2's own 95 % ellipse holds the error on 75 % of the logs (limit of F2: 80 %).
- Dropped by V3 at sets 3, 6, 9: `0ee221e4` (3.5 m), `17f488b1` (3.1 m), `246ed330` (29.9 m; PX4 as shipped 7.4 m: a jump of the GNSS itself).
- **IAE and VB are worse than the bare IMU: not believed, looked at, and a fault of the replay.**

## Repair 5: one compass sample, one use (Section 12 of the criteria)
Local replays of three dev logs, IAE at setting 6, error at 40 s with parts of the adaptation held at the default (diagnosis only):

| log | all adapted | heading variance held | accelerometer variance held | both held |
|---|---|---|---|---|
| `c796fcce` | 212 m | 20 m | 215 m | 20 m |
| `0da9d0d7` | above 500 m (A1) | 34 m | 646 m | - |
| `7d89126e` | 323 m (A1) | 7 m | - | - |

After the repair (setting 6, local, error at 40 s, table of run 51996578173 -> repaired): `0da9d0d7` IAE above 500 -> 39 m, VB above 500 -> 41, PX4 heading 79 -> 79; `c796fcce` IAE 323 -> 17, VB 20 -> 17, PX4 heading 2 -> 2. A filter with a fixed variance does not notice, as expected. Picked logs, no rate.

## A1, fourth request (run 52014147019, barometer and compass repaired, complete: 40 logs, 9 settings, 9 filters) - superseded by repairs 6-8
Error 40 s after the cut, geometric mean over 40 vehicles, m (`rf_settings.py --choose`). The rule of Section 10 takes the smallest mean log error over all nine filters among the settings that drop at most 10 %; within 0.01 the lower number.

| set | mean log | dropped (V3) | E2 | IAE | IAE q10 | VB | VB q05 | PX4 as shipped | PX4 heading | Crocoll | constant law |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 (S8) | 4.498 | 35 % | 133.4 | 77.7 | 64.4 | 70.0 | 62.0 | 68.4 | 109.7 | 151.4 | 115.8 |
| 2 | 4.106 | 22.5 % | 64.6 | 53.9 | 50.1 | 48.0 | 46.7 | 68.4 | 99.3 | 76.7 | 54.8 |
| **3 (chosen)** | 3.759 | 7.5 % | 26.1 | 52.3 | 51.8 | 49.1 | 47.3 | 68.4 | 57.2 | 31.6 | 24.2 |
| 4 | 4.465 | 35 % | 132.7 | 70.2 | 58.8 | 67.2 | 58.4 | 68.4 | 109.7 | 151.2 | 115.7 |
| 5 | 4.092 | 20 % | 61.2 | 54.3 | 51.4 | 47.9 | 46.8 | 68.4 | 99.3 | 72.9 | 51.9 |
| 6 | 3.759 | 7.5 % | 26.1 | 52.2 | 51.5 | 49.4 | 47.4 | 68.4 | 57.2 | 31.6 | 24.3 |
| 7 | 4.439 | 30 % | 122.1 | 66.5 | 65.9 | 59.8 | 60.6 | 68.4 | 109.7 | 146.9 | 104.6 |
| 8 | 4.096 | 20 % | 53.4 | 58.7 | 55.5 | 51.6 | 48.5 | 68.4 | 99.3 | 73.7 | 47.1 |
| 9 | 3.778 | 7.5 % | 25.1 | 54.3 | 55.1 | 48.4 | 47.0 | 68.4 | 57.2 | 37.1 | 23.7 |

- Setting 3 was in force for A2 below: heading 0.3 rad (PX4's default), accelerometer bias and tilt at the start as at S8.
- 40 dev vehicles, chosen on this table: a setting, not a result. Nothing here goes into the paper as a comparison.
- E2 against the constant law: 26.1 and 24.2 m: no gain from learning the wind on these logs (Section 7 said this test cannot show one).
- E2's own 95 % ellipse holds the error on 78 % of the logs (F2 asks for 80 % on the test half).

## A2, first request (run 52026866474, E2 on all dev outages, setting 3, complete) - superseded by repairs 6-8
- 336 outages, 141 logs, 122 vehicles. The same as A1 on the 40 common outages (largest difference 1 mm).
- Off GNSS before the cut (V3): 49 outages, 14.6 %; the limit is 10 %.

| cause | outages |
|---|---|
| the logged GNSS position wanders against its own velocity (rank correlation with `pre95` over the logs: 0.92) | 35 |
| jumps or a large drift of the GNSS position itself (`246ed330`, `6ca79cb1`) | 6 |
| alignment broken: no compass sample (`ea3bd672`), no usable delay (`1e3731d8`), compass field spread 45 % (`f3e4b311`), aerobatics up to 810 deg/s (`feae08b1`) | 8 |

  (three outages of `57321576`, whose compass is off the vehicle's yaw by 34 deg (standard deviation), are counted in the first row)
- E2 at 40 s: geometric mean 28.6 m, median 24.5 m; inside its own 95 % ellipse on 77 % of the outages (73 % with every vehicle once).

## Repairs 6-8 (Section 13 of the criteria)
6. **GNSS position noise** 0.5 m white for every filter, no slow error.
7. **Compass not adapted** in IAE and VB. One part of the adaptation held at a time, setting 3, IAE, error at 40 s (local replays; four of the six logs picked for being the worst):

| log | all adapted (A1) | accelerometer held | barometer held | compass held |
|---|---|---|---|---|
| `dcd58e82` | 174 m | 166 | 182 | **15** |
| `d1dbb754` | 222 m | 217 | 198 | **105** |
| `9069b687` | 379 m | 296 | - | **102** |
| `6d213be1` | 154 m | 247 | 187 | - |

8. **Law of `e0cm5_dev`**: outages that meet V3, median over the vehicles. On the superseded A2 table: sigma 0.91 m/s, T 9.9 s, q 0.064 (107 vehicles, 287 outages) instead of sigma 15 693.

Both repairs together, first outage of three logs that V3 had dropped and of `dcd58e82` (local, setting 3): `pre95` of E2 3.8 -> 1.2, 3.1 -> 1.9, 3.5 -> 0.9 m, `dcd58e82` 2.7 -> 0.7 m. Error at 40 s, E2 / IAE, repaired: 41 / 6, 37 / 21, 22 / 25, 26 / 8 m. Four picked logs, no rate; IAE is a much stronger rival than in any table above.

## Every sensor model carried over from S8, gone through once (2026-12-27)
| model | S8 | on real logs | in force |
|---|---|---|---|
| barometer noise | 0.1 m | 1.5 m against GNSS height (median log) | 3.5 m, PX4's default (repair 4) |
| compass noise | 1 deg, a new white error at every step | about 2 samples a second, slow errors of 1-80 deg | setting of A1, once per sample, not adapted (repairs 5, 7) |
| GNSS position | white and slow error, 2.5 m CEP | the logged position is the reference | 0.5 m white, PX4's default (repair 6) |
| GNSS velocity | 0.06 m/s | 0.02 m/s | as S8 |
| GNSS delay | none | fitted per flight by the converter | fitted |
| drag, mounting offset | known to 15 % | unknown vehicle | fitted before the cut, the same for all |
| gravity, earth field | constants | by place and date | by place and date |
| gyro and accelerometer noise | datasheet | datasheet of the part in the log (Section 4); vibration is larger than that | **left as committed.** A larger noise would mostly widen the filters' own ellipses, and E2's is at 77 % with a limit of 80 % (F2): not touched, because it would be a change in E2's favour |

## A1, fifth request (run 52032939847, all repairs in, complete: 40 logs, 9 settings, 9 filters): the setting in force
Error 40 s after the cut, geometric mean over 40 vehicles, m (`rf_settings.py --choose`, rule of Section 10).

| set | mean log | dropped (V3) | E2 | IAE | IAE q10 | VB | VB q05 | PX4 as shipped | PX4 heading | Crocoll | constant law |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 (S8) | 4.899 | 27.5 % | 139.5 | 164.0 | 165.9 | 159.6 | 146.2 | 70.0 | 115.4 | 162.5 | 120.7 |
| 2 | 4.361 | 12.5 % | 68.1 | 87.7 | 92.5 | 82.2 | 79.2 | 70.0 | 101.3 | 77.5 | 56.2 |
| **3 (chosen)** | 3.688 | 2.5 % | 27.2 | 40.5 | 44.7 | 39.2 | 38.9 | 70.0 | 58.1 | 33.9 | 25.0 |
| 4 | 4.893 | 30.0 % | 137.6 | 164.3 | 165.5 | 160.2 | 144.6 | 70.0 | 115.4 | 154.2 | 123.0 |
| 5 | 4.328 | 12.5 % | 65.0 | 83.7 | 88.6 | 80.0 | 77.5 | 70.0 | 101.3 | 74.0 | 52.5 |
| 6 | 3.685 | 2.5 % | 27.5 | 40.0 | 44.0 | 38.8 | 38.3 | 70.0 | 58.1 | 34.4 | 25.2 |
| 7 | 4.863 | 30.0 % | 129.2 | 160.4 | 163.3 | 151.6 | 144.7 | 70.0 | 115.4 | 158.4 | 107.3 |
| 8 | 4.271 | 12.5 % | 55.0 | 78.8 | 81.1 | 77.0 | 71.5 | 70.0 | 101.3 | 74.7 | 48.3 |
| 9 | 3.696 | 2.5 % | 25.8 | 40.5 | 44.6 | 39.9 | 39.0 | 70.0 | 58.1 | 38.7 | 24.5 |

- **Setting 3**: heading 0.3 rad (PX4's default), accelerometer bias and tilt at the start as at S8. Setting 6 is lower by 0.003; within 0.01 the lower number is taken. The same setting as before the repairs, so `r.set0` does not change.
- 40 dev vehicles, chosen on this table: a setting, not a result. Nothing here goes into the paper as a comparison.
- One log of 40 dropped (`246ed330`: the logged GNSS position itself jumps).
- The repairs did what they were for: IAE 52.3 -> 40.5 m, VB 49.1 -> 39.2 m, largest IAE error 792 -> 223 m, dropped 7.5 -> 2.5 %. E2 26.1 -> 27.2 m.
- E2's own 95 % ellipse holds the error on 70 % of the logs (78 % before the repairs; F2 asks for 80 % on the test half): the loose GNSS noise had also widened it. Every filter is too sure of itself here (57 to 75 %). Not touched, as written in the table above.
- E2 against the constant law: 27.2 and 25.0 m: still no gain from learning the wind on these logs.

## A2, second request (run 52040990608, E2 on all dev outages, setting 3, complete)
- 336 outages, 141 logs, 122 vehicles; the 40 common outages are those of A1 to 2 mm (the table's last digit). GNSS after the cut: none.
- Off GNSS before the cut (V3): 15 outages, 4.5 % (14.6 % before the repairs; limit 10 %), from 7 logs: `246ed330`, `6ca79cb1` (the logged GNSS position jumps or drifts), `1e3731d8`, `ea3bd672`, `feae08b1` (alignment broken, reasons above), `57321576` (compass 34 deg off the yaw), `98b789d3` (3.04 m against a limit of 3).
- **Constant law of `e0cm5_dev`** (`rf_settings.py --law`): sigma 0.912 m/s, T 9.96 s, q 0.0673 (117 vehicles, 321 outages, largest log residual 0.048). In `config/rf_params.m`.
- E2 on the 321 outages kept: geometric mean 27.6 m over vehicles, median 24.5 m at 40 s; inside its own 95 % ellipse on 77.6 % of the outages, 72.4 % with every vehicle once (F2 asks for 80 % on the test half).

## A3 (run 52043419178, ten filters on all dev outages, setting 3, complete): the dev table
`python3 -I experiments/ml/rf_eval.py --table RF_dev_outages.csv.gz --half dev` (the table is committed, log ids and numbers only). **Development half: seen before the freeze, not the result of the test.**

- Checks: C0 336 of 336 outages complete; C1 no GNSS after the cut; C2 rule R7; C3 33 of 336 dropped = **9.8 %, limit 10 %**; C4 109 vehicles, 303 outages kept.

| 40 s after the cut, every vehicle once | geo. mean error, m | rival / E2 (90 % interval) | verdict on dev | inside own 95 % ellipse |
|---|---|---|---|---|
| **E2** | 25.2 | - | - | **75 %** |
| IAE | 37.4 | 1.48 [1.35, 1.63] | BETTER | 61 % |
| VB (q 0.05) | 35.4 | 1.40 [1.29, 1.54] | BETTER | 66 % |
| PX4, with heading | 48.6 | 1.93 [1.69, 2.20] | BETTER | 83 % |
| Crocoll | 31.9 | 1.26 [1.15, 1.39] | BETTER | 65 % |
| constant law from S7 | 24.5 | 0.97 [0.93, 1.02] | LEVEL | 72 % |

- **F1:** E2 drifts less than IAE, VB, PX4 and Crocoll. **Learning the wind is not the reason here:** the same filter with a constant law is level (0.97), and its log score with the law fitted on dev is better than E2's (F3 WORSE, -1.57 [-3.52, -0.07]). HYPOTHESIS, not tested:
  what helps is what E2 and the constant-law filter share, the wind model with a slow and a fast part.
- **F2 NOT MET:** 75 % [69, 80] of the outages, every vehicle once, inside E2's own 95 % ellipse, 80 % needed. Every filter is too sure of itself (60 to 83 % where 95 % is meant). If the test half is the same, the reading is NOT CONFIRMED.
- The S8 stop rule with the frozen S7 scales: E2 lost 19.5 % at +-10 m and 15.1 % at +-25 m (limit in simulation 5 %), the others 18.9-21.2 % and 12.1-23.4 %. **A scale calibrated in simulation does not carry over to these real sensors, for any filter.**
- Read on dev, as written: "NOT CONFIRMED: its own bound is too small on real flights".

### Why 9.8 % were dropped
| filters off GNSS before the cut | outages | cause |
|---|---|---|
| every strapdown filter, PX4 mostly not (`1e3731d8`, `246ed330`, `6ca79cb1`, `ea3bd672`, `feae08b1`, `57321576`, `98b789d3`) | 15 | named under A2 |
| IAE and VB only (`57321576`, `98b789d3`) | 2 | same logs |
| PX4 with heading only (`02cf5c72`, `0c0a6833`, `341ae3df`, `96c1452d`, `c78c33d2`, `f3e4b311`; IAE and VB break down too on one outage of the last) | 13 | bad compass: 14-82 deg (standard deviation) off the vehicle's own yaw. The filter takes the heading as exact to 0.6 deg after some thousand samples, tilts, and its 5-sigma gate then refuses GNSS (`analysis/diag_rf/px4_hd_trace.m`) |
| PX4 as shipped only (`939b1bae`) | 3 | numerical breakdown of our port at 45-60 s: the yaw variance sits at its upper limit, then collapses. Not repaired: the port is closed since S8 |

- **If the test half is like the dev half, the chance that it drops more than 10 % and gives no result at all is 46 %** (130 vehicles drawn from the dev vehicles, 4000 times).
- With flights whose compass is more than 20 deg (standard deviation) off the logged yaw taken out: 5.7 % dropped on dev, 105 vehicles. Rival / E2 would then be 1.55, 1.48, 1.98, 1.31, constant law 0.99, coverage 77 %: a little better for E2, F2 still not met.
- Such a rule is a change of the criteria after a look at dev. It is not made here; it goes to the user before the test half is opened.

## A3 once more (run 52062862713): compass rule R8 and the scales of real flights
Flown only to write two new columns (Section 14 of the criteria, committed before it: e3e6144). `RF_dev_outages.csv.gz` is now this table. Still the development half.

- **Same errors:** 3360 rows; largest difference to run 52043419178: 0.37 m of 55 at 40 s (0.7 %, IAE on `9a23b2b17f`), stop times identical. The lost flags differ on 3 outages only (`48e113f8`: no logged GNSS position for a while, repair 9).
- **R8:** 32 of 336 outages out, 13 vehicles with them. V3 drops 17 of 304 = 5.6 %. 103 vehicles, 287 outages. Rival / E2: IAE 1.49 [1.35, 1.64], VB 1.42 [1.29, 1.56], PX4 1.89 [1.67, 2.16], Crocoll 1.27 [1.16, 1.41], constant law 0.97 [0.93, 1.02]. F2 76 % [70, 81], NOT MET; F3 learning WORSE.
  Dev reading unchanged: NOT CONFIRMED, own bound too small.
- **Scales** (`rf_scale.py --calibrate`; at most 4 of 287 lost at +-10 m, 3 at +-25 m). Mean safe time on the same flights the scales were chosen on, so a look, not a result:

| filter | scale +-10 m | safe time, s | scale +-25 m | safe time, s |
|---|---|---|---|---|
| **E2** | 2.6 | 10.1 | 2.5 | 16.3 |
| IAE (`iaer1005`) | 2.9 | 9.8 | 3.4 | 13.9 |
| VB (`vb5_q05` / `vb5`) | 2.9 | 9.7 | 3.2 | 14.3 |
| PX4 (`e0p_def`) | 2.0 | 8.0 | 2.4 | 12.0 |
| Crocoll | 2.8 | 9.7 | 3.2 | 14.2 |
| constant law (`e0cm5_dev` / `e0cm5_pool`) | 2.5 | 10.3 | 2.6 | 15.9 |

- In simulation E2 needed 1.2 to 1.3; real sensors ask for about twice that. At +-10 m the gain over IAE and VB is small (3 to 4 % on dev).
- Next: freeze, stage B once.
