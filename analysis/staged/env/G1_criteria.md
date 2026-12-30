# G1 criteria: gust intensity that survives motor vibration

Committed with the code before any G1 flight. The user asked for this step on 2026-11-13 ("làm g1 đi"); the gate is G1 of `E1_gates.md`. All flights run on the user's MATLAB R2022b ("chạy hết trên matlab đi", 2026-11-13).

## What changes against TI-2 (design requirements of `E1_gates.md`)

| requirement | in G1 |
|---|---|
| 1. own motion from the GNSS velocity, not E0's velocity | **yes**: a GNSS velocity (Doppler) measurement is added to the simulator, see below |
| 2. keep the measurement off E0's drag fusion | **yes**: the ground side no longer passes through E0. The accelerometer side uses E0's b̂_a only, which TI-2VD found harmless (A_c ruled out) |
| 3. drag scaling not from E0's air velocity alone | **not in G1**: V is still the mean of E0's air velocity, as TI-2. It is left to blocks ② and ③ of E1, where the filter knows its own noise |
| 4. keep the white-noise removal | **changed in form**: TI-2 subtracted var(diff f)/2; G1 removes the white noise of both sides by autocovariance extrapolation, with no noise level assumed |
| 5. the filter told its noise level | not in G1 (no filter change) |

## New sensor: GNSS velocity (simulator only; no filter uses it)

- Pixhawk 4 GNSS is the u-blox NEO-M8N. It outputs a Doppler velocity with each fix; PX4's EKF2 fuses it. The simulator so far had position only.
- [UBX] NEO-M8 data sheet UBX-15031086 R14, Table 1: velocity accuracy **0.05 m/s** (note 2: 50 % at 30 m/s). Whether that 50 % is a 2D or a per-axis figure is not stated, so the per-axis std is a **RANGE**, 0.05/1.1774 = 0.042 to 0.05/0.6745 = 0.074 m/s, drawn uniform per flight (`wpn_params` n.gnss_vel).
- Truth NED velocity + white noise, at every GNSS fix (5 Hz). The draws come after every other draw, so a flight with the option off is unchanged.
- Logged as rows 20:21 of the GNSS-phase log (NaN between fixes), with E0's heading as row 22.
- E0-std is unchanged and does not read it.

## Statistic (`g1_stat`)

Window, abstention rule and anisotropy as TI-2. At each GNSS fix j in the window:
- u_j = R(ψ̂_j)ᵀ v_GNSS,j: ground velocity in the body frame, with E0's heading;
- f_j = mean of (acc − b̂_a) over [t_j − 0.1 s, t_j + 0.1 s): the drag specific force, averaged over the half-intervals around the fix (blocks do not overlap);
- m_x = −mean f_x / (|V| V_x), M = diag(m_x, m_x D2yy/D2xx), J = |V| I + VVᵀ/|V|, V = mean E0 air velocity;
- v_a' = −J⁻¹M⁻¹f', g' = u' − v_a' (prime: least-squares line removed over the fixes).

Per axis, with C_l the lag-l autocovariance over the fixes (0.2 s apart), the signal variance is **2C_1 − C_2**: the linear extrapolation of the autocovariance to lag 0. White noise has no autocovariance at lags 1 and 2, so the GNSS velocity noise and the block-averaged accelerometer noise (vibration included) drop out without their level being known. The gust's own autocovariance falls by well under 1 % over 0.4 s at the gust scales flown.

ŝ = sqrt(max((σ_x² + σ_y²)/2, 0)). No reading with fewer than 50 fixes (10 s) in the window.

Unit test (`tests/test_g1_stat.m`, synthetic log, quadratic drag, gust 0.49 m/s, own motion 0.3 m/s): ŝ = 0.489 with no noise; **0.493 with 0.85 m/s² accelerometer noise and 0.074 m/s GNSS velocity noise**, neither level given to the statistic.

## Run (`g1_cells`, `g1_jobs`; E0 flying, closed loop, as TI-2)

- **core** (63 cells): turbulent winds dry02, dry05, dry10, vk05, light (MoTUS), moderate, strong (WFIP2) × path speed 3, 5, 8 m/s × model `base`, `vp015`, `vp085` (B2a post-filter vibration 0.15 / 0.85 m/s²).
- **robust** (14 cells): 5 m/s, the same winds × `vp280` (2.8 m/s², the outlying B2a vehicle) and `sh08` (truth drag law with a linear share).
- No-turbulence winds are out of scope (user decision, `decisions.md` 2026-11-13).
- **New dev seeds 92117–92124** (8 per cell, 616 flights). TI-2 and TI-2V used 92109–92116, where G1 was designed.
- Platform: the user's MATLAB R2022b, one platform for the whole table.

## Rule per cell and decision (TI-2's thresholds, unchanged; `g1_summary`)

Per cell, over the flights that did not abstain:
- median s_true ≥ 0.3 m/s: PASS if the median of ŝ / s_true is in **[0.77, 1.30]**;
- median s_true < 0.3 m/s: PASS if the median |ŝ − s_true| ≤ **0.1 m/s**;
- NOT MEASURABLE if ≥ 50 % of the flown flights abstained; NOT FLOWN if every flight was infeasible (strong wind); MISSING or NO READING count as FAIL.

| result | decision |
|---|---|
| no core cell FAILs, and ≤ 20 % of the flown core cells are NOT MEASURABLE | **PASS (G1)** |
| the same, and no robust cell FAILs | **PASS and ROBUST** |
| otherwise | **FAIL** |

Also printed per cell: the TI-2 statistic's ratio on the same flights (reference only).

A FAIL is reported with hypotheses only; nothing is fixed and re-run.

## Smoke flights (disclosed; not results)

Before this commit, one pair of flights on the pilot seed 92101 (dry05, 5 m/s, vp085), with and without the GNSS velocity, checked only the plumbing:
- rows 1–19 of the log are bit-identical with the option on and off;
- the G1 statistic runs on the log.

Their numbers are in `G1_smoke.txt`. Seed 92101 is not a G1 seed.

## Limits

- 8 seeds per cell; no CI.
- The GNSS velocity noise is white; a receiver's own filtering would colour it.
- E0's heading rotates the GNSS velocity into the body frame.
- Requirement 3 is not addressed (see above).
- The vibration is white; tonal and aliased vibration is not tested.
