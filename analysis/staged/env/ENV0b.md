# Stage ENV0b result: hybrid drag-residual NN — **PASS** (N2, N3; N1 unit test; N4 reported)

Criteria: `ENV0b_criteria.md` (5a864cd), committed before the training flights.
- Training: 100 calm-air flights on dev seeds 92151–92200 (50 per truth law; training 92151–92190, validation 92191–92200), 10 Hz GNSS-phase samples.
- Checks: 20 flights on seeds 92101–92110. Octave 8.4.0.
- Code: 206b28d (the training flights were resumed after a container restart; chain fix cd4333a).
- Check: `checks/check_env0b.m`.

| # | check | result | threshold |
|---|---|---|---|
| N1 | unit tests (`tests/test_env_nn.m`: Jacobian, clipping, zero network = E0 step) | PASS | PASS |
| N2 | sh08 planted residual: network at the true air velocity against the true residual (validation) | R² = **0.546** | ≥ 0.5 |
| N3 | no harm, base, light, 5 m/s, Y0 | median e_kdnn / e_kd (120 s) = **0.853** [0.377, 7.67] | ∈ [0.8, 1.25] |
| N4 | report: sh08, light, 5 m/s, Y0 | median e_kdnn / e_kd = **0.771** (120 s), **0.740** (300 s); per seed (120 s) 0.09–1.75 | — |

Training detail (validation samples):

| law | samples train / val | best epoch | R² network | R² still-air label | R² filter label | rms true residual | rms network error |
|---|---|---|---|---|---|---|---|
| base | 123 263 / 29 423 | 32 | −0.17 | 0.69 | 0.68 | 0.263 m/s² | 0.284 m/s² |
| sh08 | 123 263 / 29 423 | 29 | 0.55 | 0.85 | **−0.88** | 0.797 m/s² | 0.352 m/s² |

## Reading

- **Planted residual recovered (sh08).** Where the drag-law shape is wrong, the network learns it from calm-air calibration flights: it explains 55 % of the true residual's variance, and the rms error falls from 0.80 to 0.35 m/s².
- **The filter label is circular.** E0's own label has R² −0.88 against the true sh08 residual: it is worse than predicting the mean. This confirms the pre-check finding — E0 absorbs the shape error into its wind estimate.
- **Base law: nothing learnable, as expected.** The per-flight ±15 % drag draw is random across flights, so R² ≈ 0 (−0.17). The network does no harm in median (0.85). One seed is much worse (7.7×), so ENV1 reports the spread, not only the median.
- **Report only (N4).** With a wrong drag shape, ours + NN has a median deviation 0.77× ours at 120 s and 0.74× at 300 s (10 seeds, dev). ENV1 (sh08 cell, N = 50, paired CI) decides. Nothing is tuned on this.
- The MATLAB run of the same stage (official platform) passed its gates: ENV1 started there, which the runner allows only after `check_env0b`. Its numbers will be added when its log is sent.

## MATLAB R2022b run (official platform; user's machine, code 2f4ce0c)

`check_env0b` output, as sent by the user. **PASS** (N2, N3).

| | MATLAB | Octave (above) |
|---|---|---|
| nn base: best epoch, R² network, R² label | 1, −0.21, 0.75 | 32, −0.17, 0.69 |
| nn sh08: best epoch, R² network, R² label | 4, 0.547, 0.83 | 29, 0.546, 0.85 |
| N2 (sh08 R², ≥ 0.5) | **0.547** | 0.546 |
| N3 (base median e_kdnn / e_kd at 120 s, in [0.8, 1.25]) | **0.979** [0.756, 1.224] | 0.853 [0.377, 7.67] |
| N4 (sh08 median e_kdnn / e_kd), report | **1.13 (120 s), 1.11 (300 s)**; per seed 0.46–3.61 | 0.77, 0.74; per seed 0.09–1.75 |

- **The planted residual is learnt to the same R² on both platforms.** The early stopping is fast on MATLAB (best epoch 1 and 4): its validation loss stops falling almost at once. For base this is expected, since there is nothing to learn.
- **N4 has opposite signs on the two platforms** (0.77 against 1.13) at 10 seeds, with a per-seed spread of about 0.1–3.6. The navigation benefit of the network is therefore **not established**. A sign flip between two independent 10-seed samples means the 10-seed median is noise at this size. ENV1's sh08 cell (N = 50, paired CI) is the test. Nothing is changed in response.
