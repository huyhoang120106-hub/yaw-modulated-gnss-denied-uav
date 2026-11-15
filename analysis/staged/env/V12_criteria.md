# V12 criteria: realistic coloured vibration (V1) and E1j's block noise estimate (V2)

**Superseded by `V3_criteria.md` before any large run.** The V12 pilot showed E1j (the right noise, fused per sample) flying shorter than E1h. V3 flies E1j alongside, reported, with E1k as the candidate. V1 and V2 as described here stay valid.

Committed as final with the code before any V12 flight beyond the pilot. It fixes RV2's finding at its root (user 2026-11-16: "phần 5 … định xử lý như nào"; RV2 COLOURED).

## V1: the simulator's vibration made realistic

**Before.** The vibration was white per sample at a per-sample σ (0.15 / 0.85 / 2.2 m/s²). Real healthy vehicles are coloured, mostly high-frequency. Their long-run variance at 0.2 s is a median 0.25× the white statistic (RV2).

**Now** (`opt.vib_real`; `env_run` models `vrlo` / `vrmid` / `vrhi`).
- The **real** high-passed accelerometer series of the 12 measured healthy vehicles (`data/vib_real.csv`, `data/README_vib.md`) are **replayed** one sample per step, on top of the datasheet white noise.
- Per seed, a vehicle is drawn within its group, plus a start offset. The groups are by per-sample σ: low < 0.6 ≤ mid < 1.3 ≤ high m/s².
- The gyro vibration stays as before: g-sensitivity, small.
- **Limits:**
  - the 1 s high-pass leaves the airframe's own motion above 1 Hz in the series, counted as vibration;
  - the vibration is not scaled with thrust;
  - the 203 / 250 Hz logs are replayed sample by sample.

## V2: E1j = E1h + one change

E1h estimates the noise as E[(a_k − a_k−1)²]/2. On the real vehicles that is 0.4–78× the long-run variance that a filter fusing every sample faces. **E1j** (`e1g_pre`, `noise_est = 'blk2'`):
- per block of 40 samples (the 0.2 s fix block), takes the block means m_j;
- forms the statistic 40·(m_j − 2m_{j−1} + m_{j−2})²/6. The second difference removes the slow drag signal, and the statistic equals the per-sample variance for white noise;
- smooths it by an exponential average with E1h's time constant (5 s).

On the library it lies within 0.71–1.60× the truth long-run variance, against E1h's 0.4–78×. `test_e1j` passes: white-noise equality, no bias from a slow drag ramp, and a real vehicle within 2×.

Everything else is E1h's.

## Flights (`v12_cells`, `v12_jobs`)

- Flyers **E1j, E1h**, and **E0** (`e0p`, PX4-style, as G3d) as the reference.
- Each flies its own flight; closed loop; light, moderate × vibration groups low / mid / high (`tdb2a`), path and branch as G3d.
- **Seeds: dev block C, 92301–92350.** New; their purpose (V12) is written here before use.
- 3 × 6 × 50 = **900 flights** on the user's MATLAB (set `v12`).

## Decision (`v12_summary`; fixed now)

**Safe distance** L*_W as G3d (W = 20, 50 m). Per core cell and W, the paired HL ratio E1j/E1h with a 95 % CI.

**Noise-estimate error per flight** (evaluation only):
- |log(estimate at the loss / truth long-run variance at 0.2 s)|, the mean of the two axes;
- the truth is the replayed vehicle's block variance from the library, plus the datasheet white variance;
- the paired bootstrap (2000 resamples, fixed stream) of the median difference E1j − E1h.

**ACCEPT E1j** (it replaces E1h) if all of the following hold:
- (a) **no core cell and W** has E1j/E1h with its CI **below 1**;
- (b) **either** ≥ 2 core cells have E1j/E1h with its CI **above 1 at both W**, **or** the noise-estimate error difference has its CI **below 0**;
- no file is missing.

Otherwise **REJECT**: E1h stays; hypotheses only.

**Reported, no rule:**
- E1h/E0 and E1j/E0 per cell and W. This shows how much the noise awareness gains under **real** vibration. It is not the competitor comparison, which comes later (G3e).
- The vehicles drawn per cell, and the losses of control.

## Pilot (pilot seeds 92101–92102; `V12_pilot.txt`)

- 3 flyers × light, moderate × `vrhi`, plus 3 flyers × light × `vrlo` (seed 92101): 15 flights (Octave).
- Its purpose:
  - the replay runs;
  - the vehicle drawn is logged;
  - E1j's estimate is close to the vehicle's long-run variance and E1h's is not;
  - no error;
  - `v12_summary` on real files;
  - the run time.
