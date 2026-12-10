# ENV-G result (pilot, Octave, dev seeds 92101–92108): NEGATIVE

Criteria: `ENVG_criteria.md` (e582d53 + revision 1 in 097d8f3), committed before any ENV-G flight.

Run:
- 168 closed-loop flights: 7 winds × 8 seeds × 3 flying estimators (E0, kdall, khgm).
- 5 m/s, heading held, 300 s branch.
- Full output: `ENVG_summary_output.txt`, from `envg_summary`.

Divergences before the loss:
- one kdall flight (calm), left out of the decision as fixed in revision 1;
- none after the loss.

## Decision (pooled, pairs with no divergence before the loss)

| condition | required | khgm vs kdall [95 % CI] (pairs) | holds |
|---|---|---|---|
| T50 HL khgm / kdall | ≥ 1.00 | 0.72 [0.61, 0.84] (53) | no |
| deviation at 300 s HL khgm / kdall | ≤ 1.00 | 2.10 [1.54, 2.67] (55) | no |
| coverage khgm | ≥ 0.80 | 0.75 | no |

**NEGATIVE pilot.** None of the three conditions holds. Below are readings and cause hypotheses only; nothing is changed.

## Readings

Pooled ratios (HL [95 % CI], pairs):

| | T50 | deviation at 300 s |
|---|---|---|
| khgm / E0 | 1.14 [0.99, 1.29] (54) | 0.82 [0.63, 1.11] (55) |
| kdall / E0 | 1.52 [1.35, 1.86] (47) | — |

Other khgm / kdall times: T25 0.72 [0.61, 0.86] (55), T100 0.53 [0.44, 0.66] (41).

The only cell where khgm is not behind kdall on T50 is Dryden σ 1.0: 1.08 [0.80, 2.27].

Per cell, medians for E0 / kdall / khgm:

| cell | T50 [s] | e300 [m] | along-track error at 120 s [m] | speed / commanded | coverage | khgm gust factor chosen | kdall scale / true |
|---|---|---|---|---|---|---|---|
| calm | 300 / 300 / 265 | 29 / 20 / 61 | 23 / −4 / −10 | 0.99 / 1.01 / 1.02 | 0.88 / 1.00 / 1.00 | ×4 (88 %) | 1.05 |
| steady 5 | 208 / 300 / 201 | 77 / 21 / 73 | −2 / −4 / −6 | 1.02 / 1.01 / 1.01 | 0.75 / 1.00 / 1.00 | ×4 (100 %) | 1.00 |
| Dryden 0.5 | 61 / 127 / 76 | 368 / 140 / 216 | 111 / −2 / 71 | 0.86 / 0.99 / 0.90 | 0.00 / 0.25 / 0.88 | ×2 (88 %) | 1.79 |
| Dryden 1.0 | 46 / 49 / 62 | 790 / 126 / 317 | 214 / 4 / 94 | 0.81 / 1.05 / 0.89 | 0.00 / 0.00 / 0.75 | ×2 (88 %) | 2.63 |
| von Kármán 0.5 | 43 / 93 / 66 | 627 / 343 / 253 | 153 / 25 / 111 | 0.80 / 0.95 / 0.85 | 0.00 / 0.00 / 0.75 | ×2 / ×4 (50 / 50 %) | 2.40 |
| light (MoTUS) | 42 / 49 / 37 | 433 / 127 / 581 | 26 / −3 / 204 | 0.91 / 0.99 / 0.84 | 0.50 / 0.50 / 0.38 | spread ×0.25 … ×2 | 1.71 |
| moderate (WFIP2) | 37 / 52 / 38 | 471 / 173 / 454 | 108 / 6 / 66 | 0.93 / 0.99 / 0.88 | 0.38 / 0.50 / 0.50 | spread ×0.5 … ×2 | 1.61 |

Pooled coverage E0 / kdall / khgm: 0.36 / 0.45 / 0.75.

## What the readings say

1. **kdall's large drag scale does not hurt it when it flies on its own estimate.**
   - Its scale is 1.6–2.6 × the true value in turbulence.
   - Yet its along-track error at 120 s is near zero (−4 … 25 m), and its true speed matches the command (0.95–1.05).
   - E0 and khgm keep the scale near the true value. Both believe they fly faster than they do: along-track error 66–214 m, speed 0.80–0.90 of the command.
   - So in closed loop, the "inflation" seen in ENV-F works as a correction of the speed estimate, not as a defect. ENV-G's premise, that holding the scale at the airframe value would help, is contradicted on these seeds.

2. **khgm reports its uncertainty more honestly than kdall**: coverage 0.75 against 0.45 (E0 0.36).
   - This is below the 0.80 bar.
   - It comes with larger errors, so it does not count as a win.

3. **The gust-factor choice follows the wind type, but is not useful in calm and steady wind.**
   - In calm and steady wind, khgm picks ×4, the largest gust model, in 88–100 % of flights.
   - Its e300 there is 3× kdall's.
   - In Dryden it picks ×2. In measured wind the choice is spread across factors.

4. kdall's flaw shown here is its **coverage**:
   - it is 0.00–0.50 in every turbulent cell;
   - its σ does not cover its own error, so a safe-distance predictor built on it would be over-confident;
   - and one take-off divergence.

## Cause hypotheses (not tested, nothing changed)

- **H1.** With the scale near the true value, the drag the estimator predicts at its estimated airspeed is too small in turbulence. The tilt is then balanced at too high an airspeed: the speed bias. kdall's larger scale absorbs this. The source could be:
  - the mean-wind estimate at the loss;
  - or an effect of turbulence on the mean drag that is missing from the estimator's model. ENV-F's rectification estimate was made for replay and may not hold in closed loop.
- **H2.** The gust grid has no option below the intensity that fits calm air well enough. The likelihood then prefers the largest factor, and the extra gust noise lets the post-loss wind estimate wander (calm, steady 5).
- **H3.** Weights frozen at the loss mix components whose velocity estimates differ. The moment-matched mean then carries a bias, and the spread adds σ: higher coverage, larger error.
- **H4.** Measured wind is not stationary (light, moderate). The GNSS-phase likelihood does not identify a gust intensity that still holds after the loss: the choice is spread.

Pilot on 8 dev seeds, Octave. Not a gate, and not a result for the paper.
