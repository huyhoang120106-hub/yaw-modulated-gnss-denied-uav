# Stage ENV1b result: VDM-style baseline and drag-release variants (MATLAB R2022b, dev N = 50) — gate **PASS**

Criteria: `ENV1b_criteria.md` (5c28dfe, revision 1 in 400203a), committed before any ENV1b flight.
- Run on the user's machine with MATLAB R2022b, code 400203a.
- 1050 (cell, seed) flights: 883 flown, 167 infeasible (airspeed > 14.7 m/s, the same as in ENV1), none missing.
- Summary: `env1b_summary` → `results/env_matlab/env1b_summary.mat` and `env1b_tables.md` (copied from the user, not in git). The extra medians below come from the same `S`.

**Gate: PASS.** The pipeline is complete and `env1b_summary` applied the rule and printed `SELECTED: kd`. Everything below is **dev only** (seeds 92101–92150, seen before).

## 1. Pre-registered selection

| candidate | harmful cells | primary: median HL D50 / E0 | long range: median HL e_end / E0 |
|---|---|---|---|
| **kd** | 0 | 1.348 | **1.391** |
| kdwin | 0 | **1.352** | 1.610 |
| kdbnd | 0 | 1.188 | 1.882 |
| kdnis | 4 | 1.000 | 1.229 |

- Admissible: kd, kdwin, kdbnd.
- Within 5 % of the best primary score (1.352): kd and kdwin.
- Lowest long-range score: kd.
- **Selected: kd** (unchanged from ENV1). None of the three variants improves on it.

**kdnis did not work as designed.**
- The drag scale was released in 0–17 of 50 seeds per cell. The median release share was 0 % in every cell. There were no releases at all in moderate, strong, calm or steady wind.
- So kdnis is E0 in almost every flight.
- Its 4 "harmful" cells (for example sh08 D25 0.97 [0.97, 0.97] and calm 0.51 [0.51, 0.51]) rest on the 1–6 seeds whose D_ε differs from E0. The Wilcoxon test drops zero differences, so these CIs are degenerate. This does not change the choice: kdnis's primary score of 1.000 is far outside 5 % of the best.
- Reading: in this simulation the accelerometer NIS does not rise when the drag scale is wrong. It is not a usable trigger.

## 2. Timing: ours (kd, released at the loss) against A4 (kdall, VDM-style, estimated over the whole flight)

Reported, not used for the choice. HL kd / kdall [95 % CI]:

| | D25 | D50 | D100 | e_end |
|---|---|---|---|---|
| measured wind, 12 cells | 0.49–0.80 | 0.38–0.66 | 0.32–0.56 | 1.10–2.12 |
| model error, 7 cells | 0.62–0.78 | 0.43–0.69 | 0.41–0.69 | 1.19–2.13 |
| calm / steady at 10 m/s | 0.53 / 0.25 | 0.61 / 0.34 | 0.76 / 0.53 | 3.91 / 8.08 |

- **kdall beats kd in every metric.**
  - D25 and D50: CI upper bound < 1 in 20 of 21 cells. The exception is strong wind at 10 m/s, with 5 flights.
  - D100: CI upper bound < 1 in 21 of 21 cells.
  - e_end: kd is significantly worse in 16 of 21 cells and better in none.
- Median D50 [m], E0 / kd / kdall:
  - light 5 m/s: 252 / 292 / **528**;
  - light 10 m/s: 356 / 479 / **945**;
  - moderate 10 m/s: 322 / 507 / **847**;
  - strong 5 m/s: 113 / 155 / **319**.
- **kdall against E0:**
  - D50 HL 1.88–3.68 in measured wind and the model-error cells, 2.79 in calm and 6.17 in steady wind. The lower bound is > 1 in all 21 cells.
  - Long range (e_end) 0.70–1.15. It is significantly better in 6 cells (incl. calm 0.15 and steady 0.07) and significantly worse in none.
  - kdall therefore does not have kd's long-range weakness.
- **Answer to the timing question (dev):** holding the drag scale while GNSS is available and releasing it at the loss is **worse** than estimating it throughout, as the VDM literature does. The reason for holding was to stop the scale from absorbing wind error while GNSS is available. That reason is not supported: absorbing it helps. Per the criteria, **the timing is not a contribution**. The claim reduces to the envelope and the mechanism (`ENV1b_criteria.md`, "Why"; `LIT_competitors.md`).

## 3. The drift hypothesis

Drag scale (mean of x and y), median over seeds at 60 / 300 / 600 s after the loss:

| wind | kd | kdall |
|---|---|---|
| light 5 m/s | 1.52 / 2.13 / 2.46 | 2.16 / 2.39 / 2.47 |
| moderate 5 m/s | 1.48 / 1.91 / 2.10 | 2.00 / 2.15 / 2.24 |
| strong 5 m/s | 2.04 / 2.75 / 2.97 | 2.90 / 3.03 / 3.15 |
| calm 10 m/s | 0.98 / 0.89 / 0.78 | 1.12 / 1.11 / 1.10 |

- **Confirmed: kd's scale keeps drifting after the loss**, by +0.6 to +1.1 from 60 s to 600 s in measured wind. kdall arrives at the loss already near its final value and changes much less.
- **Refuted: that the continued drift causes kd's long-range loss.**
  - kdwin freezes the scale at 60 s, yet its long-range score is worse than kd's (1.61 against 1.39).
  - kdbnd caps the scale at 1.5 and is worse still (1.88).
  - kdall ends at the same or a higher scale than kd, yet it matches E0 at long range.
- **The scale is not a physical drag.** In wind it settles at 2–3.4 × nominal; in calm air it settles near 1.1. It is an effective gain that also absorbs unmodelled turbulence effects.
- **New hypothesis (not tested here):** the long-range harm comes from releasing the scale without GNSS. kdall's scale is learnt jointly with the wind while position is observed, so the scale, the wind and their cross-covariance stay consistent. kd's scale starts adapting only once nothing observes the wind, so the scale and the wind trade against each other.

## 4. Other members

- **cons15 (fixed drag × 1.5):** reproduces ENV1. In measured wind it helps (D50 1.15–1.72). In calm and steady wind at 10 m/s it is harmful (0.26 and 0.57).
- **kdbnd** loses some short-range gain (D50 1.13–1.40) and has the worst long range. In steady wind it is neutral (1.01).

## 5. What this means (dev; to be decided before ENV2)

1. **Our timing variant (kd) is not the best estimator.** The published family (A4, kdall), with the drag scale estimated online with GNSS and kept after the loss, extends D50 by about 2–3.7× over the PX4-style fixed coefficients. It does so without any long-range penalty. kd extends D50 by only 1.2–1.6× and does carry that penalty.
2. The paper's contribution can no longer be "ours beats the published algorithms". What remains, if ENV2 confirms it:
   - **the statistical safe-distance envelope** in measured wind (MoTUS, WFIP2) with model error;
   - **a fair shared-data benchmark** showing that a fixed-coefficient drag EKF (PX4 EKF2 structure) leaves a factor of about 2–3 in safe distance unused. Estimating one drag scale online recovers it, and this needs no rotor speeds;
   - **mechanisms and negative results:**
     - the scale is an effective gain, not the drag;
     - releasing it only at the loss hurts at long range;
     - a fixed conservative bias fails in calm air;
     - NIS-triggered adaptation does not fire;
     - finite yaw manoeuvres do not help;
     - a learned drag residual does not help.
3. The selection rule froze **kd** for ENV2, as pre-registered. Before ENV2 criteria are written, the user and advisor should choose the role of kdall. Recommendation: **ENV2 compares E0, kd and kdall as pre-registered comparisons**, and the envelope is reported for kdall as the recommended estimator.

**Stop here** until that decision.
