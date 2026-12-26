# LEARN: how long must E2 observe the wind before the GNSS loss? (criteria; written before any flight)
User 2026-12-26: "Viết luật học gió", after asking what can be added "mà vẫn ko ảnh hưởng đến ndung bài hay chuyển hướng bài". This commit holds rules, three flyer names, an evaluator and tests. **It flies only when the user names the run.**

## 1. Question
E2 learns its wind law from the last 900 s of its own observed wind. On S7 and S8 the loss came after about 15 minutes of GNSS (S7: median 892 s, 634-1136 s). A reader will ask what happens when there was less time.
Which is the shortest observation time after which E2, **with nothing else changed**, is still safe and still flies farther than without learning?
This is a sensitivity table for the paper. It is not a new version of E2 and not a new claim of superiority.

## 2. Flyers

| flyer | wind law learned from | flown |
|---|---|---|
| `e2cm5_l060` | the last 60 s | new |
| `e2cm5_l120` | the last 120 s | new |
| `e2cm5_l300` | the last 300 s | new |
| `e2cm5` | the last 900 s (all there is, on most flights) | S7 flights behind `S7_calib_v5d.json`, reused |
| `e0cm5_pool` | nothing: the best constant law, fitted on these S7 segments (in its favour) | the same, reused |

- One setting differs, `fc.post.e2_win` (`config/p3n_flyers.m`); no estimator, mission or simulator file is touched. `tests/test_p3n_learn.m`: the built flyers are equal in everything else; the state is bit for bit that of `e2cm5` until
  the window is full; the law then uses no older sample; it is frozen in the outage.
- Below about 33 s no law can be fitted (3 lags with 30 pairs), so 30 s is not flown. A 60 s window sees lags up to 30 s only, 120 s up to 90 s, 300 s up to 240 s.
- **What is NOT shortened:** take-off, the four figure-eight loops that calibrate the drag (180 s), the noise and bias estimates. From the start of the loops to the loss there are 340 s on every flight. The answer is the time to learn the
  **wind**, not the time to prepare the whole filter. The paper must say so.

## 3. Run and evaluation
- The 600 S7 calibration segments 94001-94600 x 3 flyers = **1800 flights**; tag `s7`, set `s7`, split `pair`, nparts 119 (coprime with 3), post `s5_check('s7', fullfile('results','env'), '', '', struct('flyers', {{'e2cm5_l060','e2cm5_l120','e2cm5_l300'}}))`.
  About 2 h 50 min on 40 machines (1200 flights took 1 h 54). No S8 segment and no unopened wind.
- Why S7 and not the 139 dev segments: the expected differences are 1-3 points of lost flights and a few percent of distance; 139 segments cannot show them.
- Evaluator `experiments/ml/learn_eval.py`, tests `test_learn_eval.py`. Checked on the real S7 tables: fed with `e2cm5` under the new names it returns the known 14 lost, 86.1 m, 1.088 [1.069, 1.106], and check W refuses the run.
- **Mechanics, all must pass, else no number is printed:** C0-C2 complete tables; **L** a law was learned, applied and held at the entry, the drag calibrated; **W** the same missions as the reference and another law on at least 90 % of the flights
  (the window really acted); **R** the frozen file and the two S7 tables behind it, by sha256, give back their entries.
- **Every window is judged at E2's frozen scale (1.2 at +-10 m):** a drone that had little time does not know that it needs a larger one. `e0cm5_pool` at its own frozen scale (1.2). Lost flights count 0 m. 90 % day-cluster bootstrap, as everywhere.

## 4. Reading, fixed now (W 20, +-10 m)

| verdict of a window | condition |
|---|---|
| ENOUGH | at most 30 of 600 lost (5 %) **and** distance / `e0cm5_pool` with the lower end > 1 |
| NOT ENOUGH | lost share with the lower end > 5 %, **or** that ratio with the upper end < 1 |
| UNDECIDED | anything else |

- Read from 300 s down to 60 s and stop at the first window that is not ENOUGH (fixed order, so no correction for three tests). The answer is the shortest window reached: "observing the wind for X s is enough".
- 300 s not ENOUGH: the paper says that E2 was shown to work only with its full window, as a limitation.
- More than 30 of 600 flights of a window not in the final pass or flipped: VOID, the cause is looked for first.
- Beside it, no claim: W 50 with the same table; each window at its own calibrated scale (how much distance a careful user loses); against the full window; wind classes; the learned sigma, T, q.
- **Whatever comes out is reported, and E2 keeps its 900 s window.** A shorter window that happens to fly farther is not adopted. S7 numbers are calibration-set numbers: the scale 1.2 was fixed on these segments with the full window, which the paper states.

## 5. Expected (HYPOTHESIS, written before the flights)
One-axis error model on the 139 dev segments (`analysis/diag_next/learn_time_model.py`, output beside it; its laws agree with the laws of the flights, rank correlation 0.98), frozen scale 1.2, +-10 m:

| window | 60 s | 120 s | 300 s | 600 s | 900 s |
|---|---|---|---|---|---|
| lost | 8.6 % | 5.0 % | 3.5 % | 2.9 % | 2.9 % |
| mean safe distance | 98 m | 100 m | 100 m | 98 m | 97 m |

So: **300 s enough, 60 s not, 120 s open** (chance to pass the 5 % line about 94 %, 0 % and 50 % if these rates were true, at the design effect 1.63 of S7). A short window fails by losing flights, not by flying less far: it misses the slow
wind changes and trusts itself too much. If 300 s is enough, learning the wind costs no flight time, because the calibration loops and the run-up already take 340 s.
What could make this wrong: in flight the observed wind also carries the heading changes of the loops and the vertical wind, which a short window averages less; and the law is also used by the drag calibration.
