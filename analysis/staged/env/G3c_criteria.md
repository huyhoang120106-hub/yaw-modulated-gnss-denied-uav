# G3c criteria: does E1g fly farther without GNSS than the existing estimators, exactly as they are?

**DRAFT, not binding: pending two user decisions (2026-11-14).**
1. E0 as the PX4 manual says: drag calibrated from a log (BCOEF / MCOEF), noise and gust parameters at their defaults.
2. A flight whose estimator loses control before the loss counts as L* = 0 for that estimator only, instead of removing the seed for all four. In the smoke, kdall diverged at 57 s, before the loss.

No G3c flight is to be run until this file is final.

Drafted with the code before any G3c flight. It replaces G3b, which the user withdrew before any result on 2026-11-14: the competitors must not borrow E1g's parts ("bộ của nó không có sao lại thêm vào"). The gate and its threshold are those of `E1_gates.md` G3, unchanged.

## Flying estimators (each flies its own flight)

| id | what it is | as in |
|---|---|---|
| **E0** (`std`) | E0-std, frozen: PX4 EKF2-style drag fusion with the **default drag model** (no calibration) and a **fixed noise tuning** (not told the vehicle's vibration) | PX4 as shipped |
| **kdall** (`kdall`) | E0-std with the drag scale learned in flight from the default model | the published VDM-style design (Khaghani & Skaloud 2016; Crocoll & Trommer 2014) |
| **khgm** (`khgm`) | E0-std with the gust intensity chosen from the GNSS-phase likelihood (× 0.25 … × 4 components) | ENV-G, the alternative way to "know the gust" |
| **E1g** (`e1g`) | the user's estimator, complete: drag calibration (DR), accelerometer-noise awareness, measured gust model (lag-1) | `E1a`, `G1c`, `DR` |

Nothing of E1g is given to the competitors. The difference measured is **the whole of E1g against what exists**.

## Flights (`g3c_cells`, `g3c_jobs`)

- **6 core cells:** light (MoTUS) and moderate (WFIP2) × vibration 0.15 / 0.85 / 2.2 m/s², all with the per-seed realistic truth drag law (`tdb2a`). Speed 5 m/s, heading held, 300 s branch after the loss, e_stop 1000 m.
- **Seeds 92133–92182, N = 50.** These are the seeds of the withdrawn G3 and G3b; no result of either was read. **1200 flights** on the user's MATLAB.

## Safe distance and decision (`g3c_summary`; as G3, fixed now)

- **L*_W** is the true ground distance flown from the loss until the flying estimator's error first exceeds W/2, for W = 20 and 50 m. The 1 Hz log is interpolated, and a flight with no violation is censored at the branch end.
- A divergence after the loss ends L* there. Seeds where any of the four flights diverged before the loss are left out of that cell.
- Per core cell and W:
  1. the **best competitor** is whichever of E0, kdall and khgm has the largest median L*_W;
  2. compute the paired Hodges–Lehmann ratio L*_W(E1g) / L*_W(best), with a 95 % CI (Wilcoxon signed-rank on the log ratios);
  3. **PASS** if the CI lower bound is above 1.
- **DECISION G3c: PASS** if all 6 cells pass at both W and no file is missing. Otherwise **FAIL**.

Also printed: the medians of all four and E1g's ratio against each competitor.

A FAIL is reported with hypotheses only.

## Smoke (disclosed; pilot seed 92101, light, vp085, one flight each; `G3c_smoke.txt`)

It checks that each estimator flies and logs its error row, and that `g3c_summary` runs on real files.

## Limits

- Dev seeds; the official test is 3D (PLAN_v4).
- Heading held.
- The value of each of E1g's parts separately is not measured here (the withdrawn G3b would have). It can be added later if needed.
