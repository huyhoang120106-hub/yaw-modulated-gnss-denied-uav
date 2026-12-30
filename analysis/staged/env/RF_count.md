# RF stage 0, larger pool: GO ON (2026-12-26)
**130 test vehicles (30 needed), 122 dev vehicles (20 needed).** The first pool alone had ended with STOP (below); the user then approved a larger pool ("Mở rộng kho log"), whose rules were pushed before any of its logs was opened (`RF_criteria.md` Section 9, commit 4a9c124).

| half | vehicles (needed) | flights | outages |
|---|---|---|---|
| test | **130 (30)** | 149 | 363 |
| dev | 122 (20) | 141 | 336 |

- 9800 logs of 7349 vehicles opened, none unreadable, 38 skipped above 300 MB. Table `RF_count.csv` (all logs of both pools; the first pool's own table is in commit 04870ce). Recounted with separate code: same numbers, no cut breaks R7, no vehicle in both halves, none with more than two flights.
- 33 board types in the test half; the largest has 16 of 130 vehicles (Pixhawk 4), so no single maker carries the result.
- Why logs fail (several rules possible): too little flight above 3 m/s 3335; inertial sensor too slow or with gaps 2837; no usable GNSS window 2555; accelerometer clipping 1764; GNSS too slow 1684; a topic missing 1543; R7 294; GNSS jumps 107; simulated sensor (U7) 46, none of
  them otherwise usable.
- 3.0 % of the opened logs (292, double uploads included) carry a valid outage. Public logs are mostly hover and tuning flights.

# First pool: STOP (2026-12-26)

**Verdict by the rule of `RF_criteria.md` Section 5: STOP. The test half has 20 vehicles, 30 are needed. No filter is compared.** The threshold stays.

| half | vehicles (needed) | flights | outages |
|---|---|---|---|
| test | **20 (30)** | 24 | 56 |
| dev | 33 (20) | 41 | 100 |

- Opened: 1866 public PX4 logs of 1288 vehicles (Pixhawk 4, 6C, 6X), all there are under the rules. None unreadable, 5 skipped above 300 MB. Tool `experiments/rp/rf_count.py` (committed before the first log), table `RF_count.csv`; recounted from the per-log
  files with separate code: same numbers, no cut breaks R7, no vehicle in both halves.
- Why logs fail (a log can fail several rules): too little flight above 3 m/s 604; no usable GNSS window of 240 s in the air 430; inertial sensor below 190 Hz or with gaps 391; accelerometer clipping 364; a topic missing 361; GNSS below 4 Hz 348;
  too short or too one-sided before the cut (R7) 86; GNSS jumps 21.
- With 20 vehicles and half the S8 effect the test would see E2 ahead of IAE / VB / PX4 with probability 0.82 / 0.80 / 0.48 (scaled with the root of the number of vehicles from the committed values, 15 vehicles 0.72 / 0.69 / 0.40, 30 vehicles 0.93 / 0.91 / 0.62).

## Done ahead of the verdict, said openly
While the logs were still being opened, the tools of stage A were written and tried on five DEV logs. **No test log was read by anything but the counter.** Stopped when the verdict was out.
- Converter, replay, vehicle layer, GitHub workflow, unit tests: `experiments/rp/rf_*`, `config/rf_params.m`, `.github/workflows/rf.yml`, `tests/test_p3n_rf.m`. V1: a recorded simulated flight through the whole chain equals the simulator within 2e-9 m. V2: changing GNSS after the cut
  changes no filter by one bit.
- Seen on those dev logs: the logged GNSS velocity is 0.16-0.28 s late (PX4 assumes 0.11 s); the compass heading is 1-2 deg off the vehicle's own yaw on four of them, one compass is unusable; the vehicle's own filter sees accelerometer biases of about 0.03 m/s^2, far below the
  simulated ones (up to 0.785).
- Two first outages, settings still raw, one cut each: error at 40 s E2 32.8 and 35.3 m, PX4 (as shipped) 41.5 and 20.9 m. **Two debugging runs, not a result.** They show that the start settings (compass trust, accelerometer bias prior) must be settled on dev first.
- The sensor noise table of `rf_params.m`, first written from memory, was read again in the seven datasheets on the same day: one value was wrong (ICM-45686 accelerometer, 110 instead of 70 ug/sqrt(Hz) at the range PX4 sets), corrected; the rest agrees.

## Why so few (HYPOTHESIS), and what is possible
Most public uploads are hover tests, tuning flights and flights with vibration. The split by vehicle fell 33 to 20 by chance.
The pool can be made larger without touching a threshold: the index holds 5118 more vehicles with a log of at least 360 s on OTHER boards (Pixhawk 2 / 5X, Cube, CUAV ...), and 937 on the same boards with one log only. At the yield seen here (53 of 1288 = 4 %) that is about 200 vehicles
(HYPOTHESIS). It changes the data plan after the count, though before any filter has seen a test log, so it needs an amendment and the user's word.
