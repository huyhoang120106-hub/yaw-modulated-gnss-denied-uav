# G3d result: E1g against the competitors, each as its source defines it

- Criteria: `G3d_criteria.md`, final at 9d74645, before any G3d flight.
- Run on the user's machine: MATLAB R2022b, 1500 flights, dev seeds 92133–92182, 2026-11-14/15.
- Output: `G3d_summary_output.txt`.
- No file is missing. 60 flights were infeasible: moderate wind, airspeed > 14.7 m/s, so 46 pairs in those cells.

## Decision: **FAIL** (by the rule fixed before the run): 4 of 6 core cells pass, at both W

| cell | W | median L* [m]: E0 / A2 / kdall / **E1g** / E0+noise | best competitor | E1g / best, HL [95 % CI] | verdict |
|---|---|---|---|---|---|
| light, 0.15 | 20 | 69 / 15 / 75 / **59** / 109 | kdall | 0.92 [0.77, 1.08] | FAIL |
| light, 0.15 | 50 | 141 / 63 / 126 / **109** / 228 | E0 | 0.94 [0.76, 1.15] | FAIL |
| moderate, 0.15 | 20 | 66 / 4 / 72 / **62** / 82 | kdall | 0.89 [0.79, 1.04] | FAIL |
| moderate, 0.15 | 50 | 129 / 45 / 121 / **117** / 144 | E0 | 0.93 [0.74, 1.17] | FAIL |
| light, 0.85 | 20 | 30 / 3 / 26 / **114** / 89 | E0 | **3.92 [3.05, 5.02]** | PASS |
| light, 0.85 | 50 | 70 / 32 / 44 / **278** / 222 | E0 | **3.83 [3.20, 4.59]** | PASS |
| moderate, 0.85 | 20 | 31 / 3 / 33 / **78** / 83 | kdall | **3.08 [2.39, 4.06]** | PASS |
| moderate, 0.85 | 50 | 72 / 35 / 48 / **172** / 175 | E0 | **2.48 [2.02, 3.04]** | PASS |
| light, 2.2 | 20 | 15 / 0 / 10 / **97** / 77 | E0 | **7.34 [5.76, 9.54]** | PASS |
| light, 2.2 | 50 | 35 / 0 / 37 / **261** / 177 | kdall | **18.06 [8.83, 34.84]** | PASS |
| moderate, 2.2 | 20 | 13 / 0 / 9 / **78** / 78 | E0 | **6.36 [5.14, 8.05]** | PASS |
| moderate, 2.2 | 50 | 28 / 0 / 16 / **167** / 175 | E0 | **6.68 [5.21, 8.92]** | PASS |

**Losses of control:**
- E0 0;
- E1g 0;
- E0+noise 0;
- **A2 71 before / 7 after the loss** (no wind model: it cannot hold the vehicle in wind);
- **kdall 37 before / 89 after** (its free drag scale collapses, as the pilot showed).

## Ablation (reported only): where the gain comes from

| cell | E0+noise / E0 (noise awareness) | E1g / E0+noise (measured gust model) |
|---|---|---|
| light, 0.15 | 1.40 [1.24, 1.58]; 1.49 [1.31, 1.70] | **0.67 [0.56, 0.82]; 0.68 [0.53, 0.85]** |
| moderate, 0.15 | 1.26 [1.09, 1.45]; 1.14 [0.98, 1.32] | **0.78 [0.68, 0.89]; 0.83 [0.71, 0.95]** |
| light, 0.85 | 3.20; 3.09 | 1.16 [0.99, 1.43]; **1.21 [1.07, 1.41]** |
| moderate, 0.85 | 2.79; 2.58 | 0.98; 0.94 |
| light, 2.2 | 5.34; 5.41 | **1.23 [1.06, 1.56]; 1.45 [1.23, 1.70]** |
| moderate, 2.2 | 6.22; 6.91 | 1.01; 1.02 |

(W = 20; W = 50.)

**Reading:**
- **Noise awareness is the main gain:** ×1.1–1.5 at 0.15 m/s², ×2.6–3.2 at 0.85 and ×5.3–6.9 at 2.2.
- **The measured gust model:**
  - helps in light wind at higher vibration (+16–45 %);
  - is neutral in moderate wind;
  - **hurts at the lowest vibration** (−17 to −33 %, the CI excludes 1).
- **At the real vibration levels of normal vehicles (0.85, 2.2), E1g flies 2.5–18× farther** than the best of PX4-style E0, A2 and kdall. At the lowest level (0.15) it is not better than E0 or kdall.

## Cause hypotheses (not tested; nothing fixed)

**H1. The measured gust model makes the wind state too stiff.**
- E1g's statistic measures the fast turbulence (lag 0.2 s). It sets the gust-state process noise to that intensity, about 0.3–0.6 m/s here, against E0's default 1.5 m/s.
- The measured winds also drift slowly over minutes. A stiffer wind state follows that drift less, so the wind estimate at the loss lags.
- At low vibration this costs E1g against E0 and E0+noise (ablation 0.67–0.83). At high vibration the noise-awareness gain dominates.

**H2. The gust model's time constant stays nominal** (16.6 s). With the measured intensity but the nominal time scale, the wind model's low-frequency power is too small.

**H3.** At 0.15 m/s², E1g's online noise estimate adds almost nothing over the datasheet value, so only the gust part differs from E0. That is consistent with H1.

## What it means

- The user's estimator gives a **large, significant gain at the vibration levels of real healthy vehicles** (0.85–2.2 m/s², RV1–RV1c). Most of it comes from the **noise awareness**.
- The **gust-measurement part, as used inside the filter, is not yet a net gain**: it helps in light wind at high vibration and hurts at low vibration.
- **kdall as published and A2 fail in practice** on a multirotor with real vibration (126 and 78 losses of control in 300 flights each).
- How to proceed goes to the user. A change to E1g is a new design and needs new criteria. Note that the dev seed range 92101–92200 is now used up.

## Limits

- 2D, dev seeds.
- kdall is VDM-style, not the full VDM (3D).
- Heading held.
- The "0.15 m/s²" cell is the quietest vehicles (RV1b: only about 3 of 14 healthy vehicles are near it).
