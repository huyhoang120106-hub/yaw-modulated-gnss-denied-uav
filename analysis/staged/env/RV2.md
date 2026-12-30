# RV2 result: the real post-filter vibration is **not white**

- Criteria: `RV2_criteria.md` (committed before the download).
- Script: `experiments/rv1/rv2_white.py`. Output: `RV2_output.txt`.
- 12 of the 14 healthy vehicles were measured. Two have no steady run of ≥ 60 s after the gap split.

## Decision: **COLOURED** (by the fixed rule)

Only 1 of 12 vehicles has |ρ1| ≤ 0.1 on both axes. |ρ1| has a median of 0.35 and a maximum of 0.90.

| log | rate | x: ρ1 / ρ2 / q | y: ρ1 / ρ2 / q |
|---|---|---|---|
| 00a65a6f | 200 | −0.72 / +0.09 / 0.03 | −0.65 / +0.05 / 0.10 |
| 11a5ce93 | 200 | −0.42 / −0.62 / 0.07 | −0.26 / −0.45 / 0.14 |
| 18df1b8a | 200 | +0.13 / −0.64 / 1.55 | +0.26 / −0.26 / 2.96 |
| 3622fe91 | 200 | +0.04 / −0.73 / 0.04 | +0.01 / −0.66 / 0.04 |
| 446a25d4 | 203 | −0.16 / −0.07 / 0.41 | +0.25 / +0.19 / 0.92 |
| 6693eb08 | 199 | −0.37 / −0.26 / 0.64 | −0.19 / −0.62 / 0.14 |
| 9008c33e | 201 | +0.46 / +0.30 / 0.82 | +0.00 / −0.02 / 0.22 |
| 9a399490 | 200 | −0.59 / +0.09 / 0.10 | −0.42 / −0.13 / 0.04 |
| 9c9d277d | 200 | +0.00 / +0.12 / 0.63 | +0.21 / −0.66 / 0.14 |
| b673ea96 | 250 | +0.39 / −0.01 / 0.51 | +0.43 / −0.27 / 0.29 |
| e6931a7a | 200 | −0.33 / −0.42 / 0.04 | −0.66 / −0.02 / 0.01 |
| fb2dae48 | 200 | −0.90 / +0.75 / 0.07 | −0.74 / +0.41 / 0.06 |

q = v_40 / w is the long-run noise variance at the filter's 0.2 s block, divided by E1h's statistic (Δa)²/2. Per vehicle (median of the axes), q has a median of **0.25** and a range of 0.02–2.26. **10 of 12 vehicles lie outside [0.5, 2].**

## Reading

**Most healthy vehicles vibrate at high frequency.**
- ρ1 or ρ2 is strongly negative: aliased motor vibration, a near-periodic oscillation.
- Averaged over the filter's 0.2 s, most of it cancels. The noise that matters to a filter fusing every sample is typically **4× smaller in variance** than (Δa)²/2, and up to 50× smaller.
- A few vehicles are low-passed (ρ1 > 0). For them, (Δa)²/2 is too small (q up to 3).

**Consequences** (none tested yet; they go to the user):
1. **The simulator's vibration is not realistic.**
   - It is white per sample at the per-sample σ of these vehicles (0.15 / 0.85 / 2.2 m/s²).
   - A real vehicle with the same per-sample σ has, typically, a 4× smaller effective noise.
   - So every 2D result so far that depends on the vibration cells is measured under a harsher-than-real noise. That covers G3d's large gains of the noise awareness and O2.
2. **E1h's noise estimate (Δa)²/2 measures the wrong quantity for coloured noise.**
   - It is typically 4× too large on these vehicles: too cautious, under-using the accelerometer.
   - On a few vehicles it is too small: over-confident.
3. **The root fix is in two parts:**
   - (V1) the simulator's vibration replaced by real coloured vibration, replayed from these vehicles' high-passed accelerometer series;
   - (V2) E1h's estimate replaced by the long-run variance at the filter's block scale (consecutive block-mean differences).

## Limits

- The high-pass (1 s moving average) leaves real airframe motion above 1 Hz in the series, which is counted as noise. That makes q, if anything, too large.
- 12 vehicles; two log rates (200, 250 Hz).
