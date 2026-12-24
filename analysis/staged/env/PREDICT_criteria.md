# PREDICT: predict the distance first, accept or refuse the mission, then fly (2026-12-24, written before any flight and before any wind of the new places was opened)

User: "Viết luật phép thử" (2026-12-24). Rules only; **no flight is authorised by this file**. Evaluator `experiments/ml/predict_eval.py`, test `test_predict_eval.py`, constants `PREDICT_frozen.json` (S7 only). E2 v5, the S7 scales and the rivals stay exactly as at S8.

## 1. Question
Before GNSS is lost, E2 already holds three numbers about today's wind (sigma, T, q). Can a formula turn them into **how many metres the drone will get**, in places it has never seen, well enough to accept or refuse a mission?
Words: a **prediction**, never "the limit". It does not make the drone fly farther than its own bound does (Section 2), and no claim "E2 chooses its speed" is made (stage SPEED: STOP).

## 2. Known before (S7 = 600 calibration flights; exploratory; `analysis/diag_next/predict_s7_table.py`)

| | +-10 m | +-25 m |
|---|---|---|
| flown / predicted, median: all; WFIP2, ASIT, MoTUS | 1.02; 0.99, 1.02, 1.19 | 1.04; 1.05, 1.03, 1.19 |
| one flight: half of them lie within | 0.82-1.31 | 0.81-1.43 |
| mean abs. log error: formula, one number for all | 0.292, 0.373 | 0.352, 0.471 |
| safe distance, gauge / E2's own bound in flight | 1.00 | 0.98 |
| gauge / rivals (IAE, VB; PX4 `_cm`; best constant law) | 1.20; 1.11; 1.08 | 1.35-1.43; 1.32; 1.24 |
| **gauge / simple rule** (60 s wind std on the same filter, `S7_rivals.json`), both fitted on S7 | **0.94** [0.92, 0.97] | 1.00 [0.97, 1.02] |
| the same, both fitted on two sites and carried to the third | 0.99 [0.95, 1.02] | 1.01 [0.98, 1.04] |

- **Fact against the idea:** at +-10 m the simple rule is as good or better, and S8 said the same (0.951). In strong wind the formula is ahead (76 / 66 m), in light wind behind (95 / 107 m).
- Any filter can propagate its own covariance ahead; what the rivals lack is the identified wind law. They are given their own bound DURING the flight, which knows at least as much as a forecast.
- At 14 m/s the gauge lost 11 of 139 dev flights, above the limit. The test is at 5 m/s only.
- **My expectation, written down now (HYPOTHESIS):** F1, F2, S1, S2 met; S3 LEVEL, so "SECOND CONTRIBUTION" is the most likely outcome and "HEADLINE" the less likely one.

## 3. New places, 360 segments (120 each), 5 m/s, seeds 97001-97360

| place | sensor | test half | draw |
|---|---|---|---|
| `hartheim`: forest, Germany | 29 m, 20 Hz, Zenodo 18769325 ... 18709856 (2020-2025) | days with odd sha256("hartheim\|YYYYMMDD"): 1035 | 12 months drawn at random (seed 20261224), 10 test days each, one segment per day |
| `isabel`: olive grove, Spain | 10 m, 10 Hz, Zenodo 16357742 | odd-hash days: 40 | round robin over the days, 3 per day |
| `fino1`: platform, North Sea | 40 m, 10 Hz, Zenodo 15826899 (2008) | all of 2008 (2007 = dev) | 40 light, 40 moderate, 40 strong; at most one segment per hour file; mean direction 90-180 deg left out (mast shadow, the record's own warning) |

- Pipeline of `S7_data_criteria.md` unchanged: random 1600 s starts, valid >= 99 %, gap <= 1 s, `wind_qc.py`, rule H, class label from the mean scaled to 20 m (exponent 0.2). The measured series is flown as it is. 10 Hz series are interpolated linearly to 20 Hz. Days are resampled whole.
- A place that cannot give 120 segments stops the test; the user decides. No replacement place after flights exist.
- Known in advance from half-hour means only: Hartheim is a very light-wind place (median 1.7 m/s at 20 m, p99 5.3). It is a stress case for every rule fitted on S7, ours included, not an average climate. Results are printed per place.
- The sonic's compass alignment is not needed: a constant rotation only turns the wind against the course.
- Converters are written and checked on dev days only. The test build prints counts, never wind values; the files go to a sealed branch as at S8.

## 4. Order (what "first" means)
1. **Stage A:** E2 alone flies the 360 segments only up to its final entry, while GNSS is still there. Export: seed, sigma, T, q. No outage is flown and no distance exists.
2. `predict_eval.py lock` writes P (predicted distance) and D (safe distance to accept) for both widths. The table is committed and **pushed to GitHub before stage B is requested**.
3. **Stage B:** the ten S8 flyers fly the 360 segments in full, once. The same seeds give the same flight up to the entry; check T1 proves it.
4. `predict_eval.py judge`, once. Then the report, then STOP.

P: where the formula's rms horizontal error reaches the tolerance. D: where 1.5 x its 95 % circle does; 1.5 is the one safety factor, the smallest on the grid with at most 17 of 600 S7 flights lost (17 at +-10 m, 15 at +-25 m).

## 5. Rules (per width; **+-10 m is judged**, +-25 m is always printed beside it)

| | question | met when |
|---|---|---|
| F1 | is the prediction right in new places? | median flown / predicted within 0.80-1.25 over all flights and in each of the three places |
| F2 | does it know more than one number for all days? | mean abs. log error of the formula minus that of the S7 median distance: upper end of the interval < 0 |
| S1 | is accepting by D safe? | lost <= 21 of 360 (5.8 %) and <= 8 of 120 in each place (95th percentile for a gauge calibrated on S7, day clustering 1.63, as P2 of S8) |
| S2 | does E2 + gauge complete more than published filters? | mean safe distance / rival at its frozen scale: lower end > 1 against each of IAE (2), VB (2), PX4 (3) |
| S2b | is it the learned wind? | the same against both constant laws |
| S3 | is the formula better than the simple rule? | BEATEN: the simple rule breaks the S1 limits while the gauge holds them, or lower end of gauge / simple > 1. WORSE: it holds them and upper end < 1. LEVEL otherwise |

Intervals: 2000 bootstrap replicates of whole days, 90 %. A flight without a final entry counts as lost in S1-S3; F1 and F2 need an entry, their number is printed.
F1 alone proves little at +-10 m: one number for all days would also have passed it on the S7 sites (0.84-1.19). F2 is there for that.

**Verdict**
- **HEADLINE** (F1, F2, S1, S2, S2b, S3 BEATEN): the paper may lead with "the drone knows before the loss how far it will get"; S8 is the second pillar.
- **SECOND CONTRIBUTION** (the same, S3 LEVEL): the paper leads with S8; the formula is a contribution of its own, and the text says that a simple rule tuned on 600 flights decides equally well.
- **PARAGRAPH** (F1, F2, S1 met; S2 or S2b not, or S3 WORSE). **DROPPED** (F1, F2 or S1 not met): one honest sentence; the paper stands on S8.
- No constant, place, width or rule changes after stage A. A failed rule gets hypotheses only.

Printed without a rule: missions of 50-150 m (+-10) and 50-300 m (+-25): accepted, completed, lost for every flyer; every place; the class make-up. The mean over all mission lengths is the safe distance of S2, so this table is a readable form of S2, not further evidence.

## 6. Stops (nothing is printed)
T0: exactly seeds 97001-97360, 120 per place, all ten flyers flown on all, frozen files of the registered versions. T1: E2's wind law in stage B equals the locked one (1e-6). T2: the locked table follows from the locked law and constants.

## 7. Size, cost, tickets
- Precision expected from S7: gauge / PX4 `_cm` lower end 1.08, gauge / best constant law 1.06, gauge - one number -0.08 +- 0.013. S3 can only separate differences above about 4 %.
- Flights: stage A 360 short ones, stage B 3600. S8 flew 6000 in about 6 h, so about 4 h in all (estimate).
- **T-0 prior art first:** a real literature search (Crossref, OpenAlex, reading the closest papers) on predicting the reachable distance or error growth after GNSS loss from wind identified in flight. If a paper already does and verifies it, HEADLINE is void and the user decides before any flight.
- T-1 converters for the three places, dev days only. T-2 day plan and blind build, sealed branch `data-pf` (a new branch: needs the user's word). T-3 run option "stop at the final entry" and the export of the law; old runs bit-identical. T-4 workflow tags `pfa`, `pfb`, export of the 60 s wind std.

## Debate: PREDICT, hypothesis, 2026-12-24
- Innovator: published filters report an error after the fact. A number of metres given beforehand, locked and then checked in a forest, an olive grove and at sea, is a claim nobody can call tuned.
- Pragmatist: T-0 costs no flight and can end it. After that the converters are the main work, the flights half a day.
- Contrarian: (1) a covariance forecast is textbook; only the identified wind law and the locked test are new. (2) The simple rule already ties. (3) The simulator's sensors and the formula share constants (QA was fitted on dev flights), so a hit shows consistency in measured wind, not on a real airframe. (4) A single flight stays uncertain by about +-25 %.
- Main risk: selling a second contribution as the breakthrough. Decision input: Proceed with T-0, then T-1 to T-4; the user names the run.
Hypotheses: H1 the formula transfers to new places (F1, F2). H2 a rule fitted on S7 wind transfers worse (S3). Data: 360 new test segments.
