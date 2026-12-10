# RV1c criteria: more Pixhawk 4 vehicles, to make the healthy-noise distribution and the 2.2 m/s² boundary firm

Committed with the scripts before any RV1c download. The user asked for it on 2026-11-14 ("tải thêm log luôn đi cho chắc chắn"), after making 2.2 m/s² a core level ("đưa 2.2 vào chính … máy thực tế vẫn bay ổn").

## Data and rules (unchanged from RV1 and RV1b)

- The same candidates and the same vehicle order as RV1 (`random.Random(92183)`, one log per vehicle, B2a vehicles excluded). The first 62 vehicles, RV1's downloads, are skipped.
- Stop at **40 new eligible logs** or 150 downloads.
- Per log, in one pass:
  - RV1's eligibility and per-sample white-noise σ;
  - RV1b's health rules: H1 (PX4's raw-acceleration rule) and H2 (accelerometer clipping).
- Scripts: `rv1c_more.py`, which calls the RV1 and RV1b functions unchanged, and `rv1c_summary.py`.

## Decision (fixed now), over RV1b's 40 vehicles plus the new ones

| result | decision |
|---|---|
| fewer than 15 healthy vehicles | **INSUFFICIENT** |
| otherwise | **USE**: the healthy per-vehicle σ is the empirical distribution of the simulated vibration (for the safety map and the 3D stages) |

**The upper core level** is the larger of **2.2 m/s²** (user decision) and the healthy p90, rounded up to 0.1 m/s². It is never lowered below the user's 2.2.

Also printed:
- the healthy vehicles above 2.2 m/s²;
- the unhealthy vehicles at or below 2.2 m/s².

These two counts show how sharp the boundary is.

## Limits

- Flight Review is a self-selected sample.
- H1 is a visual rule read with percentiles (as RV1b).
- The IDs used are excluded from the P5a test list.
