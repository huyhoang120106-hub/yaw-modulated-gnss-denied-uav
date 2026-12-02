# DG criteria: where the drag-uncertainty damage comes from (diagnosis, full simulation)

Written 2026-12-02, before any DG flight. The user chose "(a) chẩn đoán tiếp lỗi 2 trước".

## Why

- E2 YC flies short and over-confident whenever its claimed drag uncertainty is about 4 % or more, even with the drag right and the claim honest (`CF_criteria.md` F2).
- Using the drag once did not help (`B2_criteria.md`: NEES60 7.4 / 3.4).
- Cutting the drag scale's measurement path did (600 m, NEES60 1.06).
- Open hypotheses: **H-cons** (the consider scale stops the wind from absorbing a drag error that is not a pure scale) and **H-law** (E2's law takes part of the drag error as gust).

## Flights (Octave, full simulation)

All four fly on 92754 (strong; the worst F2 case), half width 60, e2c's YC mission, the current base (no B2), the debug log on, set `dg`.

| id | drag after the calibration | claim | e1over |
|---|---|---|---|
| A1 | e2c's own calibration (error 7–10 %) | 1 % | `cal_sig_set` 0.01 |
| A2 | e2c's own calibration | 8 % | `cal_sig_set` 0.08 |
| A3 | **truth drag law** (oracle, diagnosis only) | 1 % | `oracle.drag`, `cal_sig_set` 0.01 |
| A4 | **truth drag law** | 8 % | `oracle.drag`, `cal_sig_set` 0.08 |

The oracle path now takes a set claim (`wpn_simulate`, stage DG; it gave the 2 % floor before). Every flight logs L\*100 / L\*200, NEES60, the wind law at the entry (σ, T, q), and the debug time series.

## Labels (fixed now)

| label | condition | reading |
|---|---|---|
| **M-struct** | A4's L\*200 < 0.7 × A3's AND A4's NEES60 > 2.1 | the claim breaks the filter with NO drag error: a structural or implementation defect in how the consider scale is carried |
| **M-form** | A4's L\*200 ≥ 0.85 × A3's AND A4's NEES60 ≤ 2.1, while A2's L\*200 < 0.7 × A1's | the harm needs a real drag error that is not a pure scale (H-cons) |
| **M-law** | the law's σ or q at the entry differs by more than 30 % between A1 and A2 | logged beside the others (H-law candidate) |
| otherwise | | mixed: reported, no reading |

The next step follows the label and is written before it runs:
- M-struct → trace the consider rows through one step;
- M-form → a drag-error model that matches the calibration's error (speed and axis);
- M-law → freeze the law at the calibration.

## Result (Octave, full simulation, 92754, half width 60, 2026-12-02): **M-struct**

| id | drag after the calibration | claim | L\*100 / L\*200 [m] | NEES60 | law at the entry σ / T / q |
|---|---|---|---|---|---|
| A1 | calibrated (1.07 / 1.10 of the truth) | 1 % | 371 / 732 | 1.46 | 1.089 / 2.34 / 0.116 |
| A2 | calibrated | 8 % | 231 / 352 | 7.56 | 1.089 / 2.34 / 0.116 |
| A3 | **truth drag law** | 1 % | 372 / 752 | 1.43 | 1.083 / 2.34 / 0.117 |
| A4 | **truth drag law** | 8 % | 230 / 403 | 5.57 | 1.083 / 2.34 / 0.117 |

- **M-struct = true:** with no drag error at all, an 8 % claim halves L\*200 (752 → 403 m) and makes the filter over-confident (NEES60 1.43 → 5.57). An over-claim on an exact parameter can only make a correct consider filter more conservative. **The defect is in the filter, not in the drag.**
- **M-form = false, M-law = false:** the law is the same under both claims.
- Next, per the label: find what in the full filter turns a larger consider variance into a larger true error and a smaller reported one.

## DG2 (written before flying): which part of the truth is needed for the defect

All four: the truth drag oracle, half width 60, the debug log on, set `dg2`.

| id | wind | vibration | claim |
|---|---|---|---|
| B1 | 92754's measured segment | **off** (`novib`, diagnosis switch) | 1 % |
| B2 | same | off | 8 % |
| B3 | **synthetic Dryden** at 92754's strength (`dry13`: 13.4 m/s mean, σ 1.6 m/s) | none | 1 % |
| B4 | same | none | 8 % |

**Labels (fixed now):**
- **N-vib:** B2's L\*200 ≥ 0.85 × B1's and B2's NEES60 ≤ 2.1 → the defect needs the vibration.
- **N-wind:** not N-vib, and B4's L\*200 ≥ 0.85 × B3's with B4's NEES60 ≤ 2.1 → it needs the measured wind (a wind-model mismatch).
- **N-core:** B4 also fails (L\*200 < 0.85 × B3's or NEES60 > 2.1) → it lives in the filter with a matching truth.

The next step follows the label:
- N-vib → the vibration model's consider interaction;
- N-wind → the wind-model mismatch with the consider scale;
- N-core → a step-by-step trace of the consider rows in `wps_ekf_step_aug`.

## DG2 result, part 1, and revision 1 (2026-12-02)

| id | wind | vibration | claim | L\*100 / L\*200 [m] | NEES60 |
|---|---|---|---|---|---|
| B1 | 92754 measured | off | 1 % | 372 / 752 | 1.43 |
| B2 | 92754 measured | off | 8 % | 230 / 403 | 5.57 |

- The vibration was applied in A3 / A4 (vehicle 5 of the low group; the logged errors differ by up to 0.8 m from B1 / B2), but it is small here, and L\* rounds to the same metres.
- **N-vib = false:** without vibration the 8 % claim still halves L\*200 (403 vs 752) and NEES60 is 5.57. The defect does not need the vibration.
- **B3 / B4 did not fly:** the synthetic `dry13` (13.4 m/s mean) is refused as infeasible by the run's synthetic-wind check (va_max 14.7 m/s).
- **Revision 1:** B3 / B4 re-flown with `dry09` (9 m/s mean, σ 1.6 m/s), the strongest the check accepts. The labels are unchanged; N-wind / N-core are read from B3 / B4 at 9 m/s.

## Trace of A3 / A4 (truth drag; claims 1 / 8 %), from the debug log

| t − entry [s] | velocity error A3 / A4 [m/s] | claimed velocity sd (both) | corr(wind_x, kd_x) A3 / A4 |
|---|---|---|---|
| −10 | 0.37 0.28 / 0.34 0.26 | 0.26 | −0.07 / −0.46 |
| 0 | 0.23 −0.42 / 0.19 −0.39 | 0.27 | −0.04 / −0.28 |
| 10 | 0.13 −0.19 / −0.22 −0.31 | 0.73 | −0.03 / −0.16 |
| 30 | 0.31 −0.37 / −0.77 −0.84 | 1.14 | −0.02 / −0.10 |
| 60 | −0.12 −1.18 / −1.78 −1.81 | 1.28–1.29 | −0.02 / −0.05 |

- At the entry the two are the same. After it, A4's true velocity error grows faster, while both claim the same velocity spread: **the larger claim moves the estimate without entering the reported velocity covariance.**
- The difference sits in the wind–drag-scale cross-covariance (−0.28 at the entry in A4, about 0 in A3). Through it, the accelerometer innovations move the wind and velocity estimates.
- Hypothesis (not tested): through that channel, the part of the measured wind the filter's wind model does not describe is routed into the estimate. B3 / B4 (synthetic wind matching the model) and the light-wind pair L01 / L08 (92651, truth drag) are flying.

## DG2 result, part 2: **N-core** (Octave, full simulation, truth drag)

| id | wind | claim | calibrated / true drag (5 m/s, logged) | L\*100 / L\*200 [m] | NEES60 | law σ / T / q at the entry |
|---|---|---|---|---|---|---|
| B3 | synthetic Dryden `dry09` (9 m/s, σ 1.6) | 1 % | 0.997 / 0.975 | 317 / 486 | 1.18 | 1.376 / 5.57 / 0.059 |
| B4 | same | 8 % | same | 163 / 200 | 8.33 | 1.376 / 5.57 / 0.059 |
| L01 | 92651 measured, light | 1 % | 0.88 / 0.87 | 510 / 916 | 1.10 | 0.840 / 3.12 / 0.045 |
| L08 | same | 8 % | same | 594 / 803 | 0.45 | 0.840 / 3.12 / 0.045 |

- **N-wind = false, N-core = true:** with a synthetic wind that matches the filter's model, the 8 % claim still more than halves L\*200 (486 → 200) and NEES60 rises 1.18 → 8.33. The defect lives in the filter with a matching truth.
- **It scales with the drag force:** in light wind (air speed ≈ 7 m/s) the 8 % claim behaves as a correct consider filter should (a little shorter, more conservative: NEES60 0.45). In strong wind the drag acceleration is ≈ 6 m/s², so 8 % is ≈ 0.5 m/s² of model uncertainty; the defect appears there.
- **Next (per the label): trace the consider rows through the steps.** Log, for some post-entry steps of a strong-wind pair (1 % / 8 %, truth drag): the accelerometer innovation, its predicted covariance S, the gain rows of velocity and wind, and the drag-scale columns of P. Question: do the innovations stay inside S (NIS ≈ 2), and which gain term moves the estimate?
