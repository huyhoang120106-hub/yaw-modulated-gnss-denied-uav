# S3 criteria: E2 in the real estimator, 2D, on measured wind segments (PLAN_v5 stage S3; development gate)

Written before any S3 flight beyond the Octave pilot.

**The question.** WS showed, from the wind alone and conditionally on a stand-in estimate, that a wind law learned before the loss keeps the uncertainty honest where a single-scale law is not. S3 asks the same of **E2 inside the real filter**, where the estimate is the filter's own, on the advisor's mission (NM) and on measured wind segments. It also checks that E2 does not lose L\* against the competitors.

## E2 (as coded; `estimator/e2_wind_law.m`, E1G_POST's `e2` branch, bank member `e2`)

- **Base:** the E0-style EKF.
  - The shared post-return drag calibration (as every flyer in NM).
  - The accelerometer noise awareness, i.e. R from the accelerometer's own white noise (E1G_PRE): E2 identifies its noise model from its own data, R and the wind's Q alike.
- **One wind mechanism.**
  - Once a second at a GNSS fix it stores its own wind estimate (mean + gust state). Every 10 s it fits, on the last 900 s of those samples (lags 1–300 s),
    D(τ) = σ²(1 − e^(−τ/T)) + q²τ/2 + s_n².
  - σ and T set the gust state (Gauss-Markov); q sets the mean wind's random walk (both of the filter's wind slots).
  - Frozen from the loss on (no GNSS, no samples).
- **Not in E2:** E1h's gust fit, rehearsals, the gust-model choice, the drift correction.
- **WS's two-slot variant S2** (the same law in the wind-only check) is logged in `WS.md` when it finishes; S3 tests the law in the filter regardless.

## Flights (`s3_cells`, `s3_jobs`; set `s3`)

**Wind.** 150 measured dev segments, 50 per class (light / moderate / strong), drawn at random (seed 20261129) from the quality-passed segments of calibration/dev days of the new bank. They are spread over the sources as evenly as each class allows. The list is `data/s3_segments.csv`; the segments are exported to `data/s3_wind.mat` (int16 cm/s).

**Per segment:**
- one dev seed: **block J, 92651–92800**, new; purpose written here, never used for tuning;
- one vibration group (vrlo / vrmid / vrhi), rotated within each class.

**Mission and truth:**
- NM as in `nm_cells`: normal mission, fixed return, figure-eight calibration for every flyer, run-up (E1hd rehearses there), final pass;
- truth drag law per seed (tdb2a).

**Flyers:**
- E2;
- E1h and E1hd (ablations);
- E0 (PX4);
- IAE-R, IAE-R(s), VB, VB(s).

8 × 150 = **1200 flights** on the user's MATLAB.

## Reading (`s3_summary`)

Final pass only, per class.
- **L\*_W** (W = 20, 50 m), as NM.
- **ρ(τ)**: OC's consistency ratio, at τ = 30, 60, 120 s after the entry.

## Rules (fixed now; development gate, no claim)

- **G1, honesty (C2):** E2's ρ(60) lies in [0.67, 1.5] in at least 2 of the 3 classes.
- **G2, no loss in L\* (C3):** E2 / the best competitor (the competitor with the largest median L\* in that class and W; paired HL) ≥ 0.90 in at least 5 of the 6 (class, W) points.

**S3 PASS = G1 and G2** → S4, the maps in 2D.

**S3 FAIL** → STOP; hypotheses only; the written options of PLAN_v5 Section 8 go to the user.

## Logged, not judged

- ρ of every flyer at every τ;
- E2 / E1h and E2 / E1hd;
- the law E2 had at the entry (σ, T, q);
- the share that entered;
- run time.

## Pilot (Octave, before the run)

**One segment per class** (seeds of block J), E2 and IAE-R(s).

**Purpose:**
- the segment reaches the truth wind;
- E2's law is fitted and changes its Q;
- the mission runs;
- the run time.

## Revised after the pilot (before the run; disclosed)

**What the pilot showed** (Octave, a provisional draw from the partly rebuilt bank; seeds 92651 light, 92701 moderate, 92751 strong; E2 and IAE-R(s)):
- **Mechanics.** The segment reaches the truth wind (airspeed 3.6 / 7.4 m/s). E2's law is fitted (σ 0.8–1.05 m/s, T 9–19 s, q 0.10–0.12 m/s/√s, about 10× the nominal 0.01) and set in its Q. The mission runs. Run time 800–950 s per flight.
- **A fault in the draw.** The strong segment needed an airspeed of 18.7 m/s, above the mission's 14.7 m/s. The simulator marked it infeasible and no flyer flew it.

**Change.** The draw keeps only segments the vehicle can fly: |v_course − mean segment wind| ≤ 14.7 m/s. This is the simulator's own test, a property of the wind alone, the same for every flyer.
- In the dev bank it removes 3 % of the moderate segments and 57 % of the strong ones; the flyable strong ones are those without a strong headwind.
- The strong class is therefore biased toward tail- and crosswinds. This is reported.

Nothing else changes.

## Revised after RC, before any S3 flight (2026-11-29; disclosed)

- **RC (ROOM)** found that E1h with the mean-wind random walk ×10 (e1hqw10) beats the competitors in 8 of 12 NM points.
- **e1hqw10 is added to S3 as a reference flyer** (logged, not judged): the best fixed value from RC.
  - E2 / e1hqw10 is printed per class and W.
  - It answers whether learning q per flight beats the best constant.
- **Size:** 9 flyers, **1350 flights**, about **20–23 h** on the user's MATLAB (RC ran at about 66 flights per hour).
- The rules G1 and G2 are unchanged. The best competitor is still taken among E0 (PX4), IAE-R, IAE-R(s), VB and VB(s).

## Added after the S3 run had started (2026-11-29; logged only, disclosed)

- **The question (the user):** does E1hd's drift correction still add anything on top of E2?
- **The flyer e2d:**
  - E2 plus E1hd's rehearsals in the run-up and the drift learned in them removed after the loss;
  - the rehearsals keep E2's own gust law (no candidate choice), so the only addition is the drift correction.
- **How it is run:**
  - flown as a separate run (`s3d`, 150 flights) after S3;
  - printed by `s3_summary` as "(E2 + drift corr.) / E2" (paired HL);
  - **not judged:** G1 and G2 and the competitor set are unchanged.
- **The verdict it does not move.** It was added after S3 had started but before any S3 result was seen; whatever it shows, the S3 verdict stays as written.
- **Use.** It informs whether the one-mechanism design should take the correction back. That would need its own criteria and the user's decision, given the advisor's "no assembly".
