# V3 criteria: fuse the accelerometer at the block rate (E1k), under realistic coloured vibration

Committed as final with the code before any V3 flight beyond the pilot. It supersedes V12, which was never flown beyond its pilot. It is the root fix of RV2 (real vibration is coloured).

## Why (the V12 pilot, pilot seeds; development)

**V12 pilot:** the replayed real vibration of vehicle 12 (per-sample σ 1.5 m/s², long-run variance at 0.2 s only 0.06× the white statistic).

| | L*_20 / L*_50 [m], seeds 92101, 92102 |
|---|---|
| E0 | 27 / 57, 19 / 39 |
| E1h | 57 / 160, 145 / 297 |
| E1j (the right noise level, fused per sample) | 45 / 79, 42 / 93 |

**Hypothesis.** A filter that fuses every 200 Hz sample as white noise has a bandwidth set by R.
- With a small R (E0's default, or E1j's correct long-run value), the high-frequency vibration passes into the states.
- E1h's too-large R narrows the bandwidth, which rejects it, but for the wrong reason.

The root fix is not the number R but **how the coloured measurement is fused**.

## The change (E1k = E1h + one change)

**E1k** (`e1k_ekf_step.m`; `e1g_pre` `noise_est = 'blkf'`; bank member `e1k`):
- the accelerometer (drag) rows are fused once per **0.2 s block** (40 samples, the fix block). The measurement is the **block mean**, with R = the **block-mean variance**: an exponential average (5 s) of (m_j − 2m_{j−1} + m_{j−2})²/6, floored at the nominal white variance / 40;
- the heading row is fused every step, as before;
- this is the classic treatment of coloured measurement noise, averaging to the scale where it is nearly white. It is exact for white noise as well.

**Checks done** (`test_e1k`):
- with a ready block equal to the sample and E0's R, the step equals E0's exactly;
- between blocks, only the heading row is fused;
- for white noise, the block mean and block-mean variance are recovered within 15 %.

Everything else is E1h's.

## Flights (`v3_cells`, `v3_jobs`)

- Flyers **E1k, E1h**. Also flown, reported: **E1j** and **E0** (`e0p`).
- Each flies its own flight; closed loop; light, moderate × the real-vibration groups low / mid / high (`tdb2a+vrlo` / `vrmid` / `vrhi`; `data/README_vib.md`). Path and branch as G3d.
- **Seeds: dev block C, 92301–92350.** Unused, since V12 was not flown; their purpose (V3) is written here before use.
- 4 × 6 × 50 = **1200 flights** on the user's MATLAB (set `v3`).

## Decision (`v3_summary`; fixed now)

- **Safe distance** L*_W as G3d (W = 20, 50 m). Per core cell and W, the paired HL ratio E1k/E1h with a 95 % CI.
- **Noise-estimate error** per flight, as V12: |log(estimate at the loss / the replayed vehicle's truth long-run variance at 0.2 s + datasheet white)|. E1k's estimate is taken as its per-sample equivalent (40× its block-mean variance).
- **ACCEPT E1k** (it replaces E1h) if all of the following hold:
  - (a) **no core cell and W** has E1k/E1h with its CI **below 1**;
  - (b) **either** ≥ 2 core cells have it **above 1 at both W**, **or** the paired noise-estimate error difference E1k − E1h has its bootstrap CI **below 0**;
  - no file is missing.
- Otherwise **REJECT**: E1h stays; hypotheses only.
- **Reported, no rule:** E1h/E0 and E1k/E0 (the noise handling's gain under real vibration), E1j/E1h, the vehicles drawn, the losses of control.

## Pilot (pilot seeds; `V3_pilot.txt`)

- The V12 pilot flights (E1h, E1j, E0 at `vrhi` light / moderate 92101–92102 and `vrlo` light 92101), plus E1k on the same five flight cells.
- Its purpose:
  - E1k flies;
  - its block noise is near the vehicle's long-run variance;
  - `v3_summary` runs on real files;
  - the run time.
