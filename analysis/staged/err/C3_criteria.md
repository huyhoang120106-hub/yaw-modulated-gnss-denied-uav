# Stage C3 criteria: is the wind headroom at re-entry reachable? (2D, dev)

Committed before any C3 flight. The question comes from `C2.md`.

- O1 (wind set to the truth at the re-entry) gives 1.2–1.4 × over the S1 hover.
- No recalibration manoeuvre reached that gain.
- O1 sets two things at once: the low-pass mean wind (true 10 s mean) and the gust state (the rest
  of the instantaneous wind).
- A calibration procedure can at best learn the mean. The gust at the entry is unpredictable.

## Arms

Each arm is applied to the S1 hover entry state. C1's stack and seeds are used: 92101–92140, both
classes, std flight. That is 80 flights.

| arm | set to the truth at the entry |
|---|---|
| S1 | nothing |
| O1 | mean + gust (as C1) |
| **O1m** | mean wind only (`loss_reset 'wind_mean'`) |
| **O1g** | gust state only (`loss_reset 'wind_gust'`) |
| O2, O3 | as C1 |

Reproducibility: S1, O1 and O3 must match C1 dev on the same seeds (same code path). The check
reports the maximum |ΔL*|.

## Rule

For each class and W: HL [CI] of each arm against S1. Then the **mean share** s of O1's log gain,
taken over the seeds where O1 / S1 > 1.1:

  s = median of log(O1m / S1) / log(O1 / S1)

The verdict:
- **gust-limited** if s < 1/3 in every class × W cell. The wind headroom is not reachable by
  mean-wind calibration, and the paper's C conclusion is negative with a mechanism.
- **mean-limited** if s > 2/3 everywhere. A better mean-wind procedure is still worth designing.
- **mixed** otherwise. The numbers are reported.
