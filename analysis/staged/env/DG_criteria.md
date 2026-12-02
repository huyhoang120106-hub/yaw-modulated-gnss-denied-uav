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
