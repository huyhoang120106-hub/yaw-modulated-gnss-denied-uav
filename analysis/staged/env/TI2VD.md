# TI-2VD result: where motor vibration enters TI-2's gust intensity

- Criteria: `TI2VD_criteria.md`, committed with the script before the analysis (52fa675).
- Output: `TI2VD_summary_output.txt`.
- It reads the existing flights: TI-2V paired with TI-2 `base`, same wind and seed, 5 m/s, Octave. There is no new flight.
- The identity check is **VALID**: the largest residual is 1.3e-12 relative, against a limit of 1e-9.

## Decision: **MIXED** (by the rule fixed before the analysis)

Over the five vp085 cells (38 paired flights), the median share of the excess D tot:

| term | share | verdict |
|---|---|---|
| D G, ground side (V1) | **0.44** | CONTRIBUTES |
| D A_m, drag-matrix scaling | 0.13 | MINOR |
| D A_c, coloured accelerometer path (V2) | 0.09 | RULED OUT |
| D X, cross term | 0.20 | MINOR |

No term reaches 0.5, so the verdict is MIXED. The ground side is the largest single term.

## Per cell (vp085, medians)

| wind | D tot [m²/s²] | share G | share A_m | share A_c | share X |
|---|---|---|---|---|---|
| Dryden 0.5 | 0.76 | 1.29 | 0.06 | 0.07 | −0.54 |
| Dryden 1.0 | 1.83 | 0.41 | 0.10 | 0.19 | 0.26 |
| von Kármán 0.5 | 1.77 | 0.84 | 0.15 | 0.06 | −0.03 |
| light (MoTUS) | 1.47 | 0.40 | 0.08 | 0.13 | 0.42 |
| moderate (WFIP2) | 8.65 | 0.14 | 0.36 | 0.04 | 0.34 |

A share above 1 means other terms are negative in that cell.

## Direct readings (context, not part of the verdict)

| reading, median | base | vp015 | vp085 | vp280 |
|---|---|---|---|---|
| jitter of v_g [m/s] | 0.010–0.013 | 0.013–0.014 | **0.036–0.064** | 0.30–0.47 |
| std of detrended b̂_a [m/s²] | 0.002–0.015 | 0.003–0.009 | 0.037–0.13 | 0.23–0.31 |

- **E0's ground velocity follows the vibration.** Its jitter grows 3–6× at vp085 and about 30× at vp280.
- **E0's bias estimate follows it too** (about 10–25× at vp085). But that part reaches f mostly as fast noise: A_c is ruled out, so the white-noise subtraction does remove it.

## What the numbers say (descriptive; not a verdict)

- **Synthetic winds (Dryden, von Kármán):** the ground side carries all or most of the excess. Vibration enters ŝ through E0's ground velocity (V1).
- **Measured winds (light, moderate) and Dryden 1.0:** two more terms join.
  - **The cross term X is positive (0.26–0.42).** The same vibration then appears in the ground side and the air side with errors of opposite sign, so in g' = v_g' − v_a' they add instead of cancelling. That fits a shared path: E0 fuses the vibrating accelerometer through its drag model into v̂ (as in TI-2E, H5), and TI-2 also reads that accelerometer for v_a.
  - **Drag-matrix scaling (A_m) grows in moderate wind (0.36).** Vibration moves E0's mean air velocity, so M and J are mis-scaled. The new abstentions in TI-2V point the same way.
- **The coloured accelerometer path (V2) is not the channel.** That part of the white-noise subtraction works.
- V3 (closed loop): the excess is largest in moderate wind (8.7 m²/s² against 0.8–1.8). The terms that grow there are X and A_m, both tied to E0's drag fusion and air-velocity estimate.

## Design requirements for the new estimator (from this result; the user's decision)

1. The reference for the vehicle's own motion should **not** be E0's ground velocity, which is fused with the vibrating accelerometer through drag. A candidate is the GNSS velocity itself at 5 Hz, whose noise is known from the receiver.
2. The gust measurement and E0's drag fusion should not share the accelerometer noise, so that the cross term X cannot arise.
3. The drag scaling (V, m_x) should not come from E0's air-velocity estimate alone.
4. The white-noise subtraction can stay: it already removes the accelerometer's own vibration noise.
5. Vibration at 0.85 m/s² is a required test condition for the new estimator.

These are not tested here. Any change to the method needs new criteria and new seeds.

## Limits

- 8 seeds per cell. 4 pairs were lost to abstention at vp085.
- The paired flights share the wind draws but not the exact path, so the gust part of G does not cancel exactly. That is why the vp015 shares are noisy (for example light: R_y −4.0).
- Per-flight shares are unstable when other terms are negative, as in Dryden 0.5.
- The vibration is white; tonal and aliased vibration was not tested.
- Octave only.
