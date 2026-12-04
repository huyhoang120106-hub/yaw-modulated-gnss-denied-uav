# data/vib_real.csv: real coloured vibration of healthy PX4 vehicles (stage V1)

**Source.** The 12 measured healthy vehicles of RV2 (`analysis/staged/env/RV2.md`): public PX4 Flight Review logs, healthy by PX4's own vibration rules (RV1b / RV1c).

**Content.** Per vehicle, about 120 s of the horizontal `sensor_combined` accelerometer (x, y) in steady in-air segments (GNSS fix ≥ 3, eph ≤ 5 m, |v_z| < 1 m/s, ≥ 60 s), high-passed by removing a centred 1 s moving average, one row per log sample. Columns: `vehicle` (1–12), `ax`, `ay` [m/s²]. Produced by `experiments/rv1/rv2_library.py`.

**Use.** `opt.vib_real` in `wpn_simulate`: replayed one sample per filter step (200 Hz), added to the datasheet white noise. The vehicle and the start offset are drawn per seed. Cell groups (`env_run`): per-sample σ < 0.6 (low), 0.6–1.3 (mid), ≥ 1.3 m/s² (high).

| vehicle | log id | log rate [Hz] | per-sample σ [m/s²] | q x / y (RV2) |
|---|---|---|---|---|
| 1 | 00a65a6f-5b34-4c64-ab48-cc90a0ffc147 | 200 | 1.116 | 0.03 / 0.10 |
| 2 | 11a5ce93-2db2-4841-8121-981543d8824c | 200 | 1.404 | 0.07 / 0.14 |
| 3 | 18df1b8a-1fd3-421a-bb41-26b41f605555 | 200 | 0.173 | 1.55 / 2.96 |
| 4 | 3622fe91-c8c1-4cbc-b2b0-6b3a945cd879 | 200 | 1.646 | 0.04 / 0.04 |
| 5 | 446a25d4-a7c8-460a-80be-a6dbb8cdfc24 | 203 | 0.013 | 0.41 / 0.92 |
| 6 | 6693eb08-b435-4e55-9209-15621b4f8f4f | 199 | 1.622 | 0.64 / 0.14 |
| 7 | 9008c33e-6e80-4cbc-ab8f-fb2123fedff9 | 201 | 1.036 | 0.82 / 0.22 |
| 8 | 9a399490-3da7-4176-be61-2a4c3422cc8f | 200 | 1.258 | 0.10 / 0.04 |
| 9 | 9c9d277d-0d83-4434-b9ed-d19568da69b6 | 200 | 0.511 | 0.63 / 0.14 |
| 10 | b673ea96-3bf0-4114-9f9f-5d26ae8dcb85 | 250 | 0.719 | 0.51 / 0.29 |
| 11 | e6931a7a-85d1-4483-bde7-b5bab8e751e4 | 200 | 1.936 | 0.04 / 0.01 |
| 12 | fb2dae48-819c-477b-be56-142d2fc5a3cc | 200 | 1.513 | 0.07 / 0.06 |

**Groups** (env_run bounds 0.6 / 1.3 m/s²): low = 3, 5, 9; mid = 1, 7, 8, 10; high = 2, 4, 6, 11, 12.

**Limits.**
- The 1 s high-pass leaves the airframe's own motion above 1 Hz in the series, counted here as vibration.
- The two non-200 Hz logs (203, 250 Hz) are replayed sample by sample at 200 Hz. Their per-sample correlation is kept; their frequencies are scaled.
- The vibration is not scaled with thrust: it is the logged flight's own level.

## data/vib_real3.csv (stage S5, the 3D port; user decision 2026-12-04 "trích lại từ log thật")

Same 12 vehicles, same steady runs and samples as `vib_real.csv`, with the vertical accelerometer `az` added (the same
1 s centred high-pass, which also removes gravity's mean). Produced by `python3 -I experiments/rv1/rv2_library.py
<RV2 dir> data/vib_real3.csv 3`. Checked on 2026-12-04: its `vehicle, ax, ay` columns are byte-identical to
`vib_real.csv`, and the 2-axis rerun reproduces `vib_real.csv` byte for byte (the cached RV2 logs).

Per-sample σ of az [m/s²] (high-passed series, `std`): 1 0.594, 2 0.983, 3 0.859, 4 0.762, 5 0.037, 6 0.722,
7 1.549, 8 1.035, 9 0.615, 10 1.470, 11 0.624, 12 0.944. The z groups are not set yet (S5 criteria).
