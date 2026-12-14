# CE3 criteria: is E1hd's moderate-wind gap the gust model?

Written before any CE3 flight beyond the pilot. It follows CE2 (`CE2.md`). The user, 2026-11-19: split the remaining moderate-wind gap ("oke làm đi"). This stage is a **diagnosis, not a gate**.

## The question

CE2 found that the remaining gap is the state at the loss, in moderate wind: ×1.13–1.36. It may be:
- **(a) the gust model**, which a better identification could fix; or
- **(b) the information at the loss**, which no estimator has: the size of the current gust, separated from the mean wind and from the bias that compensates it on a straight leg.

## Why one oracle, not three (disclosed change from the proposal)

The proposal also listed a wind-only and a bias/tilt-only oracle. They are **not flown**.
- OHR showed that on a straight leg the wind error and the bias error compensate each other. Setting one of them alone breaks that balance and makes the flight worse (OHR pilot: 308 → 21 m).
- Such an oracle would show the harm of the broken balance, not each part's share.

## The oracle (`e1hdo_dg`; truth for the measurement only, never an estimator)

E1hd with:
- **the truth drag law** at the calibration time, as `e1hdo_d`;
- **the gust model (σ, τ) fitted to the truth wind series.** It uses the same structure-function fit, the same window and the same update times as E1h's own measurement (`oracle_gust_fit`), and replaces E1h's model at each update;
- the rehearsal choice **fixed** to that model (candidate 1);
- the learned drift correction **on**, as E1hd.

## Flights (`ce3_cells`, `ce3_jobs`; set `ce3`)

- G3f's three **moderate-wind** cells × seeds 92401–92450 = **150 flights**.
- They are paired with E1hd (set `rd`), CE2's oracles `e1hdo_d` and `e1hdo_dwb` (set `ce2`), and the four strongest competitors (G3f).

## Reading (`ce3_summary`; fixed now)

Per cell and W, paired HL ratios with 95 % CIs:

| ratio | what it measures |
|---|---|
| true gust model / drag oracle (dg / d) | the gust model's share, the drag being right |
| ceiling / true gust model (dwb / dg) | what remains: the information at the loss, and anything else |
| dg / E1hd | |
| dwb / E1hd | |
| E1hd / best | |

**Labels** (the 1.15 threshold of OHR / CE / CE2):
- **GUST MODEL** if dg / d has its CI lower bound above 1.15 at either W;
- **REST** if dwb / dg has its CI lower bound above 1.15 at either W.

**What follows.**
- **GUST MODEL:** E1hd's gust identification in moderate wind is the next target. The design is fixed in its own criteria.
- **REST only:**
  - The remaining gap is mostly the information at the loss, which no estimator can reach.
  - E1hd is then at its practical ceiling in moderate wind.
  - The decision run follows, and the paper states the limit as physical.

## Pilot (seeds 92401–92402, moderate wind, low vibration; `CE3_pilot.txt`)

Purpose:
- the oracle flies;
- its gust model differs from E1h's and is applied;
- `ce3_summary` runs.
