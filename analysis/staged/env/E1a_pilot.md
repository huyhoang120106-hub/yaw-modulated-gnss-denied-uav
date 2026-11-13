# E1a pilot flights (pilot seed 92101; development, not results; no E1a seed flown)

Three flights at 5 m/s with the estimator E1g as drafted in `E1a_draft.md`. E1g = E0-std with:
- the drag scale free over the whole flight (block ③, as kdall);
- the gust intensity measured online with the GNSS velocity and E1g's own air velocity (block ②);
- its own accelerometer white-noise estimate in R (requirement 5).

E0 flies; kdall and E1g are passive. Plumbing check: E0's log rows 1–22 are bit-identical with and without E1g in the bank.

| flight | E1g k̂_d (x / y), σ | truth k_d | kdall k̂_d | E1g ŝ / s_true | mean air velocity x / y: E1g, E0, truth |
|---|---|---|---|---|---|
| dry05, vp085 | 1.85 / 1.48, σ 0.02 / 0.03 | 1.12 / 0.99 | 0.07 / 0.05 | 0.36 / 0.43 | 5.94 / −0.43; 7.18 / −1.99; 6.15 / −1.57 |
| dry05, base (no vibration) | 2.11 / 2.14, σ 0.03 / 0.03 | 1.12 / 0.99 | 1.95 / 1.95 | 0.35 / 0.43 | 5.52 / −0.32; 6.57 / −1.51; 6.14 / −1.58 |
| moderate, vp085 | 0.46 / 0.41, σ 0.01 / 0.01 | 1.12 / 0.99 | −0.01 / 0.05 | 0.91 / 0.53 | 1.75 / −9.49; 5.36 / 1.81; 1.63 / −6.86 |

In dry05 base, E1g's k̂_d over the window (6 points from the window start to the loss): 1.36, 1.63, 1.78, 1.90, 2.00, 2.11. It drifts steadily during the straight, constant-heading GNSS phase.

## Reading (development; hypotheses, not tested)

- **The free drag scale drifts even without vibration and with the measured gust intensity.** The estimate is overconfident: σ 0.02–0.03 while it is off by 50–110 %. kdall behaves the same, as in earlier stages (C1 dev: +40–76 %).
- Hypothesis: on a straight path at constant heading, the drag scale and the mean wind are not separable from drag alone. A larger k_d with a smaller airspeed explains the same drag. The process noise of the wind lets the estimate walk along that direction.
- Block ② alone behaves as intended in the two dry05 flights: ratio 0.81–0.82, against 1.21 with E0's air velocity at vp085. In moderate wind, E1g's air velocity is distorted by the drifting k_d (−9.49 against −6.86 across), and ŝ reads 1.7×.

The design question (how the drag scale is obtained) goes to the user before any E1a flight.
