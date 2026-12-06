# G3b criteria: does E1g fly farther without GNSS than the competitors, set up as a PX4 user would?

**WITHDRAWN by the user on 2026-11-14, before any G3b result** ("sao lại cho mượn … bộ của nó không có sao lại thêm vào"). The competitors must be compared exactly as they are, without E1g's calibration and noise awareness. It is replaced by G3c (`G3c_criteria.md`). The `e0c` / `kdc` / `khc*` code stays, unused.

Committed with the code before any G3b flight. The user asked for this step on 2026-11-14 ("làm đi"). It replaces the withdrawn G3: real vibration (RV1–RV1c), realistic drag (DR), and fair competitors. The gate and its threshold are those of `E1_gates.md` G3, unchanged.

## Flying estimators (`env_member`; each flies its own flight; E0-std passive)

| id | what | why |
|---|---|---|
| **E0+** (`e0c`) | E0-std with **the same drag calibration as E1g** (`e1g_dragfit` on the figure-eight, as a PX4 user calibrates EKF2_BCOEF from a log) and **the same accelerometer-noise awareness** (`e1g_pre`, as a tuned EKF2_ACC_NOISE). Gust model nominal. | the industrial practice, done properly |
| **kdall+** (`kdc`) | E0+ with the drag scale estimated over the whole flight from the calibrated value. The scale now also scales the linear term, so it acts on the calibrated linear form. | the published VDM-style design (Khaghani & Skaloud 2016; Crocoll & Trommer 2014), given the same set-up |
| **khgm+** (`khgc`) | E0+ with the gust intensity chosen from the GNSS-phase innovation likelihood (mixture of × 0.25 … × 4 components, as khgm / ENV-G) | the alternative way to "know the gust intensity" |
| **E1g** (`e1g`) | E0+ with the **measured** gust intensity (block ②, lag-1, `E1a`–`DR`) | ours |

E1g differs from E0+ **only in the measured gust model**. G3b therefore measures the value of the paper's contribution, not of calibration or tuning, which every estimator gets.

Code changes (before any flight):
- `wps_ekf_step_aug` and `env_ekf_step_nis`: the drag-scale states also scale D1. For E0-std, D1 = 0, so its outputs are unchanged. `test_wpn`, `test_e1g` and `test_e1g_dragfit` all pass.
- The controller's feed-forward uses the flying member's drag model.
- Mains `e0c`, `kdc`, `khgc`.

## Flights (`g3b_cells`, `g3b_jobs`)

- **6 core cells:** light (MoTUS) and moderate (WFIP2) × vibration 0.15 / 0.85 / 2.2 m/s², all with the per-seed truth drag law (`tdb2a`). Speed 5 m/s, heading held, 300 s branch after the loss, e_stop 1000 m.
- **Seeds:** 92133–92182, **N = 50**. These are the withdrawn G3's seeds; no G3 result was ever read. They are the only 50 dev seeds left. **1200 flights** on the user's MATLAB.

## Safe distance and decision (`g3b_summary`; as G3, fixed now)

- **L*_W** is the true ground distance flown from the loss until the flying estimator's position error first exceeds W/2, for W = 20 and 50 m. The 1 Hz log is linearly interpolated, and a flight with no violation is censored at the branch end.
- A divergence after the loss ends L* there. Seeds where any of the four flights diverged before the loss are left out of that cell.
- Per core cell and W:
  1. the **best competitor** is whichever of E0+, kdall+ and khgm+ has the largest median L*_W;
  2. compute the paired Hodges–Lehmann ratio L*_W(E1g) / L*_W(best), with a 95 % CI (Wilcoxon signed-rank on the log ratios);
  3. **PASS** if the CI lower bound is above 1.
- **DECISION G3b: PASS** if all 6 cells pass at both W and no file is missing. Otherwise **FAIL**.

Also printed: the medians of all four and E1g's ratio against each competitor.

A FAIL is reported with hypotheses only.

## Smoke (disclosed; pilot seed 92101, light, vp085, one flight each; `G3b_smoke.txt`)

All four fly and calibrate; none diverged. L*_20 / L*_50 (single seed, not a result):

| E0+ | kdall+ | khgm+ | E1g |
|---|---|---|---|
| 77 / 140 m | 68 / 176 m | 77 / 174 m | 78 / 104 m |

## Limits

- Dev seeds; the official test is 3D (PLAN_v4).
- Heading held.
- The calibration's own uncertainty is over-confident (DR). That matters for G4, not for L*.
- **Runtime:** the khgm+ flights carry 6 filters, and on Octave a flight takes about 8 (E0+, kdall+, E1g) to 17 (khgm+) minutes.
