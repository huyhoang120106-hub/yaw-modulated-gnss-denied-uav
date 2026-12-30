# Stage ENV-F diagnosis result: what kdall's drag scale absorbs (Octave, dev seeds 92101–92108, replay) — **no rule holds; not explained by H1–H4 as pre-registered**

Criteria: `ENVF_criteria.md` (83f0dbf). Summary `envf_summary.m` (same commit).
- 64 flights, all flown. The waiting command hit the background time limit; the workers were not stopped and finished the last flights (no rerun).
- The smoke flight (dry10, seed 92101, 5 s branch) was written as `envfsmoke_*` and is not part of the readings.
- Diagnosis only: dev seeds, Octave, no gate.

## Readings

Inflation I = median over seeds of (scale at the loss / true scale) − 1:

| cell (truth) | kdall | kdtau (oracle τ) | kdng (no gust state) | kdg4 (gust ×4) | rectification, predicted |
|---|---|---|---|---|---|
| calm | 0.18 | 0.16 | 0.18 | 0.11 | 0 |
| steady 2 m/s | 0.25 | 0.24 | 0.24 | 0.21 | 0 |
| steady 5 m/s | −0.01 | −0.01 | 0.00 | −0.14 | 0 |
| Dryden σ 0.2 | 0.54 | 0.49 | 0.57 | 0.21 | 0.002 |
| Dryden σ 0.5 | 1.08 | 0.90 | 1.23 | **0.07** | 0.010 |
| Dryden σ 1.0 | 1.79 | 1.18 | 1.74 | **−0.10** | 0.039 |
| von Kármán σ 0.5 | 1.79 | 1.60 | 1.32 | 0.70 | 0.010 |
| light (measured) | 0.71 | — | 1.05 | **−0.74** | — |

Paired HL ratio, member / kdall:

| cell | kdtau | kdng | kdg4 |
|---|---|---|---|
| Dryden σ 0.2 | 0.97 [0.96, 0.98] | 1.01 [1.00, 1.03] | 0.84 [0.79, 0.91] |
| Dryden σ 0.5 | 0.90 [0.86, 0.93] | 0.98 [0.90, 1.09] | 0.50 [0.41, 0.59] |
| Dryden σ 1.0 | 0.77 [0.70, 0.84] | 0.92 [0.66, 1.31] | 0.32 [0.27, 0.39] |
| von Kármán σ 0.5 | 0.93 [0.90, 0.96] | 0.83 [0.71, 1.00] | 0.64 [0.59, 0.67] |
| light | — | 1.42 [0.78, 2.38] | 0.17 [0.08, 0.40] |

Per-seed range of scale / true scale: kdall 2.29–3.38 in Dryden σ 1.0 and 0.46–4.66 in light wind; kdg4 0.71–1.19 and 0.03–2.02.

## Rules (as committed)

| rule | result | why |
|---|---|---|
| R1 turbulence is the trigger | **no** | calm 0.18 and steady 2 m/s 0.25 exceed 0.15 (turbulent cells all ≥ 0.30). Steady 2 m/s is not ≥ 0.30. |
| R2 rectification | **no** | predicted 0.01–0.04 against 1.1–1.8 |
| R3 gust time scale | **no** | kdtau lowers the inflation by 3–35 %, not to ≤ 0.15 or ≤ 1/3 |
| R4 gust state | **no** | removing the gust state changes little (HL 0.92–1.01 in Dryden); it does not make it larger either |
| R5 gust model too narrow | **no** | holds in Dryden σ 0.5 and σ 1.0; fails in σ 0.2 (0.21 against the limits 0.15 and 0.18) |

By the pre-registered rules, **none of H1–H4 explains the inflation.**

## What the readings show (descriptive; no rule changed)

1. **Rectification (H1) is ruled out by a factor of 30–100.** The quadratic-drag mean effect is 0.2–4 %; the inflation is 54–179 %.
2. **The learnt scale follows the gust-model intensity, monotonically and strongly.**
   - With the gust intensity ×4, the Dryden σ 0.5 and σ 1.0 cells come back to the true scale (0.07, −0.10); σ 0.2 to 0.21; von Kármán to 0.70.
   - In measured light wind the same ×4 **overshoots**: the scale falls to 0.26 × the true one (one seed 0.03).
   - ENV1c saw the same trade from the other side: the smaller gust models were selected by likelihood and came with larger scales.
3. **The gust state at the nominal intensity does almost nothing.** Removing it (kdng) leaves the scale where it was in the Dryden cells. At the nominal intensity, the turbulence-driven drag fluctuations go into the scale, not into the gust state.
4. **The time scale helps a little** (up to −35 % at σ 1.0), not enough.
5. **A residual inflation of 0.18–0.25 exists with no turbulence** at low mean wind (calm, steady 2 m/s), not at steady 5 m/s.

## Cause hypotheses (not tested)

1. **The drag scale and the gust intensity are not separately identifiable from the GNSS-phase data of a slow multirotor.**
   - "Scale high, gusts small" and "scale right, gusts large" both explain the accelerometer and GNSS data.
   - Which one the filter lands on is then fixed by the gust-model tuning, not by the drag. kdall's learnt scale would be an **artefact of the gust model**, not a drag estimate.
   - This would also explain ENV1c (the likelihood picks small gust models with large scales) and why no fixed gust intensity works across winds (×4 right in Dryden, far too low in measured wind).
2. The residual inflation in calm and steady 2 m/s may come from the low air speed (little drag information) with the gust-model floor (σ 0.1 m/s, τ from the mean wind at V_min); not tested.

## What this means for the user's estimator (dev, to be designed with its own criteria)

- kdall's scale cannot be trusted as a physical quantity in turbulence. Its gains over E0 in turbulence may come from absorbing unmodelled gust effects, not from learning the drag.
- A design that **keeps the drag scale physical** (its prior from the airframe, ±15 %, not free) and lets the turbulence go into a gust model whose intensity fits the wind would remove the cause, *if* hypothesis 1 holds.
- But a fixed gust intensity fails in one wind class or another (finding 2), and the likelihood picks the wrong one (ENV1c). How the gust intensity is to be set is the open design question.

**Stop here.** The next stage is the user's decision.
