# CE2 result: E1hd's ceiling on the G3f seeds (diagnosis)

- Criteria: `CE2_criteria.md`.
- Output: `CE2_output.txt`.

## Findings

**1. In light wind, E1hd is at or near its ceiling.**
- Ceiling / E1hd: 1.12 / 1.08 at low vibration, 1.10 / 0.95 at mid, 1.10 / 0.93 at high. Every CI includes 1.
- At W 50 at mid and high vibration E1hd even flies farther than the oracle. The oracle keeps E1hd's measured gust model and resets the gust state, so it is not an upper bound in every flight.
- Little is left to seek there. The one remaining piece is the drag at low vibration: drag / E1hd 1.08 / 1.13, CI above 1.

**2. The drag is no longer a limit anywhere else.** Drag / E1hd is 0.96–1.05.
- Compared with CE (E1h: 1.08–1.30 in moderate wind), the drift correction has absorbed the drag-calibration error.
- The CE2 pilot showed the same: with the true drag the learned drift is much smaller.

**3. What is left is the state at the loss in moderate wind, in all three vibration groups.**

| cell | ceiling / E1hd | ceiling / drag (the state part) |
|---|---|---|
| moderate wind, low vibration | 1.26 / 1.43 | 1.29 / 1.36 |
| moderate wind, mid vibration | 1.16 / 1.22 | 1.13 / 1.15 |
| moderate wind, high vibration | 1.11 / 1.26 | 1.17 / 1.26 |

These are the two cells where E1hd does not yet win, plus the one where it wins narrowly.

## The open question

Can an estimator reach the moderate-wind state gap at all? The state oracle sets the wind at the loss to the **truth's 10 s mean** and the gust to 0, and sets the accelerometer bias and tilt to the truth. The gap mixes two things:
- **(a) model error, which can be fixed:** for example the gust model's form or intensity in strong gusts, which a better identification could correct;
- **(b) information no estimator has at the loss:** the size of the current gust, separated from the mean wind and from the bias that compensates it on a straight leg (OHR). This part cannot be reached.

Next (proposed): split it in the three moderate-wind cells with oracles that each give one piece:
- the true gust model only;
- the wind at the loss only (with the covariance reset);
- the bias and tilt only.
