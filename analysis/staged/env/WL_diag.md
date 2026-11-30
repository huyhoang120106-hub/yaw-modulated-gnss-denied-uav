# WL diagnosis: is E2 v2's learned wind law right? (2026-11-30; no flight)

**Method.**
- The same law fit as E2 (`e2_wind_law`, E1G_PARAMS settings) is applied to the **true** wind of each of S3's 150 segments (`data/s3_wind.mat`, 1 Hz, window 200–1100 s; `experiments/p2/wl_truth_law.m`).
- It is compared, segment by segment, with the law E2 v2 had at the final entry (`lh_features.csv`, from the user's MATLAB).

## Verified

**1. E2 v2's law has the wrong shape.** Paired median ratio, E2 v2 / truth:

| class | σ | T | q |
|---|---|---|---|
| light | 1.45 | 0.55 | **3.44** |
| moderate | 1.00 | 0.76 | **2.38** |
| strong | **0.83** | 0.69 | **2.31** |

- The q of E2 v2 is 2.3–3.4× too large, and uncorrelated with the true q (Spearman −0.06 to 0.28).
- The gust intensity is too low in strong wind, and T is too short everywhere.

**2. Consequence for the predicted wind-drift variance** (truth / E2 v2, median):

| τ | light | moderate | strong |
|---|---|---|---|
| 10 s | 0.54 | 1.08 | **1.46** (E2 under-predicts in 74 % of flights) |
| 30 s | 0.39 | 0.85 | 0.92 |
| 60 s | 0.22 | 0.53 | 0.52 |
| 120 s | 0.12 | 0.30 | 0.31 |

- In strong wind E2 v2 under-predicts the early drift, where the W 20–50 decisions are made.
- At long horizons it over-predicts.

**3. The true law changes after the loss in 26–30 % of segments** (q after > 1.5 × q before, per class).

## Hypotheses (not tested)

- **H-obs:** the observed wind (GNSS velocity minus the drag-model air velocity) carries the drag-model error. It changes with the airspeed over the mission's legs (return, figure-eight, run-up), which inflates the long-lag structure function (q) and scales the gust part.
  - Check: fit the law only on the run-up leg (constant airspeed), or with the drag scale fitted jointly.
- **H-tail:** E2 v2's long-horizon danger (16–56 % at W 100, `LH.md`) comes from early crossings in strong wind (under-predicted gust drift) and from the state at the loss (TD), not from the long-horizon wind prediction, which is conservative.

## Observed-wind diagnosis (8 Octave E2 v2 flights with the samples logged, 2026-11-30; `wl_obs_diag`, `wl_window_diag`)

Seeds 92796, 92781, 92793, 92769, 92707, 92660, 92701, 92751. Octave does not reproduce MATLAB's flights, so this is mechanism, not a number for a claim.

**1. The observation error alone carries the inflated q.**
- The law fitted to (observed − true) has q = 0.04–0.16, the size of E2's learned q.
- Observed / true over the 900 s window (median): σ 0.86, T 0.66, **q 4.30**.

**2. Restricting to one airspeed does not fix it:** q is still 3.81× the truth's. The correlation of |error| with the airspeed is mixed (−0.33 to 0.82).

**3. Restricting to the last 150 s (the run-up after the drag calibration) does** (observed / true, median):

| window | σ | T | q |
|---|---|---|---|
| last 150 s | 0.88 | 0.69 | **1.07** |
| last 250 s | 1.08 | 1.37 | 1.80 |
| 900 s | 0.86 | 0.66 | **4.09** |

Individual q ratios are noisy where the true q is near 0.

## Reading (hypotheses)

- **H-cal (supported):** the 900 s window mixes samples taken before the drag calibration (nominal drag, off by up to 15 %; back leg flown backwards) with samples after it. The error steps between the two, which looks like a slow wind drift and inflates q.
  - Fix: E2 v4 recomputes the stored samples with the current drag model whenever the calibration changes it ("re-observation").
- **H-gust (open):** the gust part stays under-estimated (σ 0.7–0.9×, T 0.5–0.7×) in every window. The cause is not found; the 1 s block mean explains only a few percent.
